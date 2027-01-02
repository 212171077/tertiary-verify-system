import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../test_driver/screenshot_server.dart';

// The shared Flutter test configuration installs a mock HttpClient that
// returns 400 for every request. Only this host-side suite needs actual HTTP
// to exercise the screenshot server bound to 127.0.0.1. The base override
// creates the real client without changing global widget-test HTTP isolation.
class _LoopbackHttpOverrides extends HttpOverrides {}

void main() {
  const runId = 'tv-e2e-1234567812345678';
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jX1sAAAAASUVORK5CYII=',
  );
  late Directory temp;
  late HttpClient client;
  HttpServer? server;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('tv-screenshot-test');
    client = _LoopbackHttpOverrides().createHttpClient(null)
      ..findProxy = (_) => 'DIRECT';
  });
  tearDown(() async {
    client.close(force: true);
    await server?.close(force: true);
    server = null;
    await temp.delete(recursive: true);
  });

  Future<int> request(String path, {String method = 'POST'}) async {
    final req = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${server!.port}/$path'),
    );
    final res = await req.close();
    await res.drain<void>();
    return res.statusCode;
  }

  test('writes the actual capture immediately to the named PNG', () async {
    server = await startScreenshotServer(
      output: temp.path,
      device: 'emulator-5554',
      runId: runId,
      port: 0,
      capture: (device) async {
        expect(device, 'emulator-5554');
        return png;
      },
    );
    expect(await request('capture/$runId/01-welcome'), 200);
    expect(
      await File('${temp.path}/screenshots/01-welcome.png').readAsBytes(),
      png,
    );
  });

  test(
    'rejects unrelated run IDs, path traversal and wrong HTTP methods',
    () async {
      var calls = 0;
      server = await startScreenshotServer(
        output: temp.path,
        device: 'emulator-5554',
        runId: runId,
        port: 0,
        capture: (_) async {
          calls++;
          return png;
        },
      );
      expect(await request('capture/invalid/01-welcome'), 404);
      expect(await request('capture/$runId/..%2Fbad'), 404);
      expect(await request('capture/$runId/01-welcome', method: 'GET'), 404);
      expect(calls, 0);
    },
  );

  test(
    'rejects broken PNGs rather than reporting successful captures',
    () async {
      server = await startScreenshotServer(
        output: temp.path,
        device: 'emulator-5554',
        runId: runId,
        port: 0,
        capture: (_) async => [1, 2, 3],
      );
      expect(await request('capture/$runId/01-welcome'), 502);
      expect(
        await File('${temp.path}/screenshots/01-welcome.png').exists(),
        false,
      );
    },
  );
}
