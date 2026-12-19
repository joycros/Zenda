import 'dart:async';

import 'package:appflowy/features/workspace/logic/workspace_bloc.dart';
import 'package:appflowy/mobile/application/mobile_router.dart';
import 'package:appflowy/mobile/presentation/mobile_bottom_navigation_bar.dart';
import 'package:appflowy/plugins/trash/application/trash_service.dart';
import 'package:appflowy_backend/protobuf/flowy-error/errors.pb.dart';
import 'package:appflowy/workspace/application/recent/cached_recent_service.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/plugins/trash/application/trash_listener.dart';
import 'package:appflowy/workspace/application/favorite/favorite_bloc.dart';
import 'package:appflowy/workspace/application/menu/sidebar_sections_bloc.dart';
import 'package:appflowy/workspace/application/recent/recent_views_bloc.dart';
import 'package:appflowy/workspace/application/sidebar/folder/folder_bloc.dart';
import 'package:appflowy/workspace/application/sidebar/space/space_bloc.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/workspace/presentation/home/menu/sidebar/space/space_icon_popup.dart';
import 'package:appflowy/zenda/home/zenda_space_page.dart';
import 'package:appflowy/zenda/seed/zenda_workspace_setup.dart';
import 'package:appflowy/zenda/settings/zenda_settings_page.dart';
import 'package:appflowy/zenda/trash/zenda_trash_page.dart';
import 'package:appflowy/zenda/workspace/zenda_workspace_sheets.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/trash.pb.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy/zenda/note/zenda_page_menu.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Zenda home page (ana-sayfa-taslak): workspace title, recent pages,
/// spaces and favourites.
class ZendaHome extends StatefulWidget {
  const ZendaHome({
    super.key,
    required this.userProfile,
    required this.workspaceId,
  });

  final UserProfilePB userProfile;
  final String workspaceId;

  @override
  State<ZendaHome> createState() => _ZendaHomeState();
}

class _ZendaHomeState extends State<ZendaHome> {
  late final Future<void> _ready = _prepare();

  Future<void> _prepare() async {
    // a workspace created in the app gets tidy spaces before it is shown
    await ZendaWorkspaceSetup.normalize(
      workspaceId: widget.workspaceId,
      userId: widget.userProfile.id,
    );
    unawaited(zendaPurgeOldTrash());
  }

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.expand();
        }
        return MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => SidebarSectionsBloc()
                ..add(
                  SidebarSectionsEvent.initial(
                    widget.userProfile,
                    widget.workspaceId,
                  ),
                ),
            ),
            BlocProvider(
              create: (_) => FavoriteBloc()..add(const FavoriteEvent.initial()),
            ),
            BlocProvider(
              create: (_) =>
                  RecentViewsBloc()..add(const RecentViewsEvent.initial()),
            ),
            BlocProvider(
              create: (_) => SpaceBloc(
                userProfile: widget.userProfile,
                workspaceId: widget.workspaceId,
              )..add(const SpaceEvent.initial(openFirstPage: false)),
            ),
          ],
          child: _ZendaHomeBody(userProfile: widget.userProfile),
        );
      },
    );
  }
}

/// Deletes trash items that are older than 30 days (current workspace).
Future<void> zendaPurgeOldTrash() async {
  final trash = await TrashService().readTrash();
  final items = trash.fold((s) => s.items, (_) => <TrashPB>[]);
  final old = items
      .where(
        (t) => DateTime.now().difference(zTime(t.createTime)).inDays >= 30,
      )
      .map((t) => t.id)
      .toList();
  if (old.isNotEmpty) {
    await TrashService().deleteViews(old);
  }
}

class _ZendaHomeBody extends StatefulWidget {
  const _ZendaHomeBody({required this.userProfile});

  final UserProfilePB userProfile;

  @override
  State<_ZendaHomeBody> createState() => _ZendaHomeBodyState();
}

class _ZendaHomeBodyState extends State<_ZendaHomeBody> {
  final _trashListener = TrashListener();

  @override
  void initState() {
    super.initState();
    mobileCreateNewPageNotifier.addListener(_createNewPage);
    zendaRefresh.addListener(_updateStats);
    _trashListener.start(trashUpdated: _onTrashUpdated);
    unawaited(_loadTrash());
  }

  @override
  void dispose() {
    mobileCreateNewPageNotifier.removeListener(_createNewPage);
    zendaRefresh.removeListener(_updateStats);
    unawaited(_trashListener.close());
    super.dispose();
  }

  Future<void> _loadTrash() async {
    final trash = await TrashService().readTrash();
    if (!mounted) return;
    trash.fold(
      (s) => zendaTrashIds.value = s.items.map((t) => t.id).toSet(),
      (_) {},
    );
  }

  /// A page was moved to the trash, restored or deleted for good: update
  /// "Recently opened", "Favourites" and the page counts at once.
  Future<void> _onTrashUpdated(
    FlowyResult<List<TrashPB>, FlowyError> result,
  ) async {
    result.fold(
      (items) => zendaTrashIds.value = items.map((t) => t.id).toSet(),
      (_) {},
    );
    await getIt<CachedRecentService>().reload();
    _updateStats();
  }

  /// Page and space counts for the workspace list.
  void _updateStats() {
    if (!mounted) return;
    // a page may have been moved to another space
    _spaceNameCache.clear();
    // names may have changed on a page that was open
    context
        .read<RecentViewsBloc>()
        .add(const RecentViewsEvent.fetchRecentViews());
    context.read<FavoriteBloc>().add(const FavoriteEvent.fetchFavorites());
    final id =
        context.read<UserWorkspaceBloc>().state.currentWorkspace?.workspaceId;
    final spaceState = context.read<SpaceBloc>().state;
    if (id == null || !spaceState.isInitialized) return;
    unawaited(zUpdateWorkspaceStats(id, spaceState.spaces));
  }

  void _createNewPage() {
    final layout = mobileCreateNewPageNotifier.value;
    if (layout == null || !mounted) return;
    final spaceBloc = context.read<SpaceBloc>();
    if (spaceBloc.state.spaces.isNotEmpty) {
      if (spaceBloc.state.currentSpace == null) {
        spaceBloc.add(SpaceEvent.open(space: spaceBloc.state.spaces.first));
      }
      spaceBloc.add(
        SpaceEvent.createPage(
          name: '',
          layout: layout,
          openAfterCreate: true,
        ),
      );
    } else {
      context.read<SidebarSectionsBloc>().add(
            SidebarSectionsEvent.createRootViewInSection(
              name: '',
              index: 0,
              viewSection: FolderSpaceType.public.toViewSectionPB,
            ),
          );
    }
  }

  Future<void> _open(ViewPB view) async {
    await context.pushView(view);
    zendaRefresh.value++;
  }

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return MultiBlocListener(
      listeners: [
        BlocListener<SpaceBloc, SpaceState>(
          listenWhen: (p, c) =>
              p.spaces != c.spaces || p.isInitialized != c.isInitialized,
          listener: (context, state) => _updateStats(),
        ),
        BlocListener<SpaceBloc, SpaceState>(
          listenWhen: (p, c) => p.lastCreatedPage?.id != c.lastCreatedPage?.id,
          listener: (context, state) {
            final page = state.lastCreatedPage;
            if (page != null) _open(page);
          },
        ),
        BlocListener<SidebarSectionsBloc, SidebarSectionsState>(
          listenWhen: (p, c) =>
              p.lastCreatedRootView?.id != c.lastCreatedRootView?.id,
          listener: (context, state) {
            final page = state.lastCreatedRootView;
            if (page != null) _open(page);
          },
        ),
      ],
      child: ColoredBox(
        color: ZColors.bg,
        child: CustomScrollView(
          key: const ValueKey('zenda_home_scroll'),
          slivers: [
            const SliverToBoxAdapter(child: _HomeHeader()),
            SliverToBoxAdapter(
              child: ValueListenableBuilder<Set<String>>(
                valueListenable: zendaTrashIds,
                builder: (_, __, ___) => _RecentSection(onOpen: _open),
              ),
            ),
            SliverToBoxAdapter(child: _SpacesSection(onOpen: _open)),
            SliverToBoxAdapter(
              child: ValueListenableBuilder<Set<String>>(
                valueListenable: zendaTrashIds,
                builder: (_, __, ___) => _FavoritesSection(onOpen: _open),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 120 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final workspace = context.watch<UserWorkspaceBloc>().state.currentWorkspace;
    final name = workspace?.name ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 18, ZSizes.hPad, 0),
      child: Row(
        children: [
          // The name takes the free width, so the "…" button always sits at
          // the right edge; a long name is shortened with "…" and the arrow
          // stays right after the text.
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showZWorkspaceSwitcher(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        key: const ValueKey('zenda_workspace_name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: zText(24, weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Icon(
                        ZIcons.chevronDown,
                        size: 20,
                        color: ZColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ZRoundButton(
            key: const ValueKey('zenda_home_more'),
            icon: ZIcons.ellipsis,
            size: 44,
            iconSize: 22,
            onTap: () => _showHomeMenu(context),
          ),
        ],
      ),
    );
  }

  void _showHomeMenu(BuildContext context) {
    final spaceBloc = context.read<SpaceBloc>();
    final workspace = context.read<UserWorkspaceBloc>().state.currentWorkspace;
    showZMenuSheet(
      context,
      builder: (sheetContext) => [
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_menu_settings'),
              icon: ZIcons.settings,
              title: zt('home.settings'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    builder: (_) => BlocProvider.value(
                      value: context.read<UserWorkspaceBloc>(),
                      child: const ZendaSettingsPage(),
                    ),
                  ),
                );
              },
            ),
            ZMenuRow(
              key: const ValueKey('zenda_menu_trash'),
              icon: ZIcons.trash2,
              title: zt('home.trash'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        ZendaTrashPage(workspaceName: workspace?.name ?? ''),
                  ),
                );
                zendaRefresh.value++;
              },
            ),
          ],
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_menu_new_space'),
              icon: ZIcons.plus,
              title: zt('home.newSpace'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final name = await showZTextInput(
                  context,
                  title: zt('home.newSpace'),
                  hint: zt('space.nameHint'),
                  confirmLabel: zt('common.create'),
                  cancelLabel: zt('common.cancel'),
                );
                if (name == null) return;
                spaceBloc.add(
                  SpaceEvent.create(
                    name: name,
                    icon: builtInSpaceIcons.first,
                    iconColor: builtInSpaceColors.first,
                    permission: SpacePermission.publicToAll,
                    createNewPageByDefault: false,
                    openAfterCreate: false,
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _RecentSection extends StatelessWidget {
  const _RecentSection({required this.onOpen});

  final Future<void> Function(ViewPB) onOpen;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final views = context
        .watch<RecentViewsBloc>()
        .state
        .views
        .where((v) => !v.item.isSpace)
        .where((v) => !zendaTrashIds.value.contains(v.item.id))
        .take(12)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ZSectionTitle(zt('home.recent')),
        if (views.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
            child: Text(
              zt('home.recentEmpty'),
              style: zText(14.5, color: ZColors.textSecondary),
            ),
          )
        else
          SizedBox(
            height: 140,
            child: ListView.separated(
              key: const ValueKey('zenda_recent_list'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
              itemCount: views.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _RecentCard(
                view: views[index].item,
                time: zTime(views[index].timestamp),
                onTap: () => onOpen(views[index].item),
              ),
            ),
          ),
      ],
    );
  }
}

/// Name of the space a page is in (cached).
final Map<String, String> _spaceNameCache = {};

Future<String> zSpaceNameOf(String viewId) async {
  final cached = _spaceNameCache[viewId];
  if (cached != null) return cached;
  final ancestors = await ViewBackendService.getViewAncestors(viewId)
      .fold((s) => s.items, (_) => <ViewPB>[]);
  final space = ancestors.where((v) => v.isSpace).firstOrNull;
  final name = space?.name ?? '';
  _spaceNameCache[viewId] = name;
  return name;
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({
    required this.view,
    required this.time,
    required this.onTap,
  });

  final ViewPB view;
  final DateTime time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return SizedBox(
      width: 150,
      child: Material(
        color: ZColors.card,
        borderRadius: BorderRadius.circular(ZSizes.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: () => showZPageMenu(context, view),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZIconBox(icon: zPageIcon(view)),
                const Spacer(),
                FutureBuilder<ViewPB?>(
                  // read the latest name (it may have been edited)
                  future: ViewBackendService.getView(view.id)
                      .fold((s) => s, (_) => null),
                  builder: (context, snapshot) => Text(
                    zPageName(snapshot.data ?? view),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: zText(15, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 3),
                FutureBuilder<String>(
                  future: zSpaceNameOf(view.id),
                  builder: (context, snapshot) {
                    final space = snapshot.data ?? '';
                    final rel = zRelative(context, time);
                    return Text(
                      space.isEmpty ? rel : '$space · $rel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: zText(12.5, color: ZColors.textSecondary),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpacesSection extends StatelessWidget {
  const _SpacesSection({required this.onOpen});

  final Future<void> Function(ViewPB) onOpen;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final spaces = context.watch<SpaceBloc>().state.spaces;
    if (spaces.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ZSectionTitle(zt('home.spaces')),
        ZCard(
          key: const ValueKey('zenda_spaces_card'),
          children: spaces
              .map(
                (space) => ValueListenableBuilder<int>(
                  valueListenable: zendaRefresh,
                  builder: (context, version, _) => _SpaceRow(
                    key: ValueKey('zenda_space_${space.id}_$version'),
                    space: space,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _SpaceRow extends StatelessWidget {
  const _SpaceRow({super.key, required this.space});

  final ViewPB space;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return FutureBuilder<int>(
      future: zCountPages(space.id),
      builder: (context, snapshot) {
        return ZRow(
          letter: zLetter(space.name),
          title: space.name,
          value:
              snapshot.hasData ? zPlural('common.pages', snapshot.data!) : '',
          onTap: () async {
            final spaceBloc = context.read<SpaceBloc>();
            spaceBloc.add(SpaceEvent.open(space: space));
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BlocProvider.value(
                  value: spaceBloc,
                  child: ZendaSpacePage(space: space),
                ),
              ),
            );
            zendaRefresh.value++;
          },
        );
      },
    );
  }
}

class _FavoritesSection extends StatelessWidget {
  const _FavoritesSection({required this.onOpen});

  final Future<void> Function(ViewPB) onOpen;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final favorites = context
        .watch<FavoriteBloc>()
        .state
        .views
        .where((f) => !zendaTrashIds.value.contains(f.item.id))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ZSectionTitle(zt('home.favorites')),
        if (favorites.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
            child: Text(
              zt('home.favoritesEmpty'),
              style: zText(14.5, color: ZColors.textSecondary),
            ),
          )
        else
          ZCard(
            dividerIndent: 14,
            children: favorites
                .map(
                  (f) => ZRow(
                    leading: Icon(
                      ZIcons.star,
                      size: 20,
                      color: ZColors.text,
                    ),
                    title: zPageName(f.item),
                    chevron: false,
                    onTap: () => onOpen(f.item),
                    onLongPress: () => showZPageMenu(context, f.item),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}
