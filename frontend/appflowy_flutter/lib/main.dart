import 'package:google_fonts/google_fonts.dart';
import 'package:scaled_app/scaled_app.dart';

import 'startup/startup.dart';

Future<void> main() async {
  ScaledWidgetsFlutterBinding.ensureInitialized(
    scaleFactor: (_) => 1.0,
  );

  // Zenda is fully offline: never download fonts.
  GoogleFonts.config.allowRuntimeFetching = false;

  await runAppFlowy();
}
