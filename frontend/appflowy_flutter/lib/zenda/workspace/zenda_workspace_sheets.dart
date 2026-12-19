import 'dart:async';

import 'package:appflowy/core/config/kv.dart';
import 'package:appflowy/features/workspace/logic/workspace_bloc.dart';
import 'package:appflowy/plugins/document/application/document_service.dart';
import 'package:appflowy/plugins/trash/application/trash_service.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart'
    show ViewExtension;
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/workspace/application/workspace/workspace_service.dart';
import 'package:appflowy/workspace/presentation/widgets/dialogs.dart';
import 'package:appflowy/zenda/export/zenda_export.dart';
import 'package:appflowy/zenda/seed/zenda_workspace_setup.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/dispatch/dispatch.dart';
import 'package:appflowy_backend/log.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/protobuf.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

KeyValueStorage get _kv => getIt<KeyValueStorage>();
String _statsKey(String id) => 'zenda.stats.$id';

/// Saves "pages|spaces" of the open workspace, so the workspace list can show
/// counts for workspaces that are not open.
Future<void> zUpdateWorkspaceStats(
    String workspaceId, List<ViewPB> spaces) async {
  var pages = 0;
  for (final space in spaces) {
    pages += await zCountPages(space.id);
  }
  await _kv.set(_statsKey(workspaceId), '$pages|${spaces.length}');
  _statsVersion.value++;
}

final ValueNotifier<int> _statsVersion = ValueNotifier(0);

Future<(int, int)?> _stats(String workspaceId) async {
  final raw = await _kv.get(_statsKey(workspaceId));
  if (raw == null) return null;
  final parts = raw.split('|');
  if (parts.length != 2) return null;
  final pages = int.tryParse(parts[0]);
  final spaces = int.tryParse(parts[1]);
  if (pages == null || spaces == null) return null;
  return (pages, spaces);
}

/// Letter or thin icon of a workspace in a grey box.
class ZWorkspaceBadge extends StatelessWidget {
  const ZWorkspaceBadge({super.key, required this.workspace, this.size = 40});

  final UserWorkspacePB workspace;
  final double size;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final icon = zWorkspaceIcon(workspace.icon);
    return ZIconBox(
      icon: icon,
      letter: zLetter(workspace.name),
      size: size,
    );
  }
}

/// Workspace switcher (calisma-alanlari-taslak).
Future<void> showZWorkspaceSwitcher(BuildContext context) {
  final bloc = context.read<UserWorkspaceBloc>();
  return showZMenuSheet(
    context,
    builder: (sheetContext) => [
      Padding(
        padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 16, ZSizes.hPad, 18),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ZRoundButton(
                key: const ValueKey('zenda_workspaces_close'),
                icon: ZIcons.x,
                size: 40,
                iconSize: 20,
                onTap: () => Navigator.of(sheetContext).pop(),
              ),
            ),
            Text(
              zt('workspace.title'),
              style: zText(19, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
      BlocProvider.value(
        value: bloc,
        child: BlocBuilder<UserWorkspaceBloc, UserWorkspaceState>(
          // keep using the outer context: this sheet closes before the
          // workspace menu opens
          builder: (_, state) {
            final current = state.currentWorkspace?.workspaceId;
            return ZMenuCard(
              dividerIndent: 68,
              children: state.workspaces
                  .map(
                    (w) => _WorkspaceRow(
                      key: ValueKey('zenda_workspace_row_${w.name}'),
                      workspace: w,
                      isCurrent: w.workspaceId == current,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        if (w.workspaceId != current) {
                          bloc.add(
                            UserWorkspaceEvent.openWorkspace(
                              workspaceId: w.workspaceId,
                              workspaceType: w.workspaceType,
                            ),
                          );
                        }
                      },
                      onMore: () {
                        // the menu replaces the list (calisma-alani-menusu)
                        Navigator.of(sheetContext).pop();
                        showZWorkspaceMenu(context, bloc, w);
                      },
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ),
      ZMenuCard(
        children: [
          InkWell(
            key: const ValueKey('zenda_workspace_create'),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              final name = await showZTextInput(
                context,
                title: zt('workspace.create'),
                hint: zt('workspace.nameHint'),
                confirmLabel: zt('common.create'),
                cancelLabel: zt('common.cancel'),
              );
              if (name == null) return;
              bloc.add(
                UserWorkspaceEvent.createWorkspace(
                  name: name,
                  workspaceType: WorkspaceTypePB.LocalW,
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const ZIconBox(icon: ZIcons.plus, size: 40),
                  const SizedBox(width: 14),
                  Text(zt('workspace.create'), style: zText(16.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _WorkspaceRow extends StatelessWidget {
  const _WorkspaceRow({
    super.key,
    required this.workspace,
    required this.isCurrent,
    required this.onTap,
    required this.onMore,
  });

  final UserWorkspacePB workspace;
  final bool isCurrent;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          children: [
            ZWorkspaceBadge(workspace: workspace),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workspace.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: zText(16.5),
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: _statsVersion,
                    builder: (context, _, __) => FutureBuilder<(int, int)?>(
                      future: _stats(workspace.workspaceId),
                      builder: (context, snapshot) {
                        final stats = snapshot.data;
                        if (stats == null) return const SizedBox(height: 2);
                        return Text(
                          zPlural('common.pages', stats.$1),
                          style: zText(13.5, color: ZColors.textSecondary),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (isCurrent)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(ZIcons.check, size: 24, color: ZColors.text),
              ),
            IconButton(
              key: ValueKey('zenda_workspace_more_${workspace.name}'),
              onPressed: onMore,
              icon: const Icon(
                ZIcons.ellipsis,
                size: 22,
                color: ZColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Workspace "…" menu (calisma-alani-menusu-taslak).
Future<void> showZWorkspaceMenu(
  BuildContext context,
  UserWorkspaceBloc bloc,
  UserWorkspacePB workspace,
) async {
  final stats = await _stats(workspace.workspaceId);
  final defaultId = await _kv.get(ZendaWorkspaceSetup.defaultWorkspaceKey);
  final isDefault = defaultId == workspace.workspaceId;
  if (!context.mounted) return;
  final count = bloc.state.workspaces.length;
  await showZMenuSheet(
    context,
    builder: (sheetContext) {
      void close() => Navigator.of(sheetContext).pop();
      return [
        ZSheetHeader(
          title: workspace.name,
          subtitle: stats == null
              ? null
              : '${zPlural('common.pages', stats.$1)} · '
                  '${zPlural('common.spaces', stats.$2)}',
          leading: ZWorkspaceBadge(workspace: workspace, size: 48),
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_ws_rename'),
              icon: ZIcons.pencil,
              title: zt('common.rename'),
              onTap: () async {
                close();
                final name = await showZTextInput(
                  context,
                  title: zt('common.rename'),
                  initial: workspace.name,
                  confirmLabel: zt('common.save'),
                  cancelLabel: zt('common.cancel'),
                );
                if (name == null) return;
                bloc.add(
                  UserWorkspaceEvent.renameWorkspace(
                    workspaceId: workspace.workspaceId,
                    name: name,
                  ),
                );
              },
            ),
            ZMenuRow(
              key: const ValueKey('zenda_ws_icon'),
              icon: ZIcons.caseSensitive,
              title: zt('workspace.changeIcon'),
              onTap: () {
                close();
                showZIconPicker(context, bloc, workspace);
              },
            ),
          ],
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_ws_duplicate'),
              icon: ZIcons.copy,
              title: zt('common.duplicate'),
              onTap: () {
                close();
                _duplicate(context, bloc, workspace);
              },
            ),
            ZMenuRow(
              key: const ValueKey('zenda_ws_export'),
              icon: ZIcons.upload,
              title: zt('common.export'),
              onTap: () {
                close();
                _export(context, bloc, workspace);
              },
            ),
            ZMenuRow(
              key: const ValueKey('zenda_ws_default'),
              icon: ZIcons.star,
              title: isDefault
                  ? zt('workspace.isDefault')
                  : zt('workspace.makeDefault'),
              subtitle: zt('workspace.defaultHint'),
              trailing: isDefault
                  ? const Icon(ZIcons.check, size: 20, color: ZColors.text)
                  : null,
              onTap: () async {
                close();
                if (isDefault) {
                  await _kv.remove(ZendaWorkspaceSetup.defaultWorkspaceKey);
                  showToastNotification(message: zt('workspace.defaultOff'));
                } else {
                  await _kv.set(
                    ZendaWorkspaceSetup.defaultWorkspaceKey,
                    workspace.workspaceId,
                  );
                  showToastNotification(
                    message: zt('workspace.defaultOn', args: [workspace.name]),
                  );
                }
              },
            ),
          ],
        ),
        ZMenuCard(
          children: [
            ZMenuRow(
              key: const ValueKey('zenda_ws_delete'),
              icon: ZIcons.trash2,
              title: zt('workspace.delete'),
              subtitle: count <= 1 ? zt('workspace.cannotDeleteLast') : null,
              destructive: true,
              enabled: count > 1,
              onTap: () async {
                close();
                final ok = await showZConfirm(
                  context,
                  title: zt('workspace.deleteTitle', args: [workspace.name]),
                  message: zt('workspace.deleteMessage'),
                  confirmLabel: zt('common.delete'),
                  cancelLabel: zt('common.cancel'),
                );
                if (!ok) return;
                if (defaultId == workspace.workspaceId) {
                  await _kv.remove(ZendaWorkspaceSetup.defaultWorkspaceKey);
                }
                bloc.add(
                  UserWorkspaceEvent.deleteWorkspace(
                    workspaceId: workspace.workspaceId,
                  ),
                );
              },
            ),
          ],
        ),
      ];
    },
  );
}

/// Simgeyi değiştir: the first letter or one of the thin icons, no emoji.
Future<void> showZIconPicker(
  BuildContext context,
  UserWorkspaceBloc bloc,
  UserWorkspacePB workspace,
) {
  final current = workspace.icon;
  void pick(BuildContext sheetContext, String icon) {
    Navigator.of(sheetContext).pop();
    bloc.add(
      UserWorkspaceEvent.updateWorkspaceIcon(
        workspaceId: workspace.workspaceId,
        icon: icon,
      ),
    );
  }

  Widget cell(
    BuildContext sheetContext, {
    required String value,
    required bool selected,
    IconData? icon,
    String? letter,
  }) {
    return GestureDetector(
      key: ValueKey('zenda_icon_${value.isEmpty ? 'letter' : value}'),
      onTap: () => pick(sheetContext, value),
      child: Container(
        decoration: BoxDecoration(
          color: ZSheetColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? ZColors.text : Colors.transparent,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: icon != null
            ? Icon(icon, size: 24, color: ZColors.text)
            : Text(letter ?? '', style: zText(20, weight: FontWeight.w700)),
      ),
    );
  }

  return showZMenuSheet(
    context,
    builder: (sheetContext) => [
      ZSheetHeader(
        title: zt('workspace.changeIcon'),
        subtitle: workspace.name,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(ZSizes.hPad + 4, 0, ZSizes.hPad, 8),
        child: Text(
          zt('workspace.iconLetter'),
          style: zText(13.5,
              weight: FontWeight.w500, color: ZColors.textSecondary),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 56,
            height: 56,
            child: cell(
              sheetContext,
              value: '',
              selected: zWorkspaceIcon(current) == null,
              letter: zLetter(workspace.name),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(ZSizes.hPad + 4, 18, ZSizes.hPad, 8),
        child: Text(
          zt('workspace.iconIcons'),
          style: zText(13.5,
              weight: FontWeight.w500, color: ZColors.textSecondary),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
        child: GridView.count(
          crossAxisCount: 6,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: zWorkspaceIcons.entries
              .map(
                (e) => cell(
                  sheetContext,
                  value: '$kZIconPrefix${e.key}',
                  selected: current == '$kZIconPrefix${e.key}',
                  icon: e.value,
                ),
              )
              .toList(),
        ),
      ),
    ],
  );
}

Future<String?> _currentWorkspaceId() async {
  final result = await FolderEventReadCurrentWorkspace().send();
  return result.fold((w) => w.id, (_) => null);
}

Future<void> _openBackend(String id) async {
  final payload = OpenUserWorkspacePB()
    ..workspaceId = id
    ..workspaceType = WorkspaceTypePB.LocalW;
  await UserEventOpenWorkspace(payload).send();
}

/// Shows a blocking spinner while [task] runs.
Future<T?> _withProgress<T>(
    BuildContext context, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(
          child: CircularProgressIndicator(color: ZColors.text),
        ),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    navigator.pop();
  }
}

class _PageCopy {
  _PageCopy(this.name, this.layout, this.bytes, this.children);

  final String name;
  final ViewLayoutPB layout;
  final List<int>? bytes;
  final List<_PageCopy> children;
}

Future<List<_PageCopy>> _readTree(String parentId, int depth) async {
  if (depth > 12) return [];
  final children = await ViewBackendService.getChildViews(viewId: parentId)
      .fold((s) => s, (_) => <ViewPB>[]);
  final result = <_PageCopy>[];
  for (final child in children) {
    List<int>? bytes;
    if (child.layout == ViewLayoutPB.Document) {
      final data = await DocumentService().openDocument(documentId: child.id);
      bytes = data.fold((s) => s.writeToBuffer(), (_) => null);
    }
    result.add(
      _PageCopy(
        child.name,
        child.layout,
        bytes,
        await _readTree(child.id, depth + 1),
      ),
    );
  }
  return result;
}

Future<void> _writeTree(String parentId, List<_PageCopy> pages) async {
  for (final page in pages) {
    if (page.layout != ViewLayoutPB.Document) continue;
    final created = await ViewBackendService.createView(
      layoutType: ViewLayoutPB.Document,
      parentViewId: parentId,
      name: page.name,
      initialDataBytes: page.bytes,
    );
    final view = created.fold((s) => s, (_) => null);
    if (view != null) await _writeTree(view.id, page.children);
  }
}

Future<void> _duplicate(
  BuildContext context,
  UserWorkspaceBloc bloc,
  UserWorkspacePB source,
) async {
  final userId = bloc.state.userProfile.id;
  String? newId;
  await _withProgress(context, () async {
    final original = await _currentWorkspaceId();
    try {
      if (original != source.workspaceId) {
        await _openBackend(source.workspaceId);
      }
      final service =
          WorkspaceService(workspaceId: source.workspaceId, userId: userId);
      final roots = [
        ...await service.getPublicViews().fold((s) => s, (_) => <ViewPB>[]),
        ...await service.getPrivateViews().fold((s) => s, (_) => <ViewPB>[]),
      ];
      final spaces = <(String, List<_PageCopy>)>[];
      final loose = <_PageCopy>[];
      for (final root in roots) {
        if (root.isSpace) {
          spaces.add((root.name, await _readTree(root.id, 0)));
        } else if (root.layout == ViewLayoutPB.Document) {
          final data =
              await DocumentService().openDocument(documentId: root.id);
          loose.add(
            _PageCopy(
              root.name,
              root.layout,
              data.fold((s) => s.writeToBuffer(), (_) => null),
              await _readTree(root.id, 0),
            ),
          );
        }
      }

      final request = CreateWorkspacePB.create()
        ..name = zt('workspace.copyName', args: [source.name])
        ..workspaceType = WorkspaceTypePB.LocalW;
      final created = await UserEventCreateWorkspace(request).send();
      final copy = created.fold((s) => s, (_) => null);
      if (copy == null) return;
      newId = copy.workspaceId;
      await _openBackend(copy.workspaceId);
      final target =
          WorkspaceService(workspaceId: copy.workspaceId, userId: userId);
      for (final view in [
        ...await target.getPublicViews().fold((s) => s, (_) => <ViewPB>[]),
        ...await target.getPrivateViews().fold((s) => s, (_) => <ViewPB>[]),
      ]) {
        await ViewBackendService.deleteView(viewId: view.id);
        await TrashService().deleteViews([view.id]);
      }
      if (loose.isNotEmpty) {
        spaces.insert(0, (zt('seed.personalSpace'), loose));
      }
      for (final (name, pages) in spaces) {
        final space = await ZendaWorkspaceSetup.createSpace(target, name);
        if (space != null) await _writeTree(space.id, pages);
      }
      await getIt<KeyValueStorage>()
          .set('zenda.normalized.${copy.workspaceId}', '1');
      if (source.icon.isNotEmpty) {
        await UserEventChangeWorkspaceIcon(
          ChangeWorkspaceIconPB(
            workspaceId: copy.workspaceId,
            newIcon: source.icon,
          ),
        ).send();
      }
    } catch (e) {
      Log.error('zenda duplicate workspace failed: $e');
      if (original != null) await _openBackend(original);
      newId = null;
    }
  });
  if (newId == null) {
    showToastNotification(
      message: zt('workspace.duplicateFailed'),
      type: ToastificationType.error,
    );
    return;
  }
  bloc.add(UserWorkspaceEvent.fetchWorkspaces());
  bloc.add(
    UserWorkspaceEvent.openWorkspace(
      workspaceId: newId!,
      workspaceType: WorkspaceTypePB.LocalW,
    ),
  );
  showToastNotification(message: zt('workspace.duplicated'));
}

Future<void> _export(
  BuildContext context,
  UserWorkspaceBloc bloc,
  UserWorkspacePB workspace,
) async {
  final userId = bloc.state.userProfile.id;
  final ok = await _withProgress(context, () async {
    final original = await _currentWorkspaceId();
    try {
      if (original != workspace.workspaceId) {
        await _openBackend(workspace.workspaceId);
      }
      return await zExportWorkspace(
        workspaceId: workspace.workspaceId,
        workspaceName: workspace.name,
        userId: userId,
      );
    } finally {
      if (original != null && original != workspace.workspaceId) {
        await _openBackend(original);
      }
    }
  });
  if (ok != true) {
    showToastNotification(
      message: zt('common.exportFailed'),
      type: ToastificationType.error,
    );
  }
}
