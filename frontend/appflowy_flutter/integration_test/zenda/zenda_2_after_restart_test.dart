// Zenda run 2 (after the app process was stopped, data kept): everything
// from run 1 is still there and the sample workspace was not added again.
import 'dart:convert';

import 'package:appflowy/mobile/presentation/presentation.dart';
import 'package:appflowy/plugins/trash/application/trash_service.dart';
import 'package:appflowy/workspace/application/user/user_workspace_bloc.dart';
import 'package:appflowy/zenda/export/zenda_export.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../shared/util.dart';
import 'zenda_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('zenda data survives a restart', (tester) async {
    await launchZenda(tester);

    // opens in the workspace that was open last
    expect(currentWorkspaceName(tester), kFirstWorkspace);

    final workspaces = await allWorkspaces();
    final names = workspaces.map((w) => w.name).toList();
    expect(names, contains(kFirstWorkspace));
    expect(names, contains(kSecondWorkspace));
    expect(names.where((n) => n == kPhysics).length, 1);
    expect(
      workspaces.firstWhere((w) => w.name == kSecondWorkspace).icon,
      'zicon:book',
    );

    final text = await findNoteText();
    expect(text, isNotNull, reason: 'note lost after restart');
    expect(
      text!.contains(kNoteBody),
      isTrue,
      reason: 'text lost after restart',
    );

    // the trash keeps its note
    final trash = await TrashService().readTrash();
    expect(
      trash.fold((s) => s.items.map((t) => t.name), (_) => <String>[]),
      contains(kTrashNote),
    );

    // the app stayed in Turkish
    expect(find.text('Son açılanlar'), findsOneWidget);
    await tester.pumpUntilFound(
      find.text(kNoteTitle, findRichText: true, skipOffstage: false),
      timeout: const Duration(seconds: 15),
    );
    await shot(tester, '30-yeniden-acilis');

    // v1.0.2: export builds a real zip with the note in it.
    final wsState =
        tester.element(workspaceNameFinder).read<UserWorkspaceBloc>().state;
    final zip = await zBuildWorkspaceZip(
      workspaceId: wsState.currentWorkspace!.workspaceId,
      workspaceName: wsState.currentWorkspace!.name,
      userId: wsState.userProfile.id,
    );
    expect(zip, isNotNull, reason: 'export made no zip');
    expect(zip!.existsSync(), isTrue);
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final noteFile = archive.files.where(
      (f) => f.isFile && f.name.endsWith('$kNoteTitle.md'),
    );
    expect(noteFile, isNotEmpty, reason: 'note missing from the zip');
    expect(
      utf8.decode(noteFile.first.content as List<int>),
      contains(kNoteBody),
    );

    // v1.0.2: light theme reaches every screen.
    await tapKey(tester, 'zenda_home_more');
    await tapKey(tester, 'zenda_menu_settings');
    await tapKey(tester, 'zenda_settings_theme');
    await tapKey(tester, 'zenda_option_Açık');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(ZColors.isDark, isFalse);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
      ZPalette.light.bg,
    );
    await shot(tester, '40-acik-ayarlar');
    await tapKey(tester, 'zenda_back');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(
      tester.widget<Text>(workspaceNameFinder).style?.color,
      ZPalette.light.text,
    );
    expectMoreButtonAtRightEdge(tester);
    await shot(tester, '41-acik-ana-sayfa');
    // no grey band behind the status bar in the light theme
    final region = tester
        .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        )
        .first;
    expect(region.value.statusBarColor, Colors.transparent);
    expect(region.value.statusBarIconBrightness, Brightness.dark);

    await openWorkspaceMenu(tester);
    await shot(tester, '42-acik-calisma-alanlari');
    await closeSheet(tester);

    await tester.tap(find.text(kNoteTitle).first);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await shot(tester, '43-acik-not');
    await tapKey(tester, 'zenda_note_palette');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await shot(tester, '43b-acik-sayfa-stili');
    await closeSheet(tester);
    await tapKey(tester, 'zenda_note_back');
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tapButton(
      find.byKey(BottomNavigationBarItemType.search.valueKey),
    );
    await tester.pumpUntilFound(
      find.byKey(const ValueKey('zenda_search_field')),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await shot(tester, '44-acik-arama');
    await tapKey(tester, 'zenda_search_back');
    await tester.pumpUntilFound(workspaceNameFinder);

    // v1.0.2: the export button in Settings opens the share sheet without
    // an error (the share sheet itself is left open, this is the last step).
    await tapKey(tester, 'zenda_home_more');
    await tapKey(tester, 'zenda_menu_settings');
    await tester.tap(find.byKey(const ValueKey('zenda_settings_export')));
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 6)));
    expect(find.text('Dışa aktarılamadı.'), findsNothing);
    // keep frames running for the end of the test, even if Android paused
    // the app behind the share sheet
    // ignore: invalid_use_of_protected_member
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
}
