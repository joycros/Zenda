import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/mobile/application/mobile_router.dart';
import 'package:appflowy/shared/icon_emoji_picker/tab.dart';
import 'package:appflowy/workspace/application/command_palette/command_palette_bloc.dart';
import 'package:appflowy/workspace/application/recent/recent_views_bloc.dart';
import 'package:appflowy/workspace/presentation/widgets/dialogs.dart';
import 'package:appflowy_backend/log.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'mobile_search_cell.dart';

class MobileSearchResult extends StatelessWidget {
  const MobileSearchResult({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.read<CommandPaletteBloc>().state;
    final query = (state.query ?? '').trim();
    if (query.isEmpty) {
      return const MobileSearchRecentList();
    }
    return MobileSearchResultList();
  }
}

class MobileSearchRecentList extends StatelessWidget {
  const MobileSearchRecentList({super.key});

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final commandPaletteState = context.read<CommandPaletteBloc>().state;
    final trashIdSet = commandPaletteState.trash.map((e) => e.id).toSet();
    return BlocProvider(
      create: (context) =>
          RecentViewsBloc()..add(const RecentViewsEvent.initial()),
      child: BlocBuilder<RecentViewsBloc, RecentViewsState>(
        builder: (context, state) {
          final List<ViewPB> recentViews = state.views
              .map((e) => e.item)
              .where((e) => !e.isSpace)
              .where((e) => !trashIdSet.contains(e.id))
              .where((e) => !zendaTrashIds.value.contains(e.id))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ZSectionTitle(zt('home.recent')),
              if (recentViews.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
                  child: Text(
                    zt('home.recentEmpty'),
                    style: zText(14.5, color: ZColors.textSecondary),
                  ),
                )
              else
                ZCard(
                  key: const ValueKey('zenda_search_recent'),
                  children: [
                    for (final view in recentViews)
                      InkWell(
                        onTap: () => _goToView(context, view),
                        child: MobileSearchResultCell(
                          item: view.toSearchResultItem(),
                          view: view,
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class MobileSearchResultList extends StatelessWidget {
  const MobileSearchResultList({super.key});

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final state = context.read<CommandPaletteBloc>().state;
    final isSearching = state.searching || state.generatingAIOverview,
        cachedViews = state.cachedViews;
    List<SearchResultItem> displayItems =
        state.combinedResponseItems.values.toList();
    if (cachedViews.isNotEmpty) {
      displayItems =
          displayItems.where((item) => cachedViews[item.id] != null).toList();
    }
    final hasData = displayItems.isNotEmpty;

    if (isSearching && !hasData) {
      return SizedBox(
        height: 300,
        child: Center(
          child: CircularProgressIndicator.adaptive(
            valueColor: AlwaysStoppedAnimation(ZColors.textSecondary),
          ),
        ),
      );
    } else if (!hasData) {
      return const _NoResult();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ZSectionTitle(LocaleKeys.commandPalette_bestMatches.tr()),
        ZCard(
          key: const ValueKey('zenda_search_results'),
          children: [
            for (final item in displayItems)
              InkWell(
                onTap: () async {
                  final view = state.cachedViews[item.id];
                  if (view != null && context.mounted) {
                    await _goToView(context, view);
                  } else {
                    showToastNotification(
                      message: LocaleKeys.search_pageNotExist.tr(),
                      type: ToastificationType.error,
                    );
                    Log.error(
                      'tapping search result, view not found: ${item.id}',
                    );
                  }
                },
                child: MobileSearchResultCell(
                  item: item,
                  view: state.cachedViews[item.id],
                  query: state.query,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _NoResult extends StatelessWidget {
  const _NoResult();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 56, ZSizes.hPad, 0),
        child: Column(
          children: [
            ZIconBox(icon: ZIcons.search, size: 56),
            const SizedBox(height: 16),
            Text(
              LocaleKeys.search_noResultForSearching.tr(),
              style: zText(17, weight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              LocaleKeys.search_noResultForSearchingHint.tr(),
              textAlign: TextAlign.center,
              style: zText(14.5, color: ZColors.textSecondary, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _goToView(BuildContext context, ViewPB view) async {
  await context.pushView(
    view,
    tabs: [
      PickerTabType.emoji,
      PickerTabType.icon,
      PickerTabType.custom,
    ].map((e) => e.name).toList(),
  );
}
