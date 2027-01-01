import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import '../test/mobile_ui.dart';

const runId = String.fromEnvironment('TV_E2E_RUN_ID');
const apiPort = int.fromEnvironment('TV_E2E_WEB_PORT');
const mailPort = int.fromEnvironment('TV_E2E_MAIL_PORT');
const screenshotPort = int.fromEnvironment('TV_MOBILE_SCREENSHOT_PORT');
const base = 'http://127.0.0.1:$apiPort';
const mail = 'http://127.0.0.1:$mailPort';
const institutionEmail = 'mobile-institution@example.invalid';
const linkedEmail = 'mobile-linked@example.invalid';
const manualEmail = 'mobile-manual@example.invalid';
const contactEmail = 'mobile-contact@example.invalid';

Future<dynamic> getJson(String url) async {
  final client = http.Client();
  try {
    final response = await client
        .send(http.Request('GET', Uri.parse(url))..followRedirects = false)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw StateError('HTTP ${response.statusCode}: $url');
    }
    return jsonDecode(await response.stream.bytesToString());
  } finally {
    client.close();
  }
}

Future<void> guard() async {
  if (!RegExp(r'^tv-e2e-[a-f0-9]{16}$').hasMatch(runId) ||
      apiPort < 1024 ||
      apiPort > 65535 ||
      mailPort < 1024 ||
      mailPort > 65535 ||
      screenshotPort < 1024 ||
      screenshotPort > 65535 ||
      apiPort == mailPort ||
      apiPort == screenshotPort ||
      mailPort == screenshotPort) {
    throw StateError(
      'Run through run-mobile-e2e-tests.sh; refusing to launch.',
    );
  }
  final ready = await getJson('$base/api/test/e2e-ready');
  if (ready['ready'] != true ||
      ready['runId'] != runId ||
      ready['database'] != 'tertiary_verify_e2e') {
    throw StateError(
      'Wrong database or test stack identity. Refusing to launch.',
    );
  }
  // Only now can any app widget be mounted. Never use production host in tests.
  TertiaryVerifyService.hostName = '$base/api/tertiary_verify';
}

Future<String> mailBody(
  String recipient,
  String subject, {
  String? contains,
}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 45));
  do {
    final result = await getJson('$mail/api/v1/messages');
    for (final message in (result['messages'] ?? [])) {
      if (message['Subject'] != subject ||
          !(message['To'] as List).any((to) => to['Address'] == recipient)) {
        continue;
      }
      final body = await getJson('$mail/api/v1/message/${message['ID']}');
      final content = '${body['Text']} ${body['HTML']}';
      if (contains == null || content.contains(contains)) return content;
    }
    await Future<void>.delayed(const Duration(seconds: 1));
  } while (DateTime.now().isBefore(deadline));
  throw StateError('Mailpit did not receive "$subject" for $recipient');
}

Future<String> referenceFor(String recipient) async {
  final content = await mailBody(
    recipient,
    'Reference Number for Reported Institution',
  );
  final reference = RegExp(r'\b[A-F0-9]{32}\b').firstMatch(content)?.group(0);
  if (reference == null) {
    throw StateError('Reference missing from acknowledgement email');
  }
  return reference;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  MobileUi ui(WidgetTester tester) => MobileUi(tester, (name) async {
    // Capture the actual emulator display on the host. Avoid converting
    // Flutter's Android rendering surface, which can hang on some emulators.
    // ignore: avoid_print
    print('Capturing $name');
    await tester.pump(const Duration(milliseconds: 200));
    final response = await http
        .post(
          Uri.parse('http://127.0.0.1:$screenshotPort/capture/$runId/$name'),
        )
        .timeout(const Duration(seconds: 35));
    if (response.statusCode != 200) {
      throw StateError('Screenshot $name failed: HTTP ${response.statusCode}');
    }
    // ignore: avoid_print
    print('Captured $name');
  });

  setUpAll(guard);
  // Fresh navigation state before every scenario; stack/database remain isolated
  // for the duration of one run. Mail and report persistence checked independently.
  testWidgets(
    'institution directory, details, course and visibility boundaries',
    (tester) async {
      await ui(tester).institutionSearch();
    },
  );

  testWidgets('course directory and institution navigation', (tester) async {
    await ui(tester).courseSearch();
  });

  testWidgets('contact validation and real SMTP delivery', (tester) async {
    await ui(tester).contact(contactEmail);
    await mailBody(
      'support@example.invalid',
      'Tertiary Verify Contact us',
      contains: 'Mobile E2E contact message',
    );
    await mailBody(contactEmail, 'Thank you for Contacting us');
  });

  testWidgets(
    'report institution wizard, persist, email and track the new report',
    (tester) async {
      await ui(tester).reportInstitution(institutionEmail);
      final reference = await referenceFor(institutionEmail);
      await ui(tester).checkStatus(reference, 'Mobile E2E Bogus College');
      await mailBody(
        institutionEmail,
        'Status of Reported Institution',
        contains: reference,
      );
    },
  );

  testWidgets('report a linked course through lookup choices', (tester) async {
    await ui(tester).reportCourse(linkedEmail, manual: false);
    await referenceFor(linkedEmail);
  });

  testWidgets('report a manually entered course without a selected course ID', (
    tester,
  ) async {
    await ui(tester).reportCourse(manualEmail, manual: true);
    await referenceFor(manualEmail);
  });

  testWidgets(
    'reference help, validation, unknown/deleted references and seeded status',
    (tester) async {
      await ui(
        tester,
      ).checkStatus('E2E-mobile', 'E2E Report mobile', info: true);
      await mailBody(
        'reporter-mobile@example.invalid',
        'Status of Reported Institution',
        contains: 'E2E-mobile',
      );
    },
  );

  testWidgets('contact failure while the isolated API is unreachable', (
    tester,
  ) async {
    // Deliberately use an unforwarded loopback port; no request can leave device.
    await ui(tester).openHome();
    await ui(tester).go('Contact us');
    TertiaryVerifyService.hostName = 'http://127.0.0.1:1/api/tertiary_verify';
    try {
      await ui(tester).contact(
        'mobile-failure@example.invalid',
        failure: true,
        alreadyOpen: true,
      );
    } finally {
      TertiaryVerifyService.hostName = '$base/api/tertiary_verify';
    }
  });
}
