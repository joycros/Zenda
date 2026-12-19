import 'package:appflowy/mobile/application/mobile_router.dart';
import 'package:appflowy/workspace/application/sidebar/space/space_bloc.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/zenda/note/zenda_page_menu.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// All pages of one space, with sub pages indented.
class ZendaSpacePage extends StatefulWidget {
  const ZendaSpacePage({super.key, required this.space});

  final ViewPB space;

  @override
  State<ZendaSpacePage> createState() => _ZendaSpacePageState();
}

class _ZendaSpacePageState extends State<ZendaSpacePage> {
  late String _name = widget.space.name;
  late Future<List<(ViewPB, int)>> _pages = zFlattenPages(widget.space.id);

  @override
  void initState() {
    super.initState();
    zendaRefresh.addListener(_reload);
  }

  @override
  void dispose() {
    zendaRefresh.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _pages = zFlattenPages(widget.space.id));
  }

  Future<void> _open(ViewPB view) async {
    await context.pushView(view);
    zendaRefresh.value++;
  }

  Future<void> _newPage() async {
    final result = await ViewBackendService.createView(
      layoutType: ViewLayoutPB.Document,
      parentViewId: widget.space.id,
      name: '',
    );
    final view = result.fold((s) => s, (_) => null);
    if (view != null && mounted) {
      zendaRefresh.value++;
      await _open(view);
    }
  }

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return ZPage(
      title: _name,
      actions: [
        ZRoundButton(
          key: const ValueKey('zenda_space_new_page'),
          icon: ZIcons.plus,
          onTap: _newPage,
        ),
        const SizedBox(width: 10),
        ZRoundButton(
          key: const ValueKey('zenda_space_more'),
          icon: ZIcons.ellipsis,
          onTap: _showSpaceMenu,
        ),
      ],
      children: [
        const SizedBox(height: 18),
        FutureBuilder<List<(ViewPB, int)>>(
          future: _pages,
          builder: (context, snapshot) {
            final pages = snapshot.data;
            if (pages == null) return const SizedBox(height: 60);
            if (pages.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
                child: Text(
                  zt('space.empty'),
                  style: zText(15, color: ZColors.textSecondary),
                ),
              );
            }
            return ZCard(
              children: pages.map((entry) {
                final (view, depth) = entry;
                return Padding(
                  padding: EdgeInsets.only(left: depth * 18.0),
                  child: ZRow(
                    icon: zPageIcon(view),
                    title: zPageName(view),
                    onTap: () => _open(view),
                    onLongPress: () => showZPageMenu(context, view),
                  ),
                );
              }).toList(),
            );
          },
        ),
        Padding(
          padding:
              const EdgeInsets.fromLTRB(ZSizes.hPad + 4, 14, ZSizes.hPad, 0),
          child: Text(
            zt('space.hint'),
            style: zText(13, color: ZColors.textMuted),
          ),
        ),
      ],
    );
  }

  void _showSpaceMenu() {
    final spaceBloc = context.read<SpaceBloc?>();
    showZMenuSheet(
      context,
      builder: (sheetContext) => [
        ZSheetHeader(
          title: _name,
          leading: ZIconBox(letter: zLetter(_name), size: 44),
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              icon: ZIcons.pencil,
              title: zt('common.rename'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final name = await showZTextInput(
                  context,
                  title: zt('common.rename'),
                  initial: _name,
                  confirmLabel: zt('common.save'),
                  cancelLabel: zt('common.cancel'),
                );
                if (name == null) return;
                await ViewBackendService.updateView(
                  viewId: widget.space.id,
                  name: name,
                );
                spaceBloc?.add(const SpaceEvent.didReceiveSpaceUpdate());
                if (mounted) setState(() => _name = name);
              },
            ),
          ],
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              icon: ZIcons.trash2,
              title: zt('space.delete'),
              destructive: true,
              enabled: (spaceBloc?.state.spaces.length ?? 0) > 1,
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final ok = await showZConfirm(
                  context,
                  title: zt('space.deleteTitle', args: [_name]),
                  message: zt('space.deleteMessage'),
                  confirmLabel: zt('common.delete'),
                  cancelLabel: zt('common.cancel'),
                );
                if (!ok) return;
                spaceBloc?.add(SpaceEvent.delete(widget.space));
                zendaRefresh.value++;
                if (mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
  }
}
