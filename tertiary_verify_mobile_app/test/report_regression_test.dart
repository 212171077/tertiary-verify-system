import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

import 'mobile_ui.dart';

const _institutionA = {
  'id': 11,
  'institutionName': 'Regression College A',
  'contactNumber': '0710000011',
  'accreditationNumber': 'REG-11',
  'image': '',
  'status': 'APPROVED',
  'statusDescription': 'Fully accredited',
};
final _institutionB = {
  ..._institutionA,
  'id': 22,
  'institutionName': 'Regression College B',
  'accreditationNumber': 'REG-22',
};
const _courseA = {
  'id': 101,
  'description': 'Regression Course A',
  'courseType': 'Diploma',
  'courseLevel': 'NQF Level 6',
};
final _courseB = {..._courseA, 'id': 202, 'description': 'Regression Course B'};

class _ReportApi {
  final reports = <(String, Map<String, dynamic>)>[];
  String? failLookup;
  http.Response? nextReportResponse;
  Completer<http.Response>? pendingReport;

  http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  http.Client client() => MockClient((request) async {
    expect(request.url.host, 'mobile.test.invalid');
    final endpoint = request.url.pathSegments.last;
    if (request.method == 'POST') {
      if (endpoint == 'save_statistic') {
        return jsonResponse({'success': true});
      }
      if (endpoint == 'report_bogus_course' ||
          endpoint == 'report_bogus_institution') {
        reports.add((
          endpoint,
          jsonDecode(request.body) as Map<String, dynamic>,
        ));
        final pending = pendingReport;
        pendingReport = null;
        if (pending != null) return pending.future;
        final response = nextReportResponse;
        nextReportResponse = null;
        return response ?? jsonResponse({'success': true});
      }
    } else if (request.method == 'GET') {
      if (failLookup == endpoint) {
        failLookup = null;
        return jsonResponse({}, 503);
      }
      switch (endpoint) {
        case 'get_welcome_data':
          return jsonResponse({
            'success': true,
            'dataPrivacyUrl': 'https://example.invalid/privacy',
          });
        case 'find_all_courses':
          return jsonResponse([_courseA, _courseB]);
        case 'find_all_institutions':
          return jsonResponse([_institutionA, _institutionB]);
      }
    }
    throw StateError('Unexpected request ${request.method} ${request.url}');
  });
}

Future<void> _choose(
  MobileUi ui,
  String field,
  String query,
  String name,
) async {
  await ui.enter(field, query, unfocus: false);
  await ui.assertAutocompleteWidth(field);
  await ui.tap(
    find.descendant(of: find.byType(ListTile), matching: ui.text(name)),
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await ui.settle();
}

String? _value(MobileUi ui, String field) =>
    ui.tester.widget<TextField>(ui.field(field)).controller?.text;

Future<void> _startCourse(MobileUi ui) async {
  await ui.openHome();
  await ui.go('Report Course');
  await ui.fillPerson('course-regression@example.invalid');
  await ui.tap(ui.text('NEXT'));
  await ui.wait(ui.text('Course details'));
}

Future<void> _startInstitution(MobileUi ui) async {
  await ui.openHome();
  await ui.go('Report Institution');
  await ui.fillPerson('institution-regression@example.invalid');
  await ui.tap(ui.text('NEXT'));
  await ui.enter('Institution Name', 'Regression Fake College');
  await ui.enter('Known as', 'Regression Alias');
  await ui.enter('Additional Info', 'Evidence from reporter');
  await ui.tap(ui.text('NEXT'));
  await ui.wait(ui.text('Institution address'));
  await ui.enter('Address line 1', '11 Regression Road');
  await ui.enter('Address line 2', 'Test Campus');
  await ui.enter('Suburb/Area', 'Test suburb');
  await ui.enter('Postal code', '0123');
}

Future<void> _closeFailure(MobileUi ui) async {
  await ui.wait(ui.text('Service unavailable'));
  await ui.tap(find.widgetWithText(OutlinedButton, 'CLOSE'));
  await ui.settle();
  expect(ui.text('Service unavailable'), findsNothing);
}

Future<void> _assertHomeAfterSuccess(
  MobileUi ui,
  String title, {
  bool systemBack = false,
}) async {
  await ui.wait(ui.text(title));
  if (systemBack) {
    await ui.tester.binding.handlePopRoute();
  } else {
    await ui.tap(find.byTooltip('Close'));
  }
  await ui.wait(ui.text('How can we help?'));
  await ui.settle();
  // Back must not revisit a form that was already submitted.
  await ui.tester.binding.handlePopRoute();
  await ui.settle();
  expect(ui.text('Course details'), findsNothing);
  expect(ui.text('Institution address'), findsNothing);
  expect(ui.text('SUBMIT'), findsNothing);
}

void main() {
  void scenario(
    String title,
    Future<void> Function(MobileUi, _ReportApi) flow,
  ) {
    testWidgets(title, (tester) async {
      final api = _ReportApi();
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
      await http.runWithClient(
        () => flow(MobileUi(tester, (_) async {}), api),
        api.client,
      );
    });
  }

  scenario(
    'linked course selections survive Previous, failed request and a guarded retry',
    (ui, api) async {
      await _startCourse(ui);
      await _choose(ui, 'Institution', 'REG-11', 'Regression College A');
      await _choose(ui, 'Course', 'Regression Course A', 'Regression Course A');
      await ui.enter('Additional Info', '  Evidence from reporter  ');
      await ui.tap(ui.text('PREVIOUS'));
      await ui.wait(ui.text('Personal details'));
      expect(_value(ui, 'Email address'), 'course-regression@example.invalid');
      await ui.tap(ui.text('NEXT'));
      await ui.wait(ui.text('Course details'));
      expect(_value(ui, 'Institution'), 'Regression College A');
      expect(_value(ui, 'Course'), 'Regression Course A');
      expect(_value(ui, 'Additional Info'), '  Evidence from reporter  ');

      api.nextReportResponse = api.jsonResponse({}, 503);
      await ui.tap(ui.text('SUBMIT'));
      await _closeFailure(ui);
      expect(api.reports, hasLength(1));
      expect(
        api.reports.single.$2,
        containsPair('additionalInfo', 'Evidence from reporter'),
      );
      expect(api.reports.single.$2, containsPair('instId', 11));
      expect(api.reports.single.$2, containsPair('courseId', 101));
      expect(_value(ui, 'Institution'), 'Regression College A');
      expect(_value(ui, 'Course'), 'Regression Course A');
      expect(_value(ui, 'Additional Info'), '  Evidence from reporter  ');

      final response = Completer<http.Response>();
      api.pendingReport = response;
      final submit = find.widgetWithText(ElevatedButton, 'SUBMIT');
      await ui.tester.ensureVisible(submit);
      await ui.tester.pump();
      // Two taps before the rebuilding frame must still send just one retry.
      await ui.tester.tap(submit);
      await ui.tester.tap(submit);
      await ui.tester.pump();
      expect(api.reports, hasLength(2));
      expect(ui.tester.widget<ElevatedButton>(submit).onPressed, isNull);
      expect(
        ui.tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'PREVIOUS'),
            )
            .onPressed,
        isNull,
      );
      expect(api.reports.last.$2, equals(api.reports.first.$2));
      response.complete(api.jsonResponse({'success': true}));
      await _assertHomeAfterSuccess(ui, 'Bogus course reported');
      expect(api.reports, hasLength(2));
    },
  );

  scenario(
    'editing institution and course text requires reselection or a manual course',
    (ui, api) async {
      await _startCourse(ui);
      await _choose(ui, 'Institution', 'REG-11', 'Regression College A');
      await _choose(ui, 'Course', 'Regression Course A', 'Regression Course A');
      // Editing and typing the original label must not silently revive the old ID.
      await ui.enter('Institution', 'not a selection');
      await ui.enter('Institution', 'Regression College A');
      await ui.enter('Course', 'not a selection');
      await ui.enter('Course', 'Regression Course A');
      await ui.enter('Additional Info', '   ');
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Please select an institution'));
      await ui.wait(
        ui.text('Specify course details or select one from the above list'),
      );
      await ui.wait(ui.text('Please enter additional information'));
      expect(api.reports, isEmpty);

      await _choose(ui, 'Institution', 'REG-22', 'Regression College B');
      await ui.enter('Bogus course details', ' Manual replacement ');
      await ui.enter('Additional Info', 'Supporting details');
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Bogus course reported'));
      expect(api.reports, hasLength(1));
      final payload = api.reports.single.$2;
      expect(payload['instId'], 22);
      expect(payload['courseId'], isNull);
      expect(payload['courseDesc'], 'Manual replacement');
      expect(payload['additionalInfo'], 'Supporting details');
      await _assertHomeAfterSuccess(
        ui,
        'Bogus course reported',
        systemBack: true,
      );
      expect(api.reports, hasLength(1));
    },
  );

  scenario(
    'province survives Previous, edited province is rejected and retry preserves the draft',
    (ui, api) async {
      await _startInstitution(ui);
      await _choose(ui, 'Province', 'Gauteng', 'Gauteng');
      await ui.tap(ui.text('PREVIOUS'));
      await ui.wait(ui.text('Institution details'));
      expect(_value(ui, 'Additional Info'), 'Evidence from reporter');
      await ui.tap(ui.text('NEXT'));
      await ui.wait(ui.text('Institution address'));
      expect(_value(ui, 'Province'), 'Gauteng');
      expect(_value(ui, 'Postal code'), '0123');
      await ui.enter('Province', 'unconfirmed');
      await ui.enter('Province', 'Gauteng');
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Please select a province'));
      expect(api.reports, isEmpty);

      await _choose(ui, 'Province', 'Limpopo', 'Limpopo');
      api.nextReportResponse = api.jsonResponse({'success': false});
      await ui.tap(ui.text('SUBMIT'));
      await _closeFailure(ui);
      expect(_value(ui, 'Province'), 'Limpopo');
      expect(_value(ui, 'Address line 1'), '11 Regression Road');
      expect(_value(ui, 'Postal code'), '0123');
      expect(api.reports.single.$2['provinceName'], 'Limpopo');
      expect(api.reports.single.$2['additionalInfo'], 'Evidence from reporter');

      // The same preserved draft can be retried once, with no duplicate request.
      final pending = Completer<http.Response>();
      api.pendingReport = pending;
      final submit = find.widgetWithText(ElevatedButton, 'SUBMIT');
      await ui.tester.ensureVisible(submit);
      await ui.tester.pump();
      await ui.tester.tap(submit);
      await ui.tester.tap(submit);
      await ui.tester.pump();
      expect(api.reports, hasLength(2));
      expect(ui.tester.widget<ElevatedButton>(submit).onPressed, isNull);
      expect(api.reports.last.$2, equals(api.reports.first.$2));
      pending.complete(api.jsonResponse({'success': true}));
      await _assertHomeAfterSuccess(ui, 'Institution reported');
      expect(api.reports, hasLength(2));
    },
  );

  for (final endpoint in ['find_all_courses', 'find_all_institutions']) {
    scenario(
      'report form retries failed $endpoint without losing personal details',
      (ui, api) async {
        api.failLookup = endpoint;
        await _startCourse(ui);
        await ui.wait(ui.text('Unable to load courses or institutions.'));
        await ui.tap(ui.text('RETRY'));
        await ui.settle();
        expect(
          ui.text('Unable to load courses or institutions.'),
          findsNothing,
        );
        await _choose(ui, 'Institution', 'REG-22', 'Regression College B');
        await _choose(
          ui,
          'Course',
          'Regression Course B',
          'Regression Course B',
        );
        await ui.tap(ui.text('PREVIOUS'));
        expect(
          _value(ui, 'Email address'),
          'course-regression@example.invalid',
        );
        await ui.tap(ui.text('NEXT'));
        expect(_value(ui, 'Institution'), 'Regression College B');
        expect(_value(ui, 'Course'), 'Regression Course B');
        expect(api.reports, isEmpty);
      },
    );
  }
}
