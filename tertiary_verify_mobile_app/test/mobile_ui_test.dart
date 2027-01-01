import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/main.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'mobile_ui.dart';

const approved = {
  'id': 1,
  'name': 'E2E Public Approved',
  'knownAs': 'Approved alias',
  'cellNumber': '0710000000',
  'email': 'seed@example.invalid',
  'accreditedNumber': 'E2E-PUBLIC-0',
  'addressList': ['21 Public Test Road'],
  'image': '/assets/images/profile.png',
  'accreditedStartDate': '01/01/2026',
  'accreditedEndDate': '01/01/2030',
  'applyLink': '',
  'prioritize': false,
  'status': 'Approved',
  'statusDescription': 'Fully accredited',
};
final provisional = {
  ...approved,
  'id': 2,
  'name': 'E2E Public Provisional',
  'accreditedNumber': 'E2E-PUBLIC-1',
  'status': 'Provisionally Approved',
};
const course = {
  'id': 1,
  'description': 'E2E Public Course',
  'courseType': 'Test Course Type',
  'courseLevel': 'Test Level',
};

class MockServer {
  final writes = <(String, Map<String, dynamic>)>[];
  bool failContact = false;
  List<Map<String, dynamic>> courseInstitutions = [approved, provisional];
  final failNextGet = <String>{};

  http.Client client() => MockClient((r) async {
    expect(r.url.host, 'mobile.test.invalid');
    final path = r.url.path.split('/').last;
    Object data = {'success': true};
    var status = 200;
    if (r.method == 'POST') {
      final value = jsonDecode(r.body) as Map<String, dynamic>;
      writes.add((path, value));
      if (path == 'contact_us' && failContact) status = 503;
    } else {
      if (failNextGet.remove(path)) {
        return http.Response('{}', 503);
      }
      switch (path) {
        case 'get_welcome_data':
          data = {
            'success': true,
            'dataPrivacyUrl': 'https://example.invalid/privacy',
          };
          break;
        case 'find_accredited_institutions':
          data = [approved, provisional];
          break;
        case 'find_accredited_courses':
          data = [
            {
              'name': 'E2E Public Course',
              'type': 'Test Course Type',
              'level': 'Test Level',
              'institutionList': courseInstitutions,
            },
          ];
          break;
        case 'find_all_courses':
        case '1':
          data = [course];
          break;
        case 'find_all_institutions':
          data = [
            {
              ...approved,
              'institutionName': approved['name'],
              'contactNumber': approved['cellNumber'],
              'accreditationNumber': approved['accreditedNumber'],
            },
          ];
          break;
        default:
          if (r.url.path.contains('find_reported_institution')) {
            final ref = path.toUpperCase();
            data = ref == 'E2E-MOBILE'
                ? {
                    'success': true,
                    'institutionName': 'E2E Report mobile',
                    'reportType': 'Bogus Institute',
                    'reportedDate': '01/01/2027',
                    'refNumber': 'E2E-mobile',
                    'investigatorFeedback': 'None',
                    'status': 'Submitted',
                    'lastUpdatedDate': 'N/A',
                  }
                : {
                    'success': false,
                    'errorMessage': 'Invalid reference number',
                  };
          } else if (RegExp(r'^[0-9]+$').hasMatch(path)) {
            data = [course];
          } else {
            throw StateError('Unexpected request ${r.url.path}');
          }
      }
    }
    return http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json'},
    );
  });
}

void main() {
  void scenario(
    String title,
    Future<void> Function(MobileUi, MockServer) flow,
  ) {
    testWidgets(title, (tester) async {
      final server = MockServer();
      final original = TertiaryVerifyService.hostName;
      TertiaryVerifyService.hostName =
          'https://mobile.test.invalid/api/tertiary_verify';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(() {
        TertiaryVerifyService.hostName = original;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await http.runWithClient(
        () => flow(MobileUi(tester, (_) async {}), server),
        server.client,
      );
    });
  }

  scenario(
    'minimal welcome shows graduation photo and supports compact phones',
    (ui, server) async {
      ui.tester.view.physicalSize = const Size(360, 640);
      final welcome = MobileUi(ui.tester, (name) async {
        if (name != '01-welcome') return;
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName ==
                    'assets/images/welcome.png',
          ),
          findsOneWidget,
        );
        expect(find.text('Institutions'), findsOneWidget);
        expect(find.text('Courses'), findsOneWidget);
        expect(find.text('Reports'), findsOneWidget);
        await ui.tester.ensureVisible(find.text('DATA PRIVACY'));
        await ui.tester.pumpAndSettle();
        expect(ui.tester.takeException(), isNull);
      });
      await welcome.openHome(screenshots: true);
      expect(ui.text('How can we help?'), findsOneWidget);
    },
  );

  scenario('welcome retries unavailable privacy information', (
    ui,
    server,
  ) async {
    server.failNextGet.add('get_welcome_data');
    await ui.tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SessionProvider(),
        child: const MyApp(),
      ),
    );
    await ui.wait(ui.text('Retry loading privacy information'));
    await ui.tap(ui.text('Retry loading privacy information'));
    await ui.wait(ui.text('DATA PRIVACY'));
    expect(ui.tester.takeException(), isNull);
  });

  scenario('institution search, filters, details and empty results', (
    ui,
    server,
  ) async {
    final withAssertions = MobileUi(ui.tester, (name) async {
      if (name == '04-institution-expanded') {
        expect(ui.text('Accreditation number'), findsOneWidget);
        expect(ui.text('Contact number'), findsOneWidget);
        expect(ui.text('Campus 1'), findsOneWidget);
      }
      if (name == '06-institution-course-expanded') {
        expect(ui.text('Course type'), findsOneWidget);
        expect(ui.text('Course level'), findsOneWidget);
        final title = find.descendant(
          of: find.byType(ExpansionTile),
          matching: ui.text('E2E Public Course'),
        );
        expect(title, findsOneWidget);
      }
    });
    await withAssertions.institutionSearch();
  });
  scenario('course search, institution cards and empty results', (
    ui,
    server,
  ) async {
    await ui.courseSearch();
  });
  scenario(
    'long course provider list stays compact, searchable and selectable',
    (ui, server) async {
      ui.tester.view.physicalSize = const Size(360, 640);
      server.courseInstitutions = List.generate(
        50,
        (i) => {
          ...approved,
          'id': i + 1,
          'name': 'Demo Provider ${i + 1}',
          'knownAs': 'Provider ${i + 1}',
          'accreditedNumber': 'DEMO-${i + 1}',
        },
      );
      await ui.openHome();
      await ui.go('Search Course');
      await ui.wait(ui.field('Enter course name...'));
      await ui.enter('Enter course name...', 'E2E Public Course');
      await ui.tap(
        find
            .descendant(
              of: find.byType(ExpansionTile),
              matching: ui.text('E2E Public Course'),
            )
            .first,
      );
      await ui.wait(ui.text('View all 50 institutions'));
      expect(ui.text('Showing 3 of 50 institutions'), findsOneWidget);
      expect(ui.text('Demo Provider 4'), findsNothing);
      expect(ui.text('Demo Provider 50'), findsNothing);
      await ui.tap(ui.text('View all 50 institutions'));
      await ui.wait(ui.field('Search institutions...'));
      await ui.enter('Search institutions...', 'not-a-provider');
      await ui.wait(ui.text('No matching institutions'));
      await ui.enter('Search institutions...', 'DEMO-50');
      await ui.wait(ui.text('Demo Provider 50'));
      expect(ui.text('1 of 50 institutions'), findsOneWidget);
      await ui.tap(ui.text('Demo Provider 50'));
      await ui.wait(ui.text('Institution Details'));
      await ui.settle();
      expect(
        find.byKey(const ValueKey('course-institutions-sheet')),
        findsNothing,
      );
      expect(ui.text('Demo Provider 50'), findsOneWidget);
      expect(ui.tester.takeException(), isNull);
    },
  );
  scenario('approved institution application links open the external browser', (
    ui,
    server,
  ) async {
    const url = 'https://example.invalid/demo-apply';
    server.courseInstitutions = [
      {...approved, 'prioritize': true, 'applyLink': url},
      provisional,
    ];
    final launches = <MethodCall>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      launches.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await ui.openHome();
    await ui.go('Search Course');
    await ui.wait(ui.field('Enter course name...'));
    await ui.enter('Enter course name...', 'E2E Public Course');
    await ui.tap(
      find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: ui.text('E2E Public Course'),
          )
          .first,
    );
    await ui.tap(ui.text('E2E Public Approved'));
    await ui.wait(ui.text('Institution Details'));
    await ui.tap(ui.text('Apply Now'));
    await ui.settle();
    final launch = launches.singleWhere((call) => call.method == 'launch');
    expect(launch.arguments['url'], url);
    expect(launch.arguments['useWebView'], isFalse);
  });
  scenario('contact form validation and payload', (ui, server) async {
    await ui.contact('mobile-contact@example.invalid');
    final calls = server.writes.where((r) => r.$1 == 'contact_us').toList();
    expect(calls, hasLength(1));
    expect(calls.single.$2, containsPair('cellNumber', '0710000000'));
    expect(
      calls.single.$2,
      containsPair('message', 'Mobile E2E contact message'),
    );
  });
  scenario('contact API failure renders error', (ui, server) async {
    server.failContact = true;
    await ui.contact('mobile-contact@example.invalid', failure: true);
  });
  scenario('institution wizard validates each step and preserves input', (
    ui,
    server,
  ) async {
    await ui.reportInstitution('mobile-institution@example.invalid');
    final calls = server.writes
        .where((r) => r.$1 == 'report_bogus_institution')
        .toList();
    expect(calls, hasLength(1));
    expect(calls.single.$2, containsPair('provinceName', 'Gauteng'));
    expect(calls.single.$2, containsPair('instPostalCode', '1234'));
  });
  for (final manual in [false, true]) {
    scenario('course wizard reports ${manual ? "manual" : "linked"} course', (
      ui,
      server,
    ) async {
      await ui.reportCourse('mobile-course@example.invalid', manual: manual);
      final calls = server.writes
          .where((r) => r.$1 == 'report_bogus_course')
          .toList();
      expect(calls, hasLength(1));
      expect(calls.single.$2['courseId'], manual ? isNull : 1);
      expect(
        calls.single.$2['courseDesc'],
        manual ? 'Mobile manual course' : 'E2E Public Course',
      );
      expect(calls.single.$2['instId'], 1);
    });
  }
  testWidgets('information dialog stays centred and fits compact screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: Common.theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Common.infoDialog(
                context,
                title: 'Reference number',
                message:
                    'Your reference number is in the acknowledgement email. Enter it here to track the progress of your report.',
                onClose: () => closed++,
              ),
              child: const Text('Help'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    final icon = find.byKey(const ValueKey('information-dialog-icon'));
    final dialog = find.byType(AlertDialog);
    final button = find.widgetWithText(OutlinedButton, 'OK');
    expect(tester.getSize(icon), const Size(60, 60));
    expect(tester.getCenter(icon).dx, closeTo(tester.getCenter(dialog).dx, 1));
    expect(
      tester.getCenter(button).dx,
      closeTo(tester.getCenter(dialog).dx, 1),
    );
    expect(tester.getSize(button).width, greaterThan(200));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(closed, 1);
  });

  scenario('reference help, invalid/deleted references and valid status', (
    ui,
    server,
  ) async {
    await ui.checkStatus('E2E-mobile', 'E2E Report mobile', info: true);
  });
  for (final (menu, endpoint, field) in [
    ('Search Institution', 'find_accredited_institutions', 'Enter keyword...'),
    ('Search Course', 'find_accredited_courses', 'Enter course name...'),
  ]) {
    scenario('$menu retries after a server error', (ui, server) async {
      server.failNextGet.add(endpoint);
      await ui.openHome();
      await ui.go(menu);
      await ui.wait(ui.text('Unable to load data. Please try again.'));
      await ui.tap(ui.text('RETRY'));
      await ui.wait(ui.field(field));
      expect(ui.text('Unable to load data. Please try again.'), findsNothing);
    });
  }
  scenario('compact phone can reach the contact form and its validation', (
    ui,
    server,
  ) async {
    ui.tester.view.physicalSize = const Size(360, 800);
    await ui.contact('mobile-contact@example.invalid');
  });
}
