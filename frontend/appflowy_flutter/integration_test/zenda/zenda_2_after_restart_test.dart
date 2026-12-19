// Zenda run 2 (after the app process was stopped, data kept): everything
// from run 1 is still there and the sample workspace was not added again.
import 'package:appflowy/plugins/trash/application/trash_service.dart';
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
  });
}
