import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'package:tertiary_verify/service/saved_items.dart';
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

Future<dynamic> getJson(
  String url, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final client = http.Client();
  try {
    final response = await client
        .send(http.Request('GET', Uri.parse(url))..followRedirects = false)
        .timeout(timeout);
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

/// Deliberate network failure against an unforwarded loopback port. The
/// actual report/contact payload is subsequently submitted to the isolated API.
Future<void> failThenRetry(
  MobileUi screen,
  String screenshot,
  String field,
  String value,
) async {
  final saved = TertiaryVerifyService.hostName;
  TertiaryVerifyService.hostName = 'http://127.0.0.1:1/api/tertiary_verify';
  try {
    await screen.tap(screen.text('SUBMIT'));
    await screen.wait(screen.text('Service unavailable'));
    await screen.shot(screenshot);
  } finally {
    TertiaryVerifyService.hostName = saved;
  }
  await screen.tap(screen.text('CLOSE'));
  await screen.settle();
  await screen.wait(screen.field(field));
  expect(
    screen.tester.widget<TextField>(screen.field(field)).controller?.text,
    value,
  );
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
    await ui(tester).contact(
      contactEmail,
      beforeSubmit: (screen) => failThenRetry(
        screen,
        '48-contact-retry',
        'Message',
        'Mobile E2E contact message',
      ),
    );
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
      await ui(tester).reportInstitution(
        institutionEmail,
        beforeSubmit: (screen) => failThenRetry(
          screen,
          '49-institution-report-failure',
          'Postal code',
          '1234',
        ),
      );
      final reference = await referenceFor(institutionEmail);
      await ui(tester).checkStatus(
        reference,
        'Mobile E2E Bogus College',
        expectedReportType: 'Bogus Institute',
        expectedStatus: 'Submitted',
      );
      await mailBody(
        institutionEmail,
        'Status of Reported Institution',
        contains: reference,
      );
    },
  );

  testWidgets('report a linked course through lookup choices', (tester) async {
    await ui(tester).reportCourse(
      linkedEmail,
      manual: false,
      beforeSubmit: (screen) => failThenRetry(
        screen,
        '50-course-report-failure',
        'Additional Info',
        'Synthetic report details',
      ),
    );
    final ref = await referenceFor(linkedEmail);
    await ui(tester).checkStatus(
      ref,
      'E2E Public Approved',
      screenshotName: '51-course-report-status',
      expectedReportType: 'Bogus Courses',
      expectedStatus: 'Submitted',
    );
    await mailBody(
      linkedEmail,
      'Status of Reported Institution',
      contains: ref,
    );
  });

  testWidgets('report a manually entered course without a selected course ID', (
    tester,
  ) async {
    await ui(tester).reportCourse(manualEmail, manual: true);
    final ref = await referenceFor(manualEmail);
    await ui(tester).checkStatus(
      ref,
      'E2E Public Approved',
      screenshotName: '52-manual-course-report-status',
      expectedReportType: 'Bogus Courses',
      expectedStatus: 'Submitted',
    );
    await mailBody(
      manualEmail,
      'Status of Reported Institution',
      contains: ref,
    );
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

  // Exercise a realistically populated directory separately from the small
  // boundary fixtures. This is read-only and does not affect persistence counts.
  testWidgets(
    'mobile directory volume, eligibility and institutional browsing',
    (tester) async {
      const api = '$base/api/tertiary_verify';
      final institutions =
          (await getJson(
                '$api/find_accredited_institutions',
                timeout: const Duration(seconds: 20),
              ))
              as List<dynamic>;
      final demoInstitutions = institutions
          .where(
            (item) => (item['accreditedNumber'] as String).startsWith('DEMO-'),
          )
          .toList();
      expect(demoInstitutions, hasLength(90));
      final demoApply = demoInstitutions.singleWhere(
        (item) => item['accreditedNumber'] == 'DEMO-GP-01',
      );
      expect(demoApply['prioritize'], isTrue);
      expect(demoApply['applyLink'], '$base/demo-apply');
      final demoPage = await http
          .get(Uri.parse('$base/demo-apply'))
          .timeout(const Duration(seconds: 10));
      expect(demoPage.statusCode, 200);
      expect(demoPage.body, contains('Demo application portal'));
      expect(demoPage.body, contains('No actual applications'));
      final codes = demoInstitutions
          .map((item) => item['accreditedNumber'] as String)
          .toSet();
      expect(codes, hasLength(90));
      for (final region in [
        'GP',
        'WC',
        'KZN',
        'EC',
        'FS',
        'MP',
        'LP',
        'NW',
        'NC',
      ]) {
        expect(
          codes.where((code) => code.startsWith('DEMO-$region-')),
          hasLength(10),
        );
        expect(codes, isNot(contains('DEMO-$region-11')));
        expect(codes, isNot(contains('DEMO-$region-12')));
      }
      expect(
        demoInstitutions.where((item) => item['status'] == 'PROV-APPROVED'),
        hasLength(9),
      );
      expect(
        demoInstitutions.where((item) => item['status'] == 'APPROVED'),
        hasLength(81),
      );

      final courses =
          (await getJson(
                '$api/find_accredited_courses',
                timeout: const Duration(seconds: 20),
              ))
              as List<dynamic>;
      final demoCourses = courses
          .where(
            (course) => (course['institutionList'] as List<dynamic>).any(
              (item) =>
                  (item['accreditedNumber'] as String).startsWith('DEMO-'),
            ),
          )
          .toList();
      expect(demoCourses, hasLength(73));
      final links = <String>{};
      for (final course in demoCourses) {
        for (final inst in course['institutionList'] as List<dynamic>) {
          final code = inst['accreditedNumber'] as String;
          if (!code.startsWith('DEMO-')) continue;
          expect(codes, contains(code)); // no pending/expired institution leaks
          expect(links.add('${course['id']}:$code'), isTrue);
        }
      }
      expect(links, hasLength(590));

      final screen = ui(tester);
      await screen.openHome();
      await screen.go('Search Institution');
      await screen.wait(screen.field('Enter keyword...'));
      await screen.enter('Enter keyword...', 'Demo');
      await screen.wait(
        screen.text('Asterbridge Business College - Bloemfontein (Demo)'),
      );
      await screen.shot('33-populated-institution-directory');

      await screen.enter('Enter keyword...', 'Mpumalanga');
      await screen.wait(
        screen.text('Asterbridge Business College - Mbombela (Demo)'),
      );
      expect(
        screen.text('Asterbridge Business College - Johannesburg (Demo)'),
        findsNothing,
      );
      await screen.shot('34-institutions-by-province');

      await screen.enter('Enter keyword...', 'DEMO-GP-01');
      await screen.tap(
        find
            .descendant(
              of: find.byType(ExpansionTile),
              matching: screen.text(
                'Asterbridge Business College - Johannesburg (Demo)',
              ),
            )
            .first,
      );
      await screen.wait(screen.text('MORE INFO'));
      await screen.wait(screen.text('APPLY HERE'));
      await screen.shot('35-institution-multiple-campuses');
      await screen.tap(screen.text('MORE INFO'));
      await screen.wait(screen.text('Institution Details'));
      await screen.wait(screen.text('Apply Now'));
      await screen.shot('44-institution-application-link');
      await screen.wait(screen.field('Enter course name...'));
      await screen.enter('Enter course name...', 'Accounting');
      await screen.wait(screen.text('Advanced Diploma in Accounting'));
      await screen.shot('36-institution-populated-courses');
    },
  );

  testWidgets('populated course catalogue and multiple provider choices', (
    tester,
  ) async {
    final screen = ui(tester);
    await screen.openHome();
    await screen.go('Search Course');
    await screen.wait(screen.field('Enter course name...'));
    await screen.enter('Enter course name...', 'Diploma');
    await screen.wait(screen.text('Advanced Diploma in Accounting'));
    await screen.shot('37-populated-course-directory');
    await screen.enter(
      'Enter course name...',
      'Higher Certificate in Accounting',
    );
    await screen.tap(
      find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: screen.text('Higher Certificate in Accounting'),
          )
          .first,
    );
    final directory =
        (await getJson('$base/api/tertiary_verify/find_accredited_courses'))
            as List<dynamic>;
    final qualification = directory.singleWhere(
      (item) => item['name'] == 'Higher Certificate in Accounting',
    );
    final institutions = qualification['institutionList'] as List<dynamic>;
    expect(institutions.length, greaterThan(3));
    final last = institutions.last;
    final lastName = last['name'] as String;
    final lastCode = last['accreditedNumber'] as String;
    final viewAll = 'View all ${institutions.length} institutions';
    await screen.wait(screen.text(viewAll));
    expect(screen.text(lastName), findsNothing);
    await screen.shot('38-course-multiple-institutions');
    await screen.tap(screen.text(viewAll));
    await screen.wait(screen.field('Search institutions...'));
    await screen.shot('42-all-course-institutions');
    await screen.enter('Search institutions...', lastCode);
    await screen.wait(screen.text(lastName));
    await screen.shot('43-filtered-course-institutions');
    await screen.tap(screen.text(lastName));
    await screen.wait(screen.text('Institution Details'));
    await screen.settle();
    expect(
      find.byKey(const ValueKey('course-institutions-sheet')),
      findsNothing,
    );
    await screen.wait(screen.field('Enter course name...'));
    await screen.shot('39-course-provider-details');
  });

  testWidgets(
    'popular course with fifty providers supports scrolling and search',
    (tester) async {
      const title = 'Diploma in Business Administration (Demo)';
      final directory =
          (await getJson(
                '$base/api/tertiary_verify/find_accredited_courses',
                timeout: const Duration(seconds: 20),
              ))
              as List<dynamic>;
      final qualification = directory.singleWhere(
        (row) => row['name'] == title,
      );
      final providers = qualification['institutionList'] as List<dynamic>;
      expect(providers, hasLength(50));
      final codes = providers
          .map((row) => row['accreditedNumber'] as String)
          .toSet();
      expect(codes, hasLength(50));
      expect(codes.every((code) => code.startsWith('DEMO-')), isTrue);
      expect(codes.map((code) => code.split('-')[1]).toSet(), hasLength(9));
      expect(
        codes.any((code) => code.endsWith('-11') || code.endsWith('-12')),
        isFalse,
      );
      final last = providers.last;
      final lastName = last['name'] as String;
      final lastCode = last['accreditedNumber'] as String;

      final screen = ui(tester);
      await screen.openHome();
      await screen.go('Search Course');
      await screen.wait(screen.field('Enter course name...'));
      await screen.enter('Enter course name...', title);
      final card = find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: screen.text(title),
          )
          .first;
      await screen.tap(card);
      await screen.wait(screen.text('Showing 3 of 50 institutions'));
      expect(screen.text(providers[3]['name'] as String), findsNothing);
      final viewAll = screen.text('View all 50 institutions');
      await tester.ensureVisible(viewAll);
      await screen.shot('61-fifty-provider-course-preview');

      await screen.tap(viewAll);
      await screen.wait(screen.field('Search institutions...'));
      await screen.wait(screen.text('50 of 50 institutions'));
      final list = find.byKey(const ValueKey('all-course-institutions-list'));
      final lastRow = find.descendant(
        of: list,
        matching: screen.text(lastName),
      );
      expect(
        lastRow,
        findsNothing,
        reason: 'The long list must require scrolling',
      );
      await screen.shot('62-fifty-providers-full-directory');

      await tester.scrollUntilVisible(
        lastRow,
        420,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
        maxScrolls: 60,
      );
      await tester.ensureVisible(lastRow);
      await screen.shot('63-fifty-providers-directory-bottom');

      await screen.enter('Search institutions...', lastCode);
      await screen.wait(screen.text('1 of 50 institutions'));
      await screen.wait(lastRow);
      await screen.shot('64-fifty-providers-filtered');
      await screen.tap(lastRow);
      await screen.wait(screen.text('Institution Details'));
      await screen.settle();
      expect(
        find.byKey(const ValueKey('course-institutions-sheet')),
        findsNothing,
      );
      expect(screen.text(lastName), findsOneWidget);
      await screen.shot('65-fifty-provider-selected-profile');
    },
  );

  testWidgets('large institution and course lookup options on report form', (
    tester,
  ) async {
    final screen = ui(tester);
    await screen.openHome();
    await screen.go('Report Course');
    await screen.fillPerson('mobile-preview@example.invalid');
    await screen.tap(screen.text('NEXT'));
    await screen.wait(screen.text('Course details'));

    await screen.enter('Institution', 'Asterbridge', unfocus: false);
    final institution = find.descendant(
      of: find.byType(ListTile),
      matching: screen.text(
        'Asterbridge Business College - Bloemfontein (Demo)',
      ),
    );
    await screen.wait(institution);
    await screen.assertAutocompleteWidth('Institution');
    expect(tester.takeException(), isNull);
    // Keep the option overlay open during capture.
    await screen.capture('40-populated-institution-picker');
    await screen.tap(institution);
    FocusManager.instance.primaryFocus?.unfocus();

    await screen.enter('Course', 'Accounting', unfocus: false);
    final course = find.descendant(
      of: find.byType(ListTile),
      matching: screen.text('Advanced Diploma in Accounting'),
    );
    await screen.wait(course);
    await screen.assertAutocompleteWidth('Course');
    expect(tester.takeException(), isNull);
    await screen.capture('41-populated-course-picker');
    // A screenshot-only visit must never submit a report or send email.
  });
  testWidgets(
    'capture expanded real-data institution card and profile course',
    (tester) async {
      final screen = ui(tester);
      await screen.openHome();
      await screen.go('Search Institution');
      await screen.wait(screen.field('Enter keyword...'));
      await screen.enter('Enter keyword...', 'DEMO-GP-01');
      final card = find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: screen.text(
              'Asterbridge Business College - Johannesburg (Demo)',
            ),
          )
          .first;
      await screen.tap(card);
      await screen.wait(screen.text('Accreditation number'));
      expect(screen.text('Campus 1'), findsOneWidget);
      expect(screen.text('Campus 2'), findsOneWidget);
      await screen.wait(screen.text('MORE INFO'));
      await screen.shot('45-expanded-institution-quick-details');
      await screen.tap(screen.text('MORE INFO'));
      await screen.wait(screen.text('Institution Details'));
      await screen.wait(screen.field('Enter course name...'));
      await screen.enter(
        'Enter course name...',
        'Higher Certificate in Accounting',
      );
      final course = find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: screen.text('Higher Certificate in Accounting'),
          )
          .first;
      await screen.tap(course);
      await screen.wait(screen.text('Course level'));
      await tester.ensureVisible(screen.text('Course level'));
      await tester.pump(const Duration(milliseconds: 250));
      await screen.shot('46-expanded-institution-course-details');
    },
  );

  testWidgets('track closed report and recover from unreachable status API', (
    tester,
  ) async {
    final screen = ui(tester);
    await screen.openHome();
    await screen.go('Check Status');
    await screen.enter('Reference Number', ' E2E-CLOSED-mobile ');
    final saved = TertiaryVerifyService.hostName;
    TertiaryVerifyService.hostName = 'http://127.0.0.1:1/api/tertiary_verify';
    try {
      await screen.tap(screen.text('CHECK STATUS'));
      await screen.wait(
        screen.text('Service unavailable. Please try again later.'),
      );
      await screen.shot('53-status-network-failure');
    } finally {
      TertiaryVerifyService.hostName = saved;
    }
    await screen.tap(screen.text('CLOSE'));
    await screen.settle();
    await screen.wait(screen.field('Reference Number'));
    await screen.tap(screen.text('CHECK STATUS'));
    await screen.wait(screen.text('Status details'));
    expect(screen.text('E2E Closed Report mobile'), findsOneWidget);
    expect(screen.text('Closed'), findsOneWidget);
    await screen.shot('54-closed-report-status');
    await mailBody(
      'closed-reporter@example.invalid',
      'Status of Reported Institution',
      contains: 'E2E-CLOSED-mobile',
    );
    await screen.tap(screen.text('CLOSE'));
    await screen.wait(screen.text('How can we help?'));
    for (final (suffix, status, screenshot) in [
      ('UNDER', 'Under Investigation', '59-under-investigation-status'),
      ('PENDING', 'Investigation Pending', '60-investigation-pending-status'),
    ]) {
      final ref = 'E2E-$suffix-mobile';
      await screen.checkStatus(
        ref,
        'E2E $suffix Report mobile',
        screenshotName: screenshot,
        expectedReportType: 'Bogus Institute',
        expectedStatus: status,
      );
      await mailBody(
        'mobile-status-${suffix.toLowerCase()}@example.invalid',
        'Status of Reported Institution',
        contains: ref,
      );
    }
  });

  testWidgets('directory and institution help dialogs remain readable', (
    tester,
  ) async {
    final screen = ui(tester);
    await screen.openHome();
    await screen.go('Search Institution');
    await screen.wait(screen.field('Enter keyword...'));
    await screen.tap(find.byTooltip('Search information'));
    await screen.wait(screen.text('Search Information'));
    await screen.shot('55-institution-search-help');
    await screen.tap(screen.text('OK'));
    await screen.enter('Enter keyword...', 'E2E-PUBLIC-0');
    await screen.tap(screen.text('E2E Public Approved'));
    await screen.tap(screen.text('MORE INFO'));
    await screen.settle();
    await screen.wait(screen.text('Institution Details'));
    await screen.tap(find.byTooltip('Status description'));
    await screen.wait(screen.text('Status description'));
    await screen.shot('56-accreditation-status-help');
    await screen.tap(screen.text('OK'));
    await screen.wait(screen.field('Enter course name...'));
    await screen.tap(find.byTooltip('Search information'));
    await screen.wait(screen.text('Search Information'));
    await screen.shot('57-profile-course-search-help');
    await screen.tap(screen.text('OK'));
    await screen.tap(find.byTooltip('Home'));
    await screen.wait(screen.text('How can we help?'));
    await screen.go('Search Course');
    await screen.wait(screen.field('Enter course name...'));
    await screen.tap(find.byTooltip('Search information'));
    await screen.wait(screen.text('Search Information'));
    await screen.shot('58-course-search-help');
    await screen.tap(screen.text('OK'));
  });
  testWidgets(
    'student directory filters, bookmarks, verification card and offline browsing',
    (tester) async {
      final screen = ui(tester);
      await screen.openHome();
      await screen.go('Search Institution');
      await screen.wait(screen.field('Enter keyword...'));
      await screen.enter('Enter keyword...', 'E2E Public Approved');
      await screen.wait(screen.text('E2E Public Approved'));
      await screen.tap(screen.text('Filters'));
      await screen.wait(screen.text('Refine results'));
      await screen.tap(
        find.byKey(const ValueKey('filter-accreditation status')),
      );
      await screen.settle();
      await screen.tap(screen.text('Approved').last);
      await screen.shot('69-institution-filter-sheet');
      await screen.tap(screen.text('Apply filters'));
      expect(screen.text('Filters (1)'), findsOneWidget);
      await screen.tap(
        find.descendant(
          of: find.byType(ExpansionTile),
          matching: screen.text('E2E Public Approved'),
        ),
      );
      await screen.tap(find.byTooltip('Save institution'));
      await screen.settle();
      final saved = SavedItemsStore();
      await saved.load();
      expect(
        saved.items.any(
          (item) =>
              item.kind == 'institution' && item.name == 'E2E Public Approved',
        ),
        isTrue,
      );
      await screen.tap(screen.text('MORE INFO'));
      await screen.wait(screen.text('Institution Details'));
      await screen.tap(
        find.byKey(const ValueKey('share-verification-details')),
      );
      await screen.wait(screen.text('INSTITUTION VERIFICATION SNAPSHOT'));
      await screen.shot('70-verification-card');
      Navigator.of(
        tester.element(screen.text('INSTITUTION VERIFICATION SNAPSHOT')),
      ).pop();
      await screen.settle();
      await screen.tap(find.byTooltip('Home'));
      await screen.go('Search Course');
      await screen.wait(screen.field('Enter course name...'));
      await screen.enter('Enter course name...', 'E2E Public Course');
      await screen.wait(screen.text('E2E Public Course'));
      await screen.tap(screen.text('Filters'));
      final catalogue = await TertiaryVerifyService.loadAccreditedCourses();
      final selectedCourse = catalogue.items.firstWhere(
        (course) => course.name == 'E2E Public Course',
      );
      await screen.tap(find.byKey(const ValueKey('filter-qualification type')));
      await screen.settle();
      await screen.tap(screen.text(selectedCourse.type).last);
      await screen.shot('71-course-filter-sheet');
      await screen.tap(screen.text('Apply filters'));
      expect(screen.text('Filters (1)'), findsOneWidget);
      await screen.tap(
        find.descendant(
          of: find.byType(ExpansionTile),
          matching: screen.text('E2E Public Course'),
        ),
      );
      await screen.tap(find.byTooltip('Save course'));
      await screen.tap(find.byTooltip('Home'));
      await screen.go('Saved items');
      await screen.wait(screen.text('E2E Public Approved'));
      await screen.shot('72-saved-institutions');
      await screen.tap(screen.text('Courses (1)'));
      await screen.wait(screen.text('E2E Public Course'));
      await screen.shot('73-saved-courses');

      // Fail only directory reads from the isolated API while retaining native
      // persistence and the screenshot-service transport.
      final originalGet = TertiaryVerifyService.directoryGet;
      TertiaryVerifyService.directoryGet = (uri) async {
        if (uri.path.endsWith('/find_accredited_institutions')) {
          throw http.ClientException(
            'Simulated directory connection loss',
            uri,
          );
        }
        return originalGet(uri);
      };
      try {
        await screen.openHome();
        await screen.go('Search Institution');
        await screen.wait(find.byKey(const ValueKey('directory-cache-notice')));
        await screen.enter('Enter keyword...', 'E2E Public Approved');
        await screen.wait(screen.text('E2E Public Approved'));
        await screen.shot('74-offline-directory');
      } finally {
        TertiaryVerifyService.directoryGet = originalGet;
      }
    },
  );

  testWidgets(
    'my reports reopen actual report references saved by mobile submissions',
    (tester) async {
      final screen = ui(tester);
      final references = [
        await referenceFor(institutionEmail),
        await referenceFor(linkedEmail),
        await referenceFor(manualEmail),
      ];
      await screen.openHome();
      await screen.go('My reports');
      await screen.wait(screen.text('3 saved reports'));
      await screen.shot('75-my-reports');
      for (final reference in references.reversed) {
        if (screen.text(reference).evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            screen.text(reference),
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        expect(screen.text(reference), findsOneWidget);
      }
      final institutionCard = find
          .ancestor(
            of: screen.text(references.first),
            matching: find.byType(Card),
          )
          .first;
      final track = find.descendant(
        of: institutionCard,
        matching: screen.text('TRACK REPORT'),
      );
      await screen.tap(track);
      await screen.wait(screen.field('Reference Number'));
      expect(
        tester
            .widget<TextField>(screen.field('Reference Number'))
            .controller
            ?.text,
        references.first,
      );
      await screen.shot('76-saved-report-tracking');
    },
  );
}
