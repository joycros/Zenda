// Zenda integration tests: helpers shared by the two runs.
//
// These tests launch the real app (real data directory, not a temporary one),
// so the second run can check that what the first run wrote survived an app
// restart (force-stop between the two runs, see .github/scripts/emulator-test.sh).
import 'dart:convert';
import 'dart:io';

import 'package:appflowy/mobile/presentation/home/home.dart';
import 'package:appflowy/startup/entry_point.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/workspace/application/settings/application_data_storage.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/plugins/document/application/document_service.dart';
import 'package:appflowy_backend/dispatch/dispatch.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../shared/base.dart';

const kFirstWorkspace = 'Çalışma alanım';
const kSecondWorkspace = 'İkinci alan';
const kPhysics = 'Physics Department';
const kTrashNote = 'Silinecek not';
const kNoteTitle = 'Zenda deneme notu';
const kNoteBody = 'Kalici test 4821';

final workspaceNameFinder = find.byKey(const ValueKey('zenda_workspace_name'));

Future<void> launchZenda(WidgetTester tester) async {
  // Use the same data folder as the release app (not a test sandbox), so the
  // second run really reopens what the first run saved.
  final support = await getApplicationSupportDirectory();
  final dataDir = Directory(p.join(support.path, 'data'));
  await dataDir.create(recursive: true);
  MockApplicationDataStorage.initialPath = dataDir.path;
  await FlowyRunner.run(
    AppFlowyApplication(),
    IntegrationMode.integrationTest,
  );
  await tester.pumpUntilFound(
    find.byType(MobileHomeScreen),
    timeout: const Duration(seconds: 60),
  );
  await tester.pumpUntilFound(
    workspaceNameFinder,
    timeout: const Duration(seconds: 30),
  );
  await tester.pumpAndSettle();
}

String currentWorkspaceName(WidgetTester tester) {
  final widget = tester.widget<Text>(workspaceNameFinder);
  return widget.data ?? '';
}

bool _surfaceConverted = false;

/// Saves a screenshot through the flutter drive driver.
Future<void> shot(WidgetTester tester, String name) async {
  final binding = IntegrationTestWidgetsFlutterBinding.instance;
  if (!_surfaceConverted && Platform.isAndroid) {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConverted = true;
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 600));
  try {
    await binding.takeScreenshot(name);
  } catch (e) {
    // screenshots are a bonus; never fail a test for them
    debugPrint('screenshot $name failed: $e');
  }
}

/// Waits until the home header shows [name].
Future<void> waitForWorkspace(WidgetTester tester, String name) async {
  for (var i = 0; i < 60; i++) {
    if (tester.any(workspaceNameFinder) &&
        currentWorkspaceName(tester) == name) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 500));
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
  expect(currentWorkspaceName(tester), name);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.pumpUntilFound(finder, timeout: const Duration(seconds: 15));
  await tester.tap(finder.first, warnIfMissed: false);
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
}

Future<void> closeSheet(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
}

Future<List<UserWorkspacePB>> allWorkspaces() async {
  final result = await UserEventGetAllWorkspace().send();
  return result.fold((s) => s.items, (e) => throw Exception(e.msg));
}

Future<void> openWorkspaceMenu(WidgetTester tester) async {
  await tester.tap(workspaceNameFinder);
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
  await tester.pumpUntilFound(
    find.byKey(const ValueKey('zenda_workspace_create')),
  );
}

/// Finds the note created by the first run in the current workspace and
/// returns its document text (as the protobuf dump), or null.
Future<String?> findNoteText() async {
  final views = await ViewBackendService.getAllViews();
  final list = views.fold((s) => s.items, (e) => throw Exception(e.msg));
  for (final view in list) {
    if (view.name == kNoteTitle) {
      final data = await DocumentService().openDocument(documentId: view.id);
      return data.fold((s) => s.toString(), (e) => throw Exception(e.msg));
    }
  }
  return null;
}

/// The round "…" button of the home header sits at the right edge, whatever
/// the length of the workspace name.
void expectMoreButtonAtRightEdge(WidgetTester tester) {
  final view = tester.view;
  final width = view.physicalSize.width / view.devicePixelRatio;
  final rect = tester.getRect(find.byKey(const ValueKey('zenda_home_more')));
  expect(
    width - rect.right,
    closeTo(ZSizes.hPad, 2),
    reason: '"…" button is not at the right edge',
  );
}

/// Pumps until [finder] finds nothing (at most 10 seconds).
Future<void> waitUntilGone(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40 && tester.any(finder); i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(finder, findsNothing);
}

/// Every block of every page in the open workspace was saved with its data
/// (a block saved as "{}" shows a parse error, e.g. the callouts in v1.0.1),
/// and every table fits the screen width.
Future<void> expectSeedBlocksIntact(WidgetTester tester) async {
  final views = await ViewBackendService.getAllViews();
  final list = views.fold((s) => s.items, (e) => throw Exception(e.msg));
  final view = tester.view;
  final screen = view.physicalSize.width / view.devicePixelRatio;
  var checked = 0;
  for (final page in list) {
    if (page.layout != ViewLayoutPB.Document || page.isSpace) continue;
    final data = await DocumentService().openDocument(documentId: page.id);
    final doc = data.fold((s) => s, (e) => null);
    if (doc == null) continue;
    for (final block in doc.blocks.values) {
      if (_textBlockTypes.contains(block.ty)) {
        // the text is either in the block's data or in a separate text
        // entry (externalId); a block saved as "{}" has neither
        expect(
          block.data.contains('delta') || block.externalId.isNotEmpty,
          isTrue,
          reason: '${block.ty} in "${page.name}" was saved without its text',
        );
        checked++;
      }
      if (block.ty == 'callout') {
        // v1.0.1 saved sample callouts as "{}" (parse error on screen)
        expect(
          block.data.contains('icon_type'),
          isTrue,
          reason: 'callout in "${page.name}" was saved empty',
        );
      }
      if (block.ty == 'simple_table') {
        final attrs = jsonDecode(block.data) as Map<String, dynamic>;
        final widths = (attrs['column_widths'] as Map?)?.values ?? [];
        final total = widths.fold<double>(0, (a, b) => a + (b as num));
        expect(total, greaterThan(0), reason: 'table in "${page.name}"');
        expect(
          total,
          lessThanOrEqualTo(screen - 40),
          reason: 'table in "${page.name}" is wider than the screen',
        );
      }
    }
  }
  expect(checked, greaterThan(0));
}

const _textBlockTypes = {
  'callout',
  'heading',
  'quote',
  'toggle_list',
  'todo_list',
  'bulleted_list',
  'numbered_list',
};
