import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/main.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

import 'mobile_ui.dart';

const _alpha = {
  'id': 1,
  'name': 'Alpha Academy',
  'knownAs': 'Moonstone',
  'cellNumber': '0710000000 / 0710000000',
  'email': 'alpha@example.invalid',
  'accreditedNumber': 'REF-ALPHA-47',
  'addressList': ['23 Cedar Avenue, Limpopo'],
  'image': '/assets/images/profile.png',
  'accreditedStartDate': '01/01/2026',
  'accreditedEndDate': '01/01/2030',
  'applyLink': '',
  'prioritize': false,
  'status': 'APPROVED',
  'statusDescription': 'Current accreditation',
};
final _beta = {
  ..._alpha,
  'id': 2,
  'name': 'Beta College',
  'knownAs': 'Sapphire',
  'accreditedNumber': 'REF-BETA-48',
  'addressList': ['5 Oak Road, Gauteng'],
  'status': 'PROV-APPROVED',
};
const _course = {
  'id': 1,
  'name': 'Engineering',
  'type': 'National Certificate',
  'level': 'NQF 4',
  'institutionList': [_alpha],
};
final _otherCourse = {
  'id': 2,
  'name': 'Accounting',
  'type': 'Advanced Diploma',
  'level': 'NQF 7',
  'institutionList': [_beta],
};

class _DirectoryApi {
  String privacyUrl = 'https://example.invalid/privacy';
  List<Map<String, dynamic>> institutions = [_alpha, _beta];
  List<Map<String, dynamic>> courses = [_course, _otherCourse];
  List<Map<String, dynamic>> institutionCourses = [
    {
      'id': 1,
      'description': 'Engineering',
      'courseType': 'National Certificate',
      'courseLevel': 'NQF 4',
    },
    {
      'id': 2,
      'description': 'Accounting',
      'courseType': 'Advanced Diploma',
      'courseLevel': 'NQF 7',
    },
  ];
  final failNext = <String>{};
  final malformedNext = <String>{};
  final requests = <String>[];

  http.Client client() => MockClient((request) async {
    expect(request.url.host, 'directory.test.invalid');
    final segments = request.url.pathSegments;
    final endpoint = segments.contains('find_institution_course')
        ? 'find_institution_course'
        : segments.last;
    requests.add(endpoint);
    if (failNext.remove(endpoint)) return http.Response('{}', 503);
    if (malformedNext.remove(endpoint)) return http.Response('not json', 200);
    Object body;
    switch (endpoint) {
      case 'get_welcome_data':
        body = {'success': true, 'dataPrivacyUrl': privacyUrl};
        break;
      case 'find_accredited_institutions':
        body = institutions;
        break;
      case 'find_accredited_courses':
        body = courses;
        break;
      case 'find_institution_course':
        body = institutionCourses;
        break;
      case 'save_statistic':
        expect(request.method, 'POST');
        body = {'success': true};
        break;
      default:
        throw StateError('Unexpected request ${request.url}');
    }
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
}

void _scenario(
  String name,
  Future<void> Function(MobileUi, _DirectoryApi) body, {
  Size size = const Size(412, 915),
  double scale = 1,
}) {
  testWidgets(name, (tester) async {
    final api = _DirectoryApi();
    final original = TertiaryVerifyService.hostName;
    TertiaryVerifyService.hostName = 'https://directory.test.invalid/api';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      TertiaryVerifyService.hostName = original;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await http.runWithClient(
      () => body(MobileUi(tester, (_) async {}), api),
      api.client,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openInstitution(MobileUi ui, {bool details = false}) async {
  await ui.openHome();
  await ui.go('Search Institution');
  await ui.wait(ui.field('Enter keyword...'));
  await ui.enter('Enter keyword...', 'Alpha');
  await ui.tap(ui.text('Alpha Academy'));
  await ui.wait(ui.text('MORE INFO'));
  if (details) {
    await ui.tap(ui.text('MORE INFO'));
    await ui.wait(ui.text('Institution Details'));
  }
}

Future<void> _dialog(MobileUi ui, String tooltip, String title) async {
  await ui.tap(find.byTooltip(tooltip));
  await ui.wait(ui.text(title));
  expect(find.byType(AlertDialog), findsOneWidget);
  await ui.tap(ui.text('OK'));
  await ui.settle();
  expect(find.byType(AlertDialog), findsNothing);
}

Future<void> _welcome(MobileUi ui) async {
  await ui.tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => SessionProvider(),
      child: const MyApp(),
    ),
  );
  await ui.wait(ui.text('DATA PRIVACY'));
}

void main() {
  _scenario('institution filters independently match every supported field', (
    ui,
    api,
  ) async {
    await ui.openHome();
    await ui.go('Search Institution');
    await ui.wait(ui.field('Enter keyword...'));
    expect(ui.text('2 institutions found'), findsOneWidget);
    for (final query in [
      '  ALPHA  ',
      'MOONSTONE',
      'REF-ALPHA-47',
      'Limpopo',
      '23 Cedar Avenue',
    ]) {
      await ui.enter('Enter keyword...', query);
      expect(ui.text('Alpha Academy'), findsOneWidget);
      expect(ui.text('Beta College'), findsNothing);
      expect(ui.text('1 institution found'), findsOneWidget);
    }
    await ui.enter('Enter keyword...', '');
    expect(ui.text('2 institutions found'), findsOneWidget);
    await _dialog(ui, 'Search information', 'Search Information');
  });

  _scenario('course filters independently match name, type and level', (
    ui,
    api,
  ) async {
    await ui.openHome();
    await ui.go('Search Course');
    await ui.wait(ui.field('Enter course name...'));
    for (final query in ['  ENGINEERING  ', 'National Certificate', 'NQF 4']) {
      await ui.enter('Enter course name...', query);
      expect(ui.text('Engineering'), findsOneWidget);
      expect(ui.text('Accounting'), findsNothing);
      expect(ui.text('1 course found'), findsOneWidget);
    }
    await ui.enter('Enter course name...', '');
    expect(ui.text('2 courses found'), findsOneWidget);
    await _dialog(ui, 'Search information', 'Search Information');
  });

  _scenario(
    'institution course list retries malformed response and filters every field',
    (ui, api) async {
      api.malformedNext.add('find_institution_course');
      await _openInstitution(ui, details: true);
      await ui.wait(ui.text('RETRY'));
      await ui.tap(ui.text('RETRY'));
      await ui.wait(ui.field('Enter course name...'));
      expect(
        api.requests.where((r) => r == 'find_institution_course'),
        hasLength(2),
      );
      await _dialog(ui, 'Status description', 'Status description');
      for (final query in [
        'Engineering',
        'NATIONAL CERTIFICATE',
        '  NQF 4  ',
      ]) {
        await ui.enter('Enter course name...', query);
        await ui.wait(ui.text('1 course found'));
        await ui.tester.ensureVisible(ui.field('Enter course name...'));
        expect(ui.text('Accounting'), findsNothing);
      }
      await _dialog(ui, 'Search information', 'Search Information');
      await ui.enter('Enter course name...', 'No matching course');
      await ui.wait(ui.text('Course not found'));
      await ui.enter('Enter course name...', '');
      await ui.wait(ui.text('2 courses found'));
    },
  );

  for (final (menu, endpoint, emptyLabel, singular) in [
    (
      'Search Institution',
      'find_accredited_institutions',
      'Institution not found',
      'institutions',
    ),
    ('Search Course', 'find_accredited_courses', 'Course not found', 'courses'),
  ]) {
    _scenario('$menu initial empty dataset and failed load recovery', (
      ui,
      api,
    ) async {
      api.failNext.add(endpoint);
      api.institutions = [];
      api.courses = [];
      await ui.openHome();
      await ui.go(menu);
      await ui.wait(ui.text('RETRY'));
      await ui.tap(ui.text('RETRY'));
      await ui.wait(ui.text(emptyLabel));
      expect(ui.text('0 $singular found'), findsOneWidget);
      expect(api.requests.where((r) => r == endpoint), hasLength(2));
    });
  }

  _scenario(
    'course with no accredited providers is expandable without a dead link',
    (ui, api) async {
      api.courses = [
        {..._course, 'institutionList': []},
      ];
      await ui.openHome();
      await ui.go('Search Course');
      await ui.wait(ui.text('Engineering'));
      await ui.tap(ui.text('Engineering'));
      await ui.wait(ui.text('No accredited institutions found.'));
      expect(find.byKey(const ValueKey('view-all-institutions')), findsNothing);
    },
  );

  _scenario(
    'missing contact, accreditation and campus data do not break directory',
    (ui, api) async {
      api.institutions = [
        {
          ..._alpha,
          'knownAs': null,
          'cellNumber': null,
          'email': null,
          'addressList': [null, '  '],
          'accreditedNumber': null,
          'accreditedStartDate': null,
          'accreditedEndDate': null,
          'statusDescription': null,
        },
      ];
      api.institutionCourses = [];
      await _openInstitution(ui);
      expect(ui.text('Accreditation dates unavailable'), findsOneWidget);
      expect(ui.text('Not available'), findsNWidgets(2));
      expect(ui.text('No address available'), findsOneWidget);
      await ui.tap(ui.text('MORE INFO'));
      await ui.settle();
      await ui.wait(ui.text('Institution Details'));
      await ui.wait(ui.field('Enter course name...'));
      expect(ui.text('No address available'), findsOneWidget);
      expect(ui.text('Not available'), findsWidgets);
      await ui.tap(find.byTooltip('Status description'));
      expect(ui.text('No status description available.'), findsOneWidget);
      await ui.tap(ui.text('OK'));
      await ui.settle();
      await ui.tester.ensureVisible(ui.field('Enter course name...'));
      await ui.wait(ui.text('Course not found'));
    },
  );

  _scenario(
    'multiple-provider sheet searches alias, code and address; clears and closes',
    (ui, api) async {
      final providers = List.generate(
        6,
        (i) => {
          ..._alpha,
          'id': i + 1,
          'name': 'Provider ${i + 1}',
          'knownAs': 'Alias-${i + 1}',
          'accreditedNumber': 'NUM-${i + 1}',
          'addressList': ['Road-${i + 1}'],
        },
      );
      api.courses = [
        {..._course, 'institutionList': providers},
      ];
      await ui.openHome();
      await ui.go('Search Course');
      await ui.wait(ui.text('Engineering'));
      await ui.tap(ui.text('Engineering'));
      await ui.tap(ui.text('View all 6 institutions'));
      await ui.wait(ui.field('Search institutions...'));
      for (final query in ['Alias-6', 'NUM-6', 'Road-6', 'provider 6']) {
        await ui.enter('Search institutions...', query);
        expect(ui.text('Provider 6'), findsOneWidget);
        expect(ui.text('1 of 6 institutions'), findsOneWidget);
      }
      await ui.tap(find.byTooltip('Clear institution search'));
      expect(ui.text('6 of 6 institutions'), findsOneWidget);
      await ui.tap(find.byTooltip('Close institutions'));
      await ui.settle();
      expect(
        find.byKey(const ValueKey('course-institutions-sheet')),
        findsNothing,
      );
      expect(ui.text('View all 6 institutions'), findsOneWidget);
    },
  );

  _scenario(
    'narrow large-text institution actions and tablet course filters fit',
    (ui, api) async {
      api.institutions = [
        {
          ..._alpha,
          'prioritize': true,
          'applyLink': 'https://example.invalid/apply',
        },
      ];
      await _openInstitution(ui);
      final info = ui.text('MORE INFO');
      final apply = ui.text('APPLY HERE');
      expect(apply, findsOneWidget);
      expect(
        ui.tester.getCenter(apply).dy,
        greaterThan(ui.tester.getCenter(info).dy),
      );
      expect(ui.tester.takeException(), isNull);
      await ui.tap(info);
      await ui.wait(ui.text('Institution Details'));
      await ui.wait(ui.field('Enter course name...'));
      await ui.tester.ensureVisible(ui.field('Enter course name...'));
      await ui.settle();
      expect(ui.tester.takeException(), isNull);
      ui.tester.view.physicalSize = const Size(800, 1000);
      await ui.tester.pumpAndSettle();
      await ui.enter('Enter course name...', 'NQF 7');
      expect(ui.text('1 course found'), findsOneWidget);
    },
    size: const Size(360, 760),
    scale: 1.3,
  );

  // External launches are intercepted at the plugin boundary. None of these
  // tests actually opens a browser or sends anything to the Internet.
  for (final target in ['privacy', 'search', 'details']) {
    for (final behavior in ['success', 'false', 'throw', 'unsafe']) {
      _scenario('$target link: $behavior', (ui, api) async {
        final url = behavior == 'unsafe'
            ? 'javascript:alert(1)'
            : 'https://example.invalid/safe';
        api.privacyUrl = url;
        api.institutions = [
          {..._alpha, 'prioritize': true, 'applyLink': url},
        ];
        final launches = <MethodCall>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const channel = MethodChannel('plugins.flutter.io/url_launcher');
        messenger.setMockMethodCallHandler(channel, (call) async {
          launches.add(call);
          if (behavior == 'throw') {
            throw PlatformException(code: 'NO_BROWSER');
          }
          return behavior != 'false';
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        if (target == 'privacy') {
          await _welcome(ui);
          await ui.tap(ui.text('DATA PRIVACY'));
        } else {
          await _openInstitution(ui, details: target == 'details');
          await ui.tap(
            ui.text(target == 'search' ? 'APPLY HERE' : 'Apply Now'),
          );
        }

        if (behavior == 'unsafe') {
          expect(launches, isEmpty);
        } else {
          final launch = launches.singleWhere(
            (call) => call.method == 'launch',
          );
          expect(launch.arguments['url'], url);
          expect(launch.arguments['useWebView'], isFalse);
        }
        final error = target == 'privacy'
            ? 'Unable to open privacy information.'
            : target == 'search'
            ? 'Unable to open link'
            : 'Unable to open application link';
        if (behavior == 'success') {
          expect(ui.text(error), findsNothing);
        } else {
          await ui.wait(ui.text(error));
          if (target != 'privacy') {
            await ui.tap(ui.text('OK'));
            await ui.settle();
            expect(find.byType(AlertDialog), findsNothing);
          }
        }
      });
    }
  }
}
