// Driver for the Zenda emulator tests (flutter drive). Screenshots taken with
// binding.takeScreenshot() are written to $ZENDA_SHOTS (or build/shots).
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final dir = Platform.environment['ZENDA_SHOTS'] ?? 'build/shots';
  await Directory(dir).create(recursive: true);
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      await File('$dir/$name.png').writeAsBytes(bytes);
      return true;
    },
  );
}
