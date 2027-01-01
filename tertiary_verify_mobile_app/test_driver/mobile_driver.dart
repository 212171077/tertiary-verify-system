import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final output = Platform.environment['TV_MOBILE_REPORT_DIR'];
  if (output == null || output.isEmpty) {
    throw StateError('TV_MOBILE_REPORT_DIR is required; use the root runner.');
  }
  final screenshots = Directory('$output/screenshots');
  await screenshots.create(recursive: true);
  await integrationDriver(
    writeResponseOnFailure: true,
    responseDataCallback: (data) async {
      // Screenshot bytes already saved as PNGs; avoid duplicating them in JSON.
      final summary = Map<String, dynamic>.from(data ?? {})
        ..remove('screenshots');
      await writeResponseData(summary, destinationDirectory: output);
    },
    onScreenshot: (name, bytes, [args]) async {
      if (!RegExp(r'^[a-z0-9-]+$').hasMatch(name) ||
          bytes.length < 8 ||
          bytes[0] != 137 ||
          bytes[1] != 80 ||
          bytes[2] != 78 ||
          bytes[3] != 71) {
        return false;
      }
      await File(
        '${screenshots.path}/$name.png',
      ).writeAsBytes(bytes, flush: true);
      return true;
    },
  );
}
