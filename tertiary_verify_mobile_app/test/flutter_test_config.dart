import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Widget/unit tests run in a Flutter host process without Android/iOS plugin
/// handlers. Stub only device-private persistence, resetting each test so that
/// another scenario's cached results can never alter its assertions.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('tertiary_verify/local_data');
  const history = MethodChannel('tertiary_verify/report_history');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    final values = <String, String>{};
    String? savedReports;
    messenger.setMockMethodCallHandler(history, (call) {
      switch (call.method) {
        case 'read':
          return SynchronousFuture<Object?>(savedReports);
        case 'write':
          savedReports = call.arguments as String;
          return SynchronousFuture<Object?>(null);
        case 'clear':
          savedReports = null;
          return SynchronousFuture<Object?>(null);
        default:
          throw MissingPluginException('Unexpected report history method');
      }
    });
    messenger.setMockMethodCallHandler(channel, (call) {
      final arguments = call.arguments as Map;
      final key = arguments['key'] as String;
      switch (call.method) {
        case 'read':
          return SynchronousFuture<Object?>(values[key]);
        case 'write':
          values[key] = arguments['value'] as String;
          return SynchronousFuture<Object?>(null);
        case 'remove':
          values.remove(key);
          return SynchronousFuture<Object?>(null);
        default:
          throw MissingPluginException('Unexpected local data method');
      }
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(history, null);
  });
  await testMain();
}
