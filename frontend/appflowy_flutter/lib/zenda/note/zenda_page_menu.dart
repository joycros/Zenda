import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/workspace/presentation/widgets/dialogs.dart';
import 'package:appflowy/zenda/export/zenda_export.dart';
import 'package:appflowy/zenda/home/zenda_home.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy_backend/dispatch/dispatch.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:flutter/material.dart';

/// Note "…" menu (not-menusu-taslak). [onDeleted] runs after the page went
/// to the trash (for example to close the note screen).
Future<void> showZPageMenu(
  BuildContext context,
  ViewPB view, {
  VoidCallback? onDeleted,
  VoidCallback? onRename,
}) async {
  // read the latest state of the page
  final fresh =
      await ViewBackendService.getView(view.id).fold((s) => s, (_) => view);
  if (!context.mounted) return;
  final spaceName = await zSpaceNameOf(fresh.id);
  if (!context.mounted) return;
  await showZMenuSheet(
    context,
    builder: (sheetContext) => [
      ZSheetHeader(title: zPageName(fresh), subtitle: spaceName),
      _PageMenuBody(
        view: fresh,
        outerContext: context,
        onDeleted: onDeleted,
        onRename: onRename,
      ),
    ],
  );
}

class _PageMenuBody extends StatefulWidget {
  const _PageMenuBody({
    required this.view,
    required this.outerContext,
    this.onDeleted,
    this.onRename,
  });

  final ViewPB view;
  final BuildContext outerContext;
  final VoidCallback? onDeleted;
  final VoidCallback? onRename;

  @override
  State<_PageMenuBody> createState() => _PageMenuBodyState();
}

class _PageMenuBodyState extends State<_PageMenuBody> {
  late bool _favorite = widget.view.isFavorite;
  late bool _locked = widget.view.isLocked;
  late final Future<int?> _words = zWordCountOf(widget.view.id);

  ViewPB get view => widget.view;

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final created = zTime(view.createTime);
    final edited = view.lastEdited > 0 ? zTime(view.lastEdited) : created;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 0, ZSizes.hPad, 12),
          child: Row(
            children: [
              _Tile(
                key: const ValueKey('zenda_page_favorite'),
                icon: ZIcons.star,
                filled: _favorite,
                label: _favorite ? zt('page.unfavorite') : zt('page.favorite'),
                onTap: () async {
                  await ViewBackendService.favorite(viewId: view.id);
                  setState(() => _favorite = !_favorite);
                  zendaRefresh.value++;
                },
              ),
              const SizedBox(width: 10),
              _Tile(
                key: const ValueKey('zenda_page_duplicate'),
                icon: ZIcons.copy,
                label: zt('page.duplicate'),
                onTap: () async {
                  _close();
                  await ViewBackendService.duplicate(
                    view: view,
                    openAfterDuplicate: false,
                    includeChildren: true,
                    syncAfterDuplicate: true,
                  );
                  zendaRefresh.value++;
                  showToastNotification(message: zt('page.duplicated'));
                },
              ),
              const SizedBox(width: 10),
              _Tile(
                key: const ValueKey('zenda_page_move'),
                icon: ZIcons.folderInput,
                label: zt('page.move'),
                onTap: () {
                  _close();
                  showZMovePage(widget.outerContext, view);
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 0, ZSizes.hPad, 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: ZSheetColors.card,
              borderRadius: BorderRadius.circular(ZSizes.radius),
            ),
            child: Column(
              children: [
                _InfoLine(
                  zt('page.created'),
                  zDateTime(context, created),
                ),
                _InfoLine(zt('page.edited'), zDateTime(context, edited)),
                FutureBuilder<int?>(
                  future: _words,
                  builder: (context, snapshot) => _InfoLine(
                    zt('page.words'),
                    snapshot.data?.toString() ?? '–',
                  ),
                ),
              ],
            ),
          ),
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_page_rename'),
              icon: ZIcons.pencil,
              title: zt('common.rename'),
              onTap: () async {
                _close();
                final name = await showZTextInput(
                  widget.outerContext,
                  title: zt('common.rename'),
                  initial: view.name,
                  confirmLabel: zt('common.save'),
                  cancelLabel: zt('common.cancel'),
                );
                if (name == null) return;
                await ViewBackendService.updateView(
                  viewId: view.id,
                  name: name,
                );
                widget.onRename?.call();
                zendaRefresh.value++;
              },
            ),
            ZMenuRow(
              key: const ValueKey('zenda_page_lock'),
              icon: ZIcons.lock,
              title: zt('page.lock'),
              onTap: () => _toggleLock(!_locked),
              trailing: ZSwitch(value: _locked, onChanged: _toggleLock),
            ),
            ZMenuRow(
              key: const ValueKey('zenda_page_export'),
              icon: ZIcons.upload,
              title: zt('common.export'),
              enabled: view.layout == ViewLayoutPB.Document,
              onTap: () async {
                _close();
                final ok = await zExportPage(view);
                if (!ok) {
                  showToastNotification(
                    message: zt('common.exportFailed'),
                    type: ToastificationType.error,
                  );
                }
              },
            ),
          ],
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_page_delete'),
              icon: ZIcons.trash2,
              title: zt('common.delete'),
              destructive: true,
              onTap: () async {
                _close();
                await ViewBackendService.deleteView(viewId: view.id);
                zendaRefresh.value++;
                showToastNotification(message: zt('page.movedToTrash'));
                widget.onDeleted?.call();
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _toggleLock(bool lock) async {
    setState(() => _locked = lock);
    if (lock) {
      await ViewBackendService.lockView(view.id);
    } else {
      await ViewBackendService.unlockView(view.id);
    }
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Expanded(
      child: Material(
        color: ZSheetColors.card,
        borderRadius: BorderRadius.circular(ZSizes.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 82,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                filled
                    ? const Icon(Icons.star_rounded,
                        size: 24, color: ZColors.text)
                    : Icon(icon, size: 22, color: ZColors.text),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: zText(14.5, weight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: zText(15, color: ZColors.textSecondary)),
          const Spacer(),
          Text(value, style: zText(15)),
        ],
      ),
    );
  }
}

/// Sheet to move a page into another space or page.
Future<void> showZMovePage(BuildContext context, ViewPB view) async {
  final current = await FolderEventReadCurrentWorkspace().send();
  final workspace = current.fold((s) => s, (_) => null);
  if (workspace == null || !context.mounted) return;
  final roots = workspace.views.where((v) => v.isSpace).toList();
  final targets = <(ViewPB, int)>[];
  for (final space in roots) {
    targets.add((space, 0));
    final pages = await zFlattenPages(space.id);
    // a page can't move into itself or into one of its sub pages
    var skipDepth = -1;
    for (final (page, depth) in pages) {
      if (skipDepth >= 0 && depth > skipDepth) continue;
      skipDepth = -1;
      if (page.id == view.id) {
        skipDepth = depth;
        continue;
      }
      targets.add((page, depth + 1));
    }
  }
  if (!context.mounted) return;
  await showZMenuSheet(
    context,
    builder: (sheetContext) => [
      ZSheetHeader(title: zt('page.moveTitle'), subtitle: zPageName(view)),
      ZMenuCard(
        dividerIndent: 16,
        children: targets.map((t) {
          final (target, depth) = t;
          final isParent = target.id == view.parentViewId;
          return Padding(
            padding: EdgeInsets.only(left: depth * 14.0),
            child: ZMenuRow(
              icon: target.isSpace ? ZIcons.layoutGrid : zPageIcon(target),
              title: target.isSpace ? target.name : zPageName(target),
              enabled: !isParent,
              trailing: isParent
                  ? const Icon(ZIcons.check, size: 18, color: ZColors.textMuted)
                  : null,
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final result = await ViewBackendService.moveViewV2(
                  viewId: view.id,
                  newParentId: target.id,
                  prevViewId: null,
                );
                zendaRefresh.value++;
                result.fold(
                  (_) => showToastNotification(
                    message: zt('page.moved', args: [
                      target.isSpace ? target.name : zPageName(target),
                    ]),
                  ),
                  (e) => showToastNotification(
                    message: e.msg,
                    type: ToastificationType.error,
                  ),
                );
              },
            ),
          );
        }).toList(),
      ),
    ],
  );
}
