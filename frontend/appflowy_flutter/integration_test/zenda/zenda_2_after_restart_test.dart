// Zenda run 2 (after the app was force-stopped): everything from run 1 is
// still there.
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
    expect(find.text('🐻'), findsNothing);

    final names = (await allWorkspaces()).map((w) => w.name).toList();
    expect(names, contains(kFirstWorkspace));
    expect(names, contains(kSecondWorkspace));

    final text = await findNoteText();
    expect(text, isNotNull, reason: 'note lost after restart');
    expect(text!.contains(kNoteBody), isTrue,
        reason: 'text lost after restart');

    // the note is listed on the home page
    await tester.pumpUntilFound(
      find.text(kNoteTitle, findRichText: true, skipOffstage: false),
      timeout: const Duration(seconds: 15),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });
}
