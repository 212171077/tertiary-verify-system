import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

import '../test/mobile_ui.dart';
import 'live_mobile_test.dart' as live;

// This second device phase is intentionally separate from the initial mobile
// suite. The web UI mutates the same DB between the two Flutter launches.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const raw = String.fromEnvironment('TV_CROSS_PLATFORM_CASES');
  if (raw.isEmpty) {
    throw StateError('Run bash run-mobile-e2e-tests.sh --cross-platform');
  }
  final manifest = jsonDecode(raw) as Map<String, dynamic>;
  final reports = (manifest['reports'] as List).cast<Map<String, dynamic>>();
  final contact = manifest['contact'] as Map<String, dynamic>;
  if (reports.length != 3 ||
      reports.map((r) => r['key']).toSet().length != 3 ||
      reports.any(
        (r) =>
            !(r['reporter'] as String).endsWith('@example.invalid') ||
            !RegExp(
              r'^6[6-8]-cross-platform-[a-z-]+$',
            ).hasMatch(r['screenshot'] as String),
      )) {
    throw StateError('Invalid isolated cross-platform test cases');
  }
  setUpAll(live.guard);
  MobileUi screen(WidgetTester tester) => MobileUi(tester, (name) async {
    // The same host screenshot server and report directory are reused.
    await tester.pump(const Duration(milliseconds: 200));
    final response = await http
        .post(
          Uri.parse(
            'http://127.0.0.1:${live.screenshotPort}/capture/${live.runId}/$name',
          ),
        )
        .timeout(const Duration(seconds: 35));
    if (response.statusCode != 200) {
      throw StateError('Screenshot $name failed: HTTP ${response.statusCode}');
    }
  });
  for (final entry in reports) {
    testWidgets('mobile sees web-updated ${entry['key']} report', (
      tester,
    ) async {
      final reporter = entry['reporter'] as String;
      // Read the very same original mobile acknowledgement, not an injected
      // reference or newly-created report.
      final reference = await live.referenceFor(reporter);
      await screen(tester).checkStatus(
        reference,
        entry['institution'] as String,
        screenshotName: entry['screenshot'] as String,
        expectedReportType: entry['reportType'] as String,
        expectedStatus: entry['status'] as String,
      );
      // The mobile status sheet directs the reporter to email for details.
      // Confirm their *new* feedback, status and original reference in the
      // actual isolated SMTP delivery, not the earlier Submitted email.
      final notification = await live.mailBody(
        reporter,
        'Status of Reported Institution',
        contains: entry['feedback'] as String,
      );
      expect(notification, contains(reference));
      expect(notification, contains(entry['status'] as String));
    });
  }
  testWidgets(
    'mobile and web contact messages have acknowledgements and support delivery',
    (tester) async {
      for (final source in ['mobile', 'web']) {
        final reporter = contact['${source}Reporter'] as String;
        final text = contact['${source}Message'] as String;
        expect(reporter, endsWith('@example.invalid'));
        await live.mailBody(reporter, 'Thank you for Contacting us');
        final support = await live.mailBody(
          'support@example.invalid',
          'Tertiary Verify Contact us',
          contains: text,
        );
        expect(support, contains(reporter));
      }
    },
  );
}
