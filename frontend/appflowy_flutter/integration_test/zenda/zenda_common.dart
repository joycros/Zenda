// Zenda integration tests: helpers shared by the two runs.
//
// These tests launch the real app (real data directory, not a temporary one),
// so the second run can check that what the first run wrote survived an app
// restart (force-stop between the two runs, see .github/scripts/emulator-test.sh).
import 'dart:io';

import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/mobile/presentation/home/home.dart';
import 'package:appflowy/startup/entry_point.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/workspace/application/settings/application_data_storage.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/plugins/document/application/document_service.dart';
import 'package:appflowy_backend/dispatch/dispatch.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../shared/base.dart';

const kFirstWorkspace = 'Çalışma alanım';
const kSecondWorkspace = 'İkinci alan';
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
  final widget = tester.widget(workspaceNameFinder);
  // FlowyText exposes `text`
  return (widget as dynamic).text as String;
}

Future<List<UserWorkspacePB>> allWorkspaces() async {
  final result = await UserEventGetAllWorkspace().send();
  return result.fold((s) => s.items, (e) => throw Exception(e.msg));
}

Future<void> openWorkspaceMenu(WidgetTester tester) async {
  await tester.tap(workspaceNameFinder);
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
  await tester.pumpUntilFound(
    find.text(LocaleKeys.workspace_create.tr(), findRichText: true),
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
