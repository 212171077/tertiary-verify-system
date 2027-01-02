import 'dart:convert';
import 'dart:io';

typedef ScreenCapture = Future<List<int>> Function(String device);

Future<List<int>> adbScreenshot(String device) async {
  // GNU timeout is also used by the Ubuntu runner for ADB readiness.
  final result = await Process.run(
    'timeout',
    ['20s', 'adb', '-s', device, 'exec-out', 'screencap', '-p'],
    stdoutEncoding: null,
    stderrEncoding: utf8,
  );
  if (result.exitCode != 0) {
    throw StateError(
      'ADB screenshot failed (${result.exitCode}): ${result.stderr}',
    );
  }
  return result.stdout as List<int>;
}

/// Only accepts named checkpoints from this run, via the dedicated emulator's
/// adb reverse mapping. No screenshot bytes travel through Flutter's VM service.
Future<HttpServer> startScreenshotServer({
  required String output,
  required String device,
  required String runId,
  required int port,
  ScreenCapture capture = adbScreenshot,
}) async {
  if (!RegExp(r'^emulator-[0-9]+$').hasMatch(device) ||
      !RegExp(r'^tv-e2e-[a-f0-9]{16}$').hasMatch(runId)) {
    throw ArgumentError('Expected dedicated test emulator and run ID.');
  }
  final screenshots = Directory('$output/screenshots');
  await screenshots.create(recursive: true);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  var capturing = false;
  server.listen((request) async {
    final response = request.response;
    final segments = request.uri.pathSegments;
    if (request.method != 'POST' ||
        segments.length != 3 ||
        segments[0] != 'capture' ||
        segments[1] != runId ||
        !RegExp(r'^[0-9]{2}-[a-z0-9-]+$').hasMatch(segments[2])) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }
    if (capturing) {
      response.statusCode = HttpStatus.conflict;
      await response.close();
      return;
    }
    capturing = true;
    final name = segments[2];
    try {
      final bytes = await capture(device).timeout(const Duration(seconds: 25));
      const signature = [137, 80, 78, 71, 13, 10, 26, 10];
      if (bytes.length <= signature.length ||
          !List.generate(
            signature.length,
            (i) => bytes[i] == signature[i],
          ).every((matches) => matches)) {
        throw StateError('ADB did not return a PNG for $name');
      }
      await File(
        '${screenshots.path}/$name.png',
      ).writeAsBytes(bytes, flush: true);
      response.statusCode = HttpStatus.ok;
      response.write('Captured $name');
      stdout.writeln('Saved screenshot $name');
    } catch (error) {
      stderr.writeln('Screenshot $name failed: $error');
      response.statusCode = HttpStatus.badGateway;
    } finally {
      capturing = false;
      await response.close();
    }
  });
  return server;
}
