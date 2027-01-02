import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/pages/my_reports_page.dart';
import 'package:tertiary_verify/service/report_history.dart';
import 'package:tertiary_verify/service/report_submission_service.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

import 'mobile_ui.dart';

const _institutionRef = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAA0001';
const _linkedRef = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBB0002';
const _manualRef = 'CCCCCCCCCCCCCCCCCCCCCCCCCCCC0003';

class _SecureStorage {
  String? value;
  bool failWrite = false;
  int writes = 0;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ReportHistory.channel, (call) async {
          switch (call.method) {
            case 'read':
              return value;
            case 'write':
              if (failWrite) {
                throw PlatformException(code: 'storage_unavailable');
              }
              writes++;
              value = call.arguments as String;
              return null;
            case 'clear':
              value = null;
              return null;
            default:
              throw MissingPluginException();
          }
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ReportHistory.channel, null);
    });
  }
}

http.Response _json(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json'},
);

class _Api {
  final submissions = <String>[];
  final statusRequests = <String>[];
  bool failSubmission = false;
  bool legacyResponse = false;

  http.Client client() => MockClient((request) async {
    expect(request.url.host, 'mobile.test.invalid');
    final endpoint = request.url.pathSegments.last;
    if (request.method == 'POST') {
      if (endpoint == 'save_statistic') return _json({'success': true});
      if (endpoint == 'report_bogus_course' ||
          endpoint == 'report_bogus_institution') {
        submissions.add(endpoint);
        if (failSubmission) return _json({'success': false}, 400);
        if (legacyResponse) return _json({'success': true});
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final reference = endpoint == 'report_bogus_institution'
            ? _institutionRef
            : payload['courseId'] == null
            ? _manualRef
            : _linkedRef;
        return _json({'success': true, 'data': reference});
      }
    }
    if (request.method == 'GET') {
      if (endpoint == 'get_welcome_data') {
        return _json({
          'success': true,
          'dataPrivacyUrl': 'https://example.invalid/privacy',
        });
      }
      if (endpoint == 'find_all_institutions') {
        return _json([
          {
            'id': 1,
            'institutionName': 'E2E Public Approved',
            'contactNumber': '0710000011',
            'accreditationNumber': 'E2E-001',
            'image': '',
            'status': 'APPROVED',
            'statusDescription': 'Fully accredited',
          },
        ]);
      }
      if (endpoint == 'find_all_courses') {
        return _json([
          {
            'id': 2,
            'description': 'E2E Public Course',
            'courseType': 'Diploma',
            'courseLevel': 'NQF Level 6',
          },
        ]);
      }
      if (request.url.pathSegments.contains('find_reported_institution')) {
        statusRequests.add(endpoint);
        return _json({
          'success': true,
          'institutionName': 'E2E Public Approved',
          'reportType': 'Bogus Courses',
          'reportedDate': '1 Jan 2027',
          'refNumber': endpoint,
          'investigatorFeedback': '',
          'status': 'Under Investigation',
          'lastUpdatedDate': '2 Jan 2027',
        });
      }
    }
    throw StateError('Unexpected request');
  });
}

void _configure(WidgetTester tester) {
  final previous = TertiaryVerifyService.hostName;
  TertiaryVerifyService.hostName =
      'https://mobile.test.invalid/api/tertiary_verify';
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 915);
  addTearDown(() {
    TertiaryVerifyService.hostName = previous;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _openHistory(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => SessionProvider(),
      child: MaterialApp(theme: Common.theme, home: const MyReportsPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only accepted nonempty reference data is retained', () async {
    final storage = _SecureStorage()..install();
    final rejected = ReportSubmissionResult.fromResponse({
      'success': false,
      'data': _institutionRef,
    });
    expect(await rejected.remember(ReportKind.institution), isFalse);
    final legacy = ReportSubmissionResult.fromResponse({'success': true});
    expect(legacy.success, isTrue);
    expect(await legacy.remember(ReportKind.course), isFalse);
    expect(
      ReportSubmissionResult.fromResponse({
        'success': true,
        'data': {'unexpected': _manualRef},
      }).reference,
      isNull,
    );
    final accepted = ReportSubmissionResult.fromResponse({
      'success': true,
      'data': _institutionRef,
    });
    expect(await accepted.remember(ReportKind.institution), isTrue);
    expect(storage.writes, 1);
    final persisted = jsonDecode(storage.value!)['reports'] as List;
    expect(
      (persisted.single as Map).keys,
      unorderedEquals(['reference', 'kind', 'submittedAt']),
    );
    expect(persisted.single['reference'], _institutionRef);
  });

  test(
    'history serializes, de-duplicates, sorts and removes without discarding other entries',
    () async {
      final storage = _SecureStorage()..install();
      await Future.wait([
        ReportHistory.save(
          _institutionRef,
          ReportKind.institution,
          submittedAt: DateTime.utc(2026, 12, 30),
        ),
        ReportHistory.save(
          _linkedRef,
          ReportKind.course,
          submittedAt: DateTime.utc(2027, 1, 1),
        ),
        ReportHistory.save(
          _institutionRef.toLowerCase(),
          ReportKind.institution,
          submittedAt: DateTime.utc(2027, 1, 2),
        ),
      ]);
      final loaded = await ReportHistory.load();
      expect(loaded.map((r) => r.reference), [_linkedRef, _institutionRef]);
      expect(loaded.last.kind, ReportKind.institution);
      await ReportHistory.remove(_linkedRef);
      expect((await ReportHistory.load()).single.reference, _institutionRef);
      await ReportHistory.clear();
      expect(storage.value, isNull);
      expect(await ReportHistory.load(), isEmpty);
    },
  );

  test(
    'storage failures do not invalidate successful submission or block future writes',
    () async {
      final storage = _SecureStorage()
        ..install()
        ..failWrite = true;
      final accepted = ReportSubmissionResult.fromResponse({
        'success': true,
        'data': _institutionRef,
      });
      expect(await accepted.remember(ReportKind.institution), isFalse);
      expect(accepted.success, isTrue);
      expect(
        accepted.confirmation(remembered: false),
        contains(_institutionRef),
      );
      storage.failWrite = false;
      expect(await accepted.remember(ReportKind.institution), isTrue);
      expect((await ReportHistory.load()).single.reference, _institutionRef);
    },
  );

  testWidgets(
    'empty history and corrupt storage can be recovered without a server request',
    (tester) async {
      final storage = _SecureStorage()..install();
      _configure(tester);
      await _openHistory(tester);
      expect(find.text('No saved reports yet'), findsOneWidget);
      storage.value = '{"version":1,"reports":[{"invalid":true}]}';
      await _openHistory(tester);
      expect(find.text('Saved reports unavailable'), findsOneWidget);
      final clear = find.text('CLEAR SAVED REFERENCES');
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.text('CLEAR'));
      await tester.pumpAndSettle();
      expect(storage.value, isNull);
      expect(find.text('No saved reports yet'), findsOneWidget);
    },
  );

  testWidgets(
    'restart loads saved references, tracks exact live status, removes and clears only after confirmation',
    (tester) async {
      final storage = _SecureStorage()..install();
      final api = _Api();
      _configure(tester);
      await http.runWithClient(() async {
        await ReportHistory.save(
          _institutionRef,
          ReportKind.institution,
          submittedAt: DateTime.utc(2026, 12, 30),
        );
        await ReportHistory.save(
          _linkedRef,
          ReportKind.course,
          submittedAt: DateTime.utc(2027, 1, 1),
        );
        await _openHistory(tester);
        final ui = MobileUi(tester, (_) async {});
        expect(find.text('2 saved reports'), findsOneWidget);
        expect(find.text(_linkedRef), findsOneWidget);
        expect(find.text(_institutionRef), findsOneWidget);
        expect(api.statusRequests, isEmpty);
        await ui.tap(find.text('TRACK REPORT').first);
        await ui.wait(ui.field('Reference Number'));
        expect(
          tester
              .widget<TextField>(ui.field('Reference Number'))
              .controller!
              .text,
          _linkedRef,
        );
        await ui.settle();
        await ui.tap(find.widgetWithText(ElevatedButton, 'CHECK STATUS'));
        await ui.wait(find.text('Status details'));
        expect(find.text('Under Investigation'), findsOneWidget);
        expect(api.statusRequests, [_linkedRef]);
        await ui.tap(find.byIcon(Icons.close));
        await ui.settle();
        await ui.tap(find.byTooltip('Back'));
        await ui.wait(find.text('2 saved reports'));
        await ui.tap(find.byTooltip('Remove saved report').first);
        await ui.tap(find.text('CANCEL'));
        expect(find.text('2 saved reports'), findsOneWidget);
        await ui.tap(find.byTooltip('Remove saved report').first);
        await ui.tap(find.text('REMOVE'));
        await ui.wait(find.text('1 saved report'));
        expect((await ReportHistory.load()).single.reference, _institutionRef);
        await ui.tap(find.text('CLEAR ALL'));
        await ui.tap(find.text('CLEAR'));
        await ui.wait(find.text('No saved reports yet'));
        expect(await ReportHistory.load(), isEmpty);
        expect(api.statusRequests, [_linkedRef]);
        expect(api.submissions, isEmpty);
        expect(storage.value, isNull);
      }, api.client);
    },
  );

  for (final type in ['institution', 'linked course', 'manual course']) {
    testWidgets('successful $type wizard saves the server-issued reference', (
      tester,
    ) async {
      final storage = _SecureStorage()..install();
      final api = _Api();
      _configure(tester);
      await http.runWithClient(() async {
        final ui = MobileUi(tester, (_) async {});
        if (type == 'institution') {
          await ui.reportInstitution('history@example.invalid');
        } else {
          await ui.reportCourse(
            'history@example.invalid',
            manual: type == 'manual course',
          );
        }
        final expectedRef = type == 'institution'
            ? _institutionRef
            : type == 'linked course'
            ? _linkedRef
            : _manualRef;
        expect(find.textContaining(expectedRef), findsOneWidget);
        final saved = (await ReportHistory.load()).single;
        expect(saved.reference, expectedRef);
        expect(
          saved.kind,
          type == 'institution' ? ReportKind.institution : ReportKind.course,
        );
        expect(storage.value, isNot(contains('history@example.invalid')));
        expect(api.submissions, hasLength(1));
        await ui.tap(find.byTooltip('Close'));
        await ui.wait(find.text('How can we help?'));
        await _openHistory(tester);
        expect(find.text(expectedRef), findsOneWidget);
        expect(api.submissions, hasLength(1));
      }, api.client);
    });
  }
}
