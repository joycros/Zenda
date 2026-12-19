// Zenda run 1 (first launch): offline start, sample workspace, the
// redesigned screens (with screenshots), notes, workspaces and the trash.
import 'package:appflowy/mobile/presentation/presentation.dart';
import 'package:appflowy/plugins/trash/application/trash_service.dart';
import 'package:appflowy/user/presentation/screens/screens.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy_backend/dispatch/dispatch.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/protobuf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../shared/util.dart';
import 'zenda_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('zenda first run', (tester) async {
    await launchZenda(tester);

    // 1. No sign-in screen, the app opens straight to the notes.
    expect(find.byType(SignInScreen), findsNothing);
    expect(find.byType(MobileHomeScreen), findsOneWidget);
    expect(currentWorkspaceName(tester), kFirstWorkspace);
    expect(find.text('🐻'), findsNothing);

    // 2. The English sample workspace was added once, the first one is open.
    final names = (await allWorkspaces()).map((w) => w.name).toList();
    expect(names.where((n) => n == kPhysics).length, 1);
    expect(names, contains(kFirstWorkspace));

    // 3. Settings: switch the app to Turkish (as on the user's phone).
    await tapKey(tester, 'zenda_home_more');
    await shot(tester, '10-ana-sayfa-menusu');
    await tapKey(tester, 'zenda_menu_settings');
    await tapKey(tester, 'zenda_settings_language');
    await tapKey(tester, 'zenda_option_Türkçe');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    // the new language shows at once, without a restart
    await tester.pumpUntilFound(find.text('Ayarlar'));
    expect(find.text('Ayarlar'), findsWidgets);
    expect(find.text('Settings'), findsNothing);
    await shot(tester, '11-ayarlar');
    await tapKey(tester, 'zenda_back');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.pumpUntilFound(workspaceNameFinder);
    // the home screen and the bottom bar switched to Turkish too
    await tester.pumpUntilFound(find.text('Son açılanlar'));
    expect(find.text('Son açılanlar'), findsOneWidget);
    expect(find.text('Ana sayfa'), findsOneWidget);
    expect(find.text('Recently opened'), findsNothing);
    expect(find.text('Home'), findsNothing);
    expectMoreButtonAtRightEdge(tester);
    await shot(tester, '12-ana-sayfa');

    // 4. New note from the bottom bar, title and text.
    await tester.tapButton(
      find.byKey(BottomNavigationBarItemType.add.valueKey),
    );
    await tester.pumpUntilFound(find.byType(MobileDocumentScreen));
    final title = tester.editor.findDocumentTitle('');
    await tester.pumpUntilFound(title);
    await tester.enterText(title, kNoteTitle);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ime.insertText(kNoteBody);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('zenda_note_meta')), findsOneWidget);
    expect(find.byKey(const ValueKey('zenda_note_undo')), findsOneWidget);
    await shot(tester, '13-not-ekrani');

    // the "+" menu opens in the keyboard's place
    final plus = find.byKey(const ValueKey('add_block_toolbar_item'));
    if (tester.any(plus)) {
      await tester.tap(plus);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(
          find.byKey(const ValueKey('zenda_add_block_menu')), findsOneWidget);
      await shot(tester, '14-ekle-menusu');
      await tapKey(tester, 'zenda_toolbar_close_menu');
    }

    final text = await findNoteText();
    expect(text, isNotNull, reason: 'note was not saved');
    expect(text!.contains(kNoteBody), isTrue, reason: 'note text not saved');

    // note "…" menu
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tapKey(tester, 'zenda_note_more');
    expect(find.byKey(const ValueKey('zenda_page_lock')), findsOneWidget);
    await shot(tester, '15-not-menusu');
    await closeSheet(tester);

    // page style sheet (palette button), checked for old blue accents
    await tapKey(tester, 'zenda_note_palette');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await shot(tester, '15b-sayfa-stili');
    await closeSheet(tester);

    // back to home
    await tapKey(tester, 'zenda_note_back');
    await tester.pumpUntilFound(workspaceNameFinder);

    // v1.0.2: the search screen in the new design
    await tester.tapButton(
      find.byKey(BottomNavigationBarItemType.search.valueKey),
    );
    await tester.pumpUntilFound(
      find.byKey(const ValueKey('zenda_search_field')),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('zenda_search_back')), findsOneWidget);
    await shot(tester, '22-arama');
    await tester.enterText(
      find.byKey(const ValueKey('zenda_search_field')),
      'Zenda',
    );
    await tester.pumpUntilFound(
      find.byKey(const ValueKey('zenda_search_results')),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await shot(tester, '23-arama-sonuc');
    await tester.enterText(
      find.byKey(const ValueKey('zenda_search_field')),
      'qqqxyz',
    );
    // the results of the previous words go away
    await waitUntilGone(
      tester,
      find.byKey(const ValueKey('zenda_search_results')),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await shot(tester, '24-arama-sonuc-yok');
    await tapKey(tester, 'zenda_search_back');
    await tester.pumpUntilFound(workspaceNameFinder);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // 5. A second note goes to the trash.
    final current = await FolderEventReadCurrentWorkspace().send();
    final space = current.fold(
      (w) => w.views.firstWhere((v) => v.name.isNotEmpty),
      (e) => throw Exception(e.msg),
    );
    final created = await ViewBackendService.createView(
      layoutType: ViewLayoutPB.Document,
      parentViewId: space.id,
      name: kTrashNote,
    );
    final trashView = created.fold((s) => s, (e) => throw Exception(e.msg));
    // v1.0.2: the note is in "Recently opened" ...
    await FolderEventUpdateRecentViews(
      UpdateRecentViewPayloadPB(viewIds: [trashView.id], addInRecent: true),
    ).send();
    final recentTrashNote = find.descendant(
      of: find.byKey(const ValueKey('zenda_recent_list')),
      matching: find.text(kTrashNote),
    );
    await tester.pumpUntilFound(recentTrashNote);
    // ... and leaves it as soon as it is moved to the trash, without a tap
    await ViewBackendService.deleteView(viewId: trashView.id);
    await waitUntilGone(tester, recentTrashNote);
    // it comes back when restored, and leaves again when deleted
    await TrashService.putback(trashView.id);
    await tester.pumpUntilFound(recentTrashNote);
    await ViewBackendService.deleteView(viewId: trashView.id);
    await waitUntilGone(tester, recentTrashNote);
    await tapKey(tester, 'zenda_home_more');
    await tapKey(tester, 'zenda_menu_trash');
    await tester
        .pumpUntilFound(find.byKey(ValueKey('zenda_trash_$kTrashNote')));
    await shot(tester, '16-cop-kutusu');
    await tapKey(tester, 'zenda_back');
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // 6. Workspace list, create a second workspace; the app switches to it.
    await openWorkspaceMenu(tester);
    await shot(tester, '17-calisma-alanlari');
    await tapKey(tester, 'zenda_workspace_create');
    await tester.pumpUntilFound(find.byKey(const ValueKey('zenda_text_input')));
    await tester.enterText(
      find.byKey(const ValueKey('zenda_text_input')),
      kSecondWorkspace,
    );
    await tapKey(tester, 'zenda_text_input_ok');
    await waitForWorkspace(tester, kSecondWorkspace);
    expect(await findNoteText(), isNull);

    // workspace "…" menu and a thin icon instead of the letter
    await openWorkspaceMenu(tester);
    await tapKey(tester, 'zenda_workspace_more_$kSecondWorkspace');
    await shot(tester, '18-calisma-alani-menusu');
    await tapKey(tester, 'zenda_ws_icon');
    await shot(tester, '19-simge-secici');
    await tapKey(tester, 'zenda_icon_zicon:book');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    final second =
        (await allWorkspaces()).firstWhere((w) => w.name == kSecondWorkspace);
    expect(second.icon, 'zicon:book');

    // 7. The Physics Department sample workspace.
    await openWorkspaceMenu(tester);
    await tester
        .tap(find.byKey(const ValueKey('zenda_workspace_row_$kPhysics')));
    await waitForWorkspace(tester, kPhysics);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Courses'), findsOneWidget);
    expect(find.text('Physical Constants'), findsWidgets);
    expectMoreButtonAtRightEdge(tester);
    await expectSeedBlocksIntact(tester);
    await shot(tester, '20-fizik-alani');

    await tester.tap(find.text('Physical Constants').first);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await shot(tester, '21-fizik-sabitler');
    await tapKey(tester, 'zenda_note_back');
    await tester.pumpUntilFound(workspaceNameFinder);

    // 8. Back to the first workspace; the note is there.
    await openWorkspaceMenu(tester);
    await tester.tap(
      find.byKey(const ValueKey('zenda_workspace_row_$kFirstWorkspace')),
    );
    await waitForWorkspace(tester, kFirstWorkspace);
    final again = await findNoteText();
    expect(again, isNotNull);
    expect(again!.contains(kNoteBody), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });
}
