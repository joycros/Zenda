import 'dart:convert';

import 'package:appflowy/core/config/kv.dart';
import 'package:appflowy/plugins/document/application/document_data_pb_extension.dart';
import 'package:appflowy/plugins/trash/application/trash_service.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/workspace/application/sidebar/space/space_bloc.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/workspace/application/workspace/workspace_service.dart';
import 'package:appflowy/workspace/presentation/home/menu/sidebar/space/space_icon_popup.dart';
import 'package:appflowy/zenda/seed/zenda_physics_seed.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:appflowy_backend/dispatch/dispatch.dart';
import 'package:appflowy_backend/log.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/protobuf.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fixnum/fixnum.dart' as fixnum;

/// One page of seed content (with optional sub pages).
class ZSeedPage {
  const ZSeedPage(this.name, this.nodes, {this.children = const []});

  final String name;
  final List<Node> Function() nodes;
  final List<ZSeedPage> children;
}

class ZSeedSpace {
  const ZSeedSpace(this.name, this.pages);

  final String name;
  final List<ZSeedPage> pages;
}

/// Prepares Zenda workspaces:
///  * the first launch adds the English "Physics Department" sample workspace
///  * every workspace gets tidy spaces (no AppFlowy template pages)
///  * "Varsayılan yap": the default workspace opens on launch
class ZendaWorkspaceSetup {
  ZendaWorkspaceSetup._();

  static const _seededKey = 'zenda.seeded.v1';
  static const defaultWorkspaceKey = 'zenda.defaultWorkspace';
  static String _normalizedKey(String id) => 'zenda.normalized.$id';
  static bool _defaultApplied = false;

  static KeyValueStorage get _kv => getIt<KeyValueStorage>();

  /// Called once before the home screen is built.
  static Future<void> prepare({required fixnum.Int64 userId}) async {
    try {
      final current = await _currentWorkspaceId();
      if (current == null) return;

      if (await _kv.get(_seededKey) == null) {
        await _kv.set(_seededKey, 'running');
        await normalize(workspaceId: current, userId: userId);
        await _seedPhysics(userId: userId, returnTo: current);
        await _kv.set(_seededKey, 'done');
      }

      if (!_defaultApplied) {
        _defaultApplied = true;
        final defaultId = await _kv.get(defaultWorkspaceKey);
        final now = await _currentWorkspaceId();
        if (defaultId != null && defaultId.isNotEmpty && defaultId != now) {
          final all = await _allWorkspaces();
          if (all.any((w) => w.workspaceId == defaultId)) {
            await _open(defaultId);
          } else {
            await _kv.remove(defaultWorkspaceKey);
          }
        }
      }

      final id = await _currentWorkspaceId();
      if (id != null) {
        await normalize(workspaceId: id, userId: userId);
      }
    } catch (e, s) {
      Log.error('zenda workspace setup failed: $e\n$s');
    }
  }

  static Future<String?> _currentWorkspaceId() async {
    final result = await FolderEventReadCurrentWorkspace().send();
    return result.fold((w) => w.id, (_) => null);
  }

  static Future<List<UserWorkspacePB>> _allWorkspaces() async {
    final result = await UserEventGetAllWorkspace().send();
    return result.fold((s) => s.items, (_) => <UserWorkspacePB>[]);
  }

  static Future<void> _open(String workspaceId) async {
    final payload = OpenUserWorkspacePB()
      ..workspaceId = workspaceId
      ..workspaceType = WorkspaceTypePB.LocalW;
    await UserEventOpenWorkspace(payload).send();
  }

  static String _spaceName(String key, String fallback) {
    final value = 'zenda.seed.$key'.tr();
    return value == 'zenda.seed.$key' ? fallback : value;
  }

  /// Gives a workspace tidy Zenda spaces, once per workspace:
  /// removes AppFlowy's template page and puts loose pages in a space.
  static Future<void> normalize({
    required String workspaceId,
    required fixnum.Int64 userId,
  }) async {
    if (await _kv.get(_normalizedKey(workspaceId)) != null) return;
    final service = WorkspaceService(workspaceId: workspaceId, userId: userId);
    final List<ViewPB>? public =
        await service.getPublicViews().fold((s) => s, (_) => null);
    final List<ViewPB>? private =
        await service.getPrivateViews().fold((s) => s, (_) => null);
    if (public == null || private == null) return;

    final roots = [...public, ...private];
    final spaces = roots.where((v) => v.isSpace).toList();
    final loose = roots.where((v) => !v.isSpace).toList();

    // AppFlowy's "General" space template with its "Vault Mode" page.
    for (final space in spaces) {
      final children = await ViewBackendService.getChildViews(viewId: space.id)
          .fold((s) => s, (_) => <ViewPB>[]);
      for (final child in children) {
        if (child.name == 'Vault Mode') {
          await _deleteForever(child.id);
        }
      }
      if (space.name == 'General') {
        await ViewBackendService.updateView(
          viewId: space.id,
          name: _spaceName('generalSpace', 'General'),
        );
      }
    }

    if (spaces.isEmpty) {
      final space = await createSpace(
        service,
        _spaceName('personalSpace', 'Personal'),
      );
      if (space != null) {
        for (final view in loose.reversed) {
          await ViewBackendService.moveViewV2(
            viewId: view.id,
            newParentId: space.id,
            prevViewId: null,
          );
        }
      }
    }
    await _kv.set(_normalizedKey(workspaceId), '1');
  }

  static Future<ViewPB?> createSpace(
    WorkspaceService service,
    String name,
  ) async {
    final extra = {
      ViewExtKeys.isSpaceKey: true,
      ViewExtKeys.spaceIconKey: builtInSpaceIcons.first,
      ViewExtKeys.spaceIconColorKey: builtInSpaceColors.first,
      ViewExtKeys.spacePermissionKey: SpacePermission.publicToAll.index,
      ViewExtKeys.spaceCreatedAtKey: DateTime.now().millisecondsSinceEpoch,
    };
    final result = await service.createView(
      name: name,
      viewSection: ViewSectionPB.Public,
      extra: jsonEncode(extra),
    );
    return result.fold((s) => s, (e) {
      Log.error('zenda: create space failed: $e');
      return null;
    });
  }

  static Future<void> _deleteForever(String viewId) async {
    await ViewBackendService.deleteView(viewId: viewId);
    await TrashService().deleteViews([viewId]);
  }

  static List<int>? documentBytes(List<Node> nodes) {
    final document = Document.blank()..insert([0], nodes);
    return DocumentDataPBFromTo.fromDocument(document)?.writeToBuffer();
  }

  static Future<ViewPB?> createPage(String parentId, ZSeedPage page) async {
    final result = await ViewBackendService.createView(
      layoutType: ViewLayoutPB.Document,
      parentViewId: parentId,
      name: page.name,
      initialDataBytes: documentBytes(page.nodes()),
    );
    final view = result.fold((s) => s, (e) {
      Log.error('zenda: create page failed: $e');
      return null;
    });
    if (view == null) return null;
    for (final child in page.children) {
      await createPage(view.id, child);
    }
    return view;
  }

  static Future<void> _seedPhysics({
    required fixnum.Int64 userId,
    required String returnTo,
  }) async {
    final request = CreateWorkspacePB.create()
      ..name = kPhysicsWorkspaceName
      ..workspaceType = WorkspaceTypePB.LocalW;
    final created = await UserEventCreateWorkspace(request).send();
    final workspace = created.fold((s) => s, (e) {
      Log.error('zenda: create physics workspace failed: $e');
      return null;
    });
    if (workspace == null) return;

    try {
      await _open(workspace.workspaceId);
      final id = await _currentWorkspaceId();
      if (id != workspace.workspaceId) return;
      final service = WorkspaceService(workspaceId: id!, userId: userId);

      // remove the template content of a new workspace
      final public =
          await service.getPublicViews().fold((s) => s, (_) => <ViewPB>[]);
      final private =
          await service.getPrivateViews().fold((s) => s, (_) => <ViewPB>[]);
      for (final view in [...public, ...private]) {
        await _deleteForever(view.id);
      }

      final favorites = <String>[];
      for (final seedSpace in physicsSeed) {
        final space = await createSpace(service, seedSpace.name);
        if (space == null) continue;
        for (final page in seedSpace.pages) {
          final view = await createPage(space.id, page);
          if (view == null) continue;
          if (kPhysicsFavorites.contains(page.name)) favorites.add(view.id);
          final children = await ViewBackendService.getChildViews(
            viewId: view.id,
          ).fold((s) => s, (_) => <ViewPB>[]);
          favorites.addAll(
            children
                .where((c) => kPhysicsFavorites.contains(c.name))
                .map((c) => c.id),
          );
        }
      }
      if (favorites.isNotEmpty) {
        await FolderEventToggleFavorite(
          RepeatedViewIdPB(items: favorites),
        ).send();
      }
      await _kv.set(_normalizedKey(workspace.workspaceId), '1');
    } finally {
      await _open(returnTo);
    }
  }
}
