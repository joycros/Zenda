// Zenda run 1: offline start, no sign-in, workspace name header (no avatar),
// create + edit a note, create a second workspace and switch back.
import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/mobile/presentation/presentation.dart';
import 'package:appflowy/user/presentation/screens/screens.dart';
import 'package:easy_localization/easy_localization.dart';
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

    // 2. Top-left shows the workspace name and no bear / user avatar.
    expect(currentWorkspaceName(tester), kFirstWorkspace);
    expect(find.text('🐻'), findsNothing);

    // 3. Create a note with the bottom "+" button, give it a title and text.
    final addButton = find.byKey(BottomNavigationBarItemType.add.valueKey);
    await tester.tapButton(addButton);
    await tester.pumpUntilFound(find.byType(MobileDocumentScreen));
    expect(find.byType(MobileDocumentScreen), findsOneWidget);

    final title = tester.editor.findDocumentTitle('');
    await tester.pumpUntilFound(title);
    await tester.enterText(title, kNoteTitle);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ime.insertText(kNoteBody);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // the backend has the note and its text
    final text = await findNoteText();
    expect(text, isNotNull, reason: 'note was not saved');
    expect(text!.contains(kNoteBody), isTrue, reason: 'note text not saved');

    // back to home
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.pumpUntilFound(workspaceNameFinder);

    // 4. Create a second workspace; the app switches to it.
    await openWorkspaceMenu(tester);
    await tester.tapButtonWithName(LocaleKeys.workspace_create.tr());
    await tester.pumpUntilFound(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), kSecondWorkspace);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    for (var i = 0; i < 40; i++) {
      if (tester.any(workspaceNameFinder) &&
          currentWorkspaceName(tester) == kSecondWorkspace) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(currentWorkspaceName(tester), kSecondWorkspace);
    final workspaces = await allWorkspaces();
    expect(workspaces.map((w) => w.name), contains(kSecondWorkspace));
    expect(workspaces.map((w) => w.name), contains(kFirstWorkspace));
    // the new workspace doesn't contain the note of the first one
    expect(await findNoteText(), isNull);

    // 5. Switch back to the first workspace; the note is there.
    await openWorkspaceMenu(tester);
    await tester.tapButton(find.text(kFirstWorkspace, findRichText: true).last);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    for (var i = 0; i < 40; i++) {
      if (tester.any(workspaceNameFinder) &&
          currentWorkspaceName(tester) == kFirstWorkspace) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(currentWorkspaceName(tester), kFirstWorkspace);
    final again = await findNoteText();
    expect(again, isNotNull);
    expect(again!.contains(kNoteBody), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });
}
