import 'package:appflowy/plugins/trash/application/trash_service.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/workspace/presentation/widgets/dialogs.dart';
import 'package:appflowy/zenda/home/zenda_home.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/trash.pb.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:flutter/material.dart';

const kZTrashDays = 30;

/// Days left before a trash item is deleted for good (0 = today).
int zTrashDaysLeft(TrashPB item, {DateTime? now}) {
  final deleted = zTime(item.createTime);
  final age = (now ?? DateTime.now()).difference(deleted).inDays;
  return (kZTrashDays - age).clamp(0, kZTrashDays);
}

class _TrashEntry {
  _TrashEntry(this.item, this.spaceName, this.layout);

  final TrashPB item;
  final String spaceName;
  final ViewLayoutPB layout;
}

/// Trash of the current workspace (cop-kutusu-taslak).
class ZendaTrashPage extends StatefulWidget {
  const ZendaTrashPage({super.key, required this.workspaceName});

  final String workspaceName;

  @override
  State<ZendaTrashPage> createState() => _ZendaTrashPageState();
}

class _ZendaTrashPageState extends State<ZendaTrashPage> {
  late Future<List<_TrashEntry>> _items = _load();

  Future<List<_TrashEntry>> _load() async {
    await zendaPurgeOldTrash();
    final trash = await TrashService().readTrash();
    final items = trash.fold((s) => s.items.toList(), (_) => <TrashPB>[]);
    items.sort((a, b) => b.createTime.compareTo(a.createTime));
    final result = <_TrashEntry>[];
    for (final item in items) {
      final view =
          await ViewBackendService.getView(item.id).fold((s) => s, (_) => null);
      final space = view == null ? '' : await zSpaceNameOf(item.id);
      result.add(
        _TrashEntry(item, space, view?.layout ?? ViewLayoutPB.Document),
      );
    }
    return result;
  }

  void _reload() {
    setState(() => _items = _load());
    zendaRefresh.value++;
  }

  Future<void> _restore(TrashPB item) async {
    await TrashService.putback(item.id);
    showToastNotification(message: zt('trash.restored', args: [item.name]));
    _reload();
  }

  Future<void> _deleteForever(TrashPB item) async {
    final ok = await showZConfirm(
      context,
      title: zt('trash.deleteTitle', args: [_name(item)]),
      message: zt('trash.deleteMessage'),
      confirmLabel: zt('trash.deleteForever'),
      cancelLabel: zt('common.cancel'),
    );
    if (!ok) return;
    await TrashService().deleteViews([item.id]);
    _reload();
  }

  Future<void> _emptyAll() async {
    final ok = await showZConfirm(
      context,
      title: zt('trash.emptyTitle'),
      message: zt('trash.emptyMessage'),
      confirmLabel: zt('trash.empty'),
      cancelLabel: zt('common.cancel'),
    );
    if (!ok) return;
    await TrashService().deleteAll();
    _reload();
  }

  String _name(TrashPB item) =>
      item.name.trim().isEmpty ? zt('page.untitled') : item.name;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return ZPage(
      title: zt('trash.title'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 4, ZSizes.hPad, 0),
          child: Text(
            widget.workspaceName,
            style: zText(16, color: ZColors.textSecondary),
          ),
        ),
        const SizedBox(height: 16),
        ZCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                    ZIcons.clock,
                    size: 22,
                    color: ZColors.textSecondary,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      zt('trash.info'),
                      style: zText(14.5, color: ZColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FutureBuilder<List<_TrashEntry>>(
          future: _items,
          builder: (context, snapshot) {
            final items = snapshot.data;
            if (items == null) return const SizedBox(height: 80);
            if (items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  ZSizes.hPad + 4,
                  8,
                  ZSizes.hPad,
                  0,
                ),
                child: Text(
                  zt('trash.emptyState'),
                  style: zText(15, color: ZColors.textSecondary),
                ),
              );
            }
            return Column(
              children: [
                ZCard(
                  key: const ValueKey('zenda_trash_list'),
                  children: items.map((entry) {
                    final days = zTrashDaysLeft(entry.item);
                    final urgent = days <= 3;
                    final left = days <= 1
                        ? zt('trash.tomorrow')
                        : zPlural('trash.daysLeft', days);
                    final subtitle = entry.spaceName.isEmpty
                        ? left
                        : '${entry.spaceName} · $left';
                    return ZRow(
                      key: ValueKey('zenda_trash_${entry.item.name}'),
                      icon: zPageIcon(ViewPB(layout: entry.layout)),
                      title: _name(entry.item),
                      subtitle: subtitle,
                      subtitleColor: urgent ? ZColors.red : null,
                      chevron: false,
                      onLongPress: () => _deleteForever(entry.item),
                      trailing: IconButton(
                        key: ValueKey('zenda_trash_restore_${entry.item.name}'),
                        tooltip: zt('trash.restore'),
                        onPressed: () => _restore(entry.item),
                        icon: const Icon(
                          ZIcons.rotateCcw,
                          size: 22,
                          color: ZColors.text,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                ZCard(
                  children: [
                    ZRow(
                      key: const ValueKey('zenda_trash_empty'),
                      icon: ZIcons.trash2,
                      title: zt('trash.empty'),
                      destructive: true,
                      onTap: _emptyAll,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ZSizes.hPad + 4,
                    14,
                    ZSizes.hPad,
                    0,
                  ),
                  child: Text(
                    zt('trash.hint'),
                    style:
                        zText(13.5, color: ZColors.textSecondary, height: 1.4),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
