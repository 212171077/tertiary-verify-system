import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';
import 'screenshot_server.dart';

Future<void> main() async {
  final output = Platform.environment['TV_MOBILE_REPORT_DIR'];
  final device = Platform.environment['TV_MOBILE_DEVICE'];
  final runId = Platform.environment['TV_E2E_RUN_ID'];
  final port = int.tryParse(
    Platform.environment['TV_MOBILE_SCREENSHOT_PORT'] ?? '',
  );
  if (output == null ||
      output.isEmpty ||
      device == null ||
      runId == null ||
      port == null ||
      port < 1024 ||
      port > 65535) {
    throw StateError('Use the root mobile test runner.');
  }
  final phase = Platform.environment['TV_MOBILE_PHASE'] ?? 'live';
  if (phase != 'live' && phase != 'cross-platform-verify') {
    throw StateError('Unknown mobile test phase.');
  }
  final responseDirectory = phase == 'live'
      ? output
      : '$output/cross-platform-mobile';
  await Directory(responseDirectory).create(recursive: true);
  final server = await startScreenshotServer(
    output: output,
    device: device,
    runId: runId,
    port: port,
  );
  stdout.writeln('Android screenshot server ready on loopback:${server.port}');
  try {
    await integrationDriver(
      writeResponseOnFailure: true,
      responseDataCallback: (data) async {
        await writeResponseData(
          data ?? {},
          destinationDirectory: responseDirectory,
        );
      },
    );
  } finally {
    await server.close(force: true);
  }
}
