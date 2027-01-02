import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'package:tertiary_verify/validator/common_validator.dart';

import 'mobile_ui.dart';

typedef _Reply = FutureOr<http.Response> Function(http.Request);

http.Response _json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _report(String status, String type, String reference) => {
  'success': true,
  'institutionName': 'Synthetic College',
  'reportType': type,
  'reportedDate': '01/01/2027',
  'refNumber': reference,
  'investigatorFeedback': 'Synthetic investigation feedback',
  'status': status,
  'lastUpdatedDate': '02/01/2027',
};

class _Server {
  final contactWrites = <Map<String, dynamic>>[];
  final statusRequests = <Uri>[];
  _Reply contactReply = (_) => _json({'success': true});
  _Reply statusReply = (_) =>
      _json({'success': false, 'errorMessage': 'Invalid reference number'});

  http.Client client() => MockClient((request) async {
    expect(request.url.host, 'mobile-regressions.test.invalid');
    final path = request.url.pathSegments;
    if (path.last == 'get_welcome_data' && request.method == 'GET') {
      return _json({
        'success': true,
        'dataPrivacyUrl': 'https://example.invalid/privacy',
      });
    }
    if (path.last == 'save_statistic' && request.method == 'POST') {
      return _json({'success': true});
    }
    if (path.last == 'contact_us' && request.method == 'POST') {
      contactWrites.add(jsonDecode(request.body) as Map<String, dynamic>);
      return await contactReply(request);
    }
    if (path.contains('find_reported_institution') && request.method == 'GET') {
      statusRequests.add(request.url);
      return await statusReply(request);
    }
    throw StateError('Unexpected request ${request.method} ${request.url}');
  });
}

Future<void> _open(MobileUi ui, String service) async {
  await ui.openHome();
  await ui.go(service);
}

String? _fieldText(MobileUi ui, String label) =>
    ui.tester.widget<TextField>(ui.field(label)).controller?.text;

Future<void> _person(MobileUi ui) async {
  await ui.enter('Full Name', 'Synthetic Contact');
  await ui.enter('Email', 'mobile+contact@example.invalid');
  await ui.enter('Phone Number', '+27710000000');
  await ui.enter('Message', 'Synthetic draft for retry');
}

Finder _button(MobileUi ui, String label) => find
    .ancestor(
      of: ui.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
    )
    .first;

Future<void> _close(MobileUi ui, {bool icon = false}) async {
  await ui.tap(icon ? find.byTooltip('Close') : ui.text('CLOSE'));
  await ui.settle();
}

void main() {
  void scenario(String title, Future<void> Function(MobileUi, _Server) flow) {
    testWidgets(title, (tester) async {
      final server = _Server();
      final originalHost = TertiaryVerifyService.hostName;
      TertiaryVerifyService.hostName =
          'https://mobile-regressions.test.invalid/api/tertiary_verify';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(() {
        TertiaryVerifyService.hostName = originalHost;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await http.runWithClient(
        () => flow(MobileUi(tester, (_) async {}), server),
        server.client,
      );
    });
  }

  test(
    'contact validators reject blank values and enforce backend boundaries',
    () {
      for (final blank in <String?>[null, '', '   ', '\t\n']) {
        expect(CommonValidator.validateFullName(blank), isNotNull);
        expect(CommonValidator.validateEmail(blank), isNotNull);
        expect(CommonValidator.validateCellNumber(blank), isNotNull);
        expect(CommonValidator.validateMessage(blank), isNotNull);
      }
      expect(CommonValidator.validateFullName('A'), isNotNull);
      expect(CommonValidator.validateFullName('A' * 100), isNull);
      expect(CommonValidator.validateFullName('A' * 101), isNotNull);
      expect(CommonValidator.validateFullName('12345'), isNotNull);
      for (final invalid in [
        'missing-at.example',
        'x@',
        '@school.za',
        'two words@school.za',
        ' x@school.za',
        'a..b@school.za',
      ]) {
        expect(
          CommonValidator.validateEmail(invalid),
          isNotNull,
          reason: invalid,
        );
      }
      expect(
        CommonValidator.validateEmail('x+alerts@school.education'),
        isNull,
      );
      expect(CommonValidator.validateEmail('First.Last@school.co.za'), isNull);
      for (final valid in [
        '0610000000',
        '0710000000',
        '0810000000',
        '+27610000000',
        '+27710000000',
        '+27810000000',
        ' 0710000000 ',
      ]) {
        expect(
          CommonValidator.validateCellNumber(valid),
          isNull,
          reason: valid,
        );
      }
      for (final invalid in [
        '0510000000',
        '0910000000',
        '071000000',
        '07100000000',
        '+270710000000',
        '27710000000',
        '07100abc00',
      ]) {
        expect(
          CommonValidator.validateCellNumber(invalid),
          isNotNull,
          reason: invalid,
        );
      }
      expect(CommonValidator.validateMessage('x' * 500), isNull);
      expect(CommonValidator.validateMessage('x' * 501), isNotNull);
    },
  );

  scenario(
    'contact validates every field and accepts a 500-character message',
    (ui, server) async {
      await _open(ui, 'Contact us');
      await ui.enter('Full Name', '1234');
      await ui.enter('Email', 'not-an-email');
      await ui.enter('Phone Number', '0510000000');
      await ui.enter('Message', '   ');
      await ui.tap(ui.text('SUBMIT'));
      expect(ui.text('Please enter a valid full name'), findsOneWidget);
      expect(ui.text('Please enter a valid email address'), findsOneWidget);
      expect(
        ui.text('Please enter a valid South African cell number'),
        findsOneWidget,
      );
      expect(ui.text('Please enter a message'), findsOneWidget);
      expect(server.contactWrites, isEmpty);

      await ui.enter('Full Name', '  Synthetic Contact  ');
      await ui.enter('Email', 'mobile+contact@example.education');
      await ui.enter('Phone Number', ' +27710000000 ');
      await ui.enter('Message', 'a' * 501);
      await ui.tap(ui.text('SUBMIT'));
      expect(
        ui.text('Message should not exceed 500 characters'),
        findsOneWidget,
      );
      expect(server.contactWrites, isEmpty);

      final message = 'a' * 500;
      await ui.enter('Message', message);
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Message sent'));
      expect(server.contactWrites.single, {
        'fullName': 'Synthetic Contact',
        'email': 'mobile+contact@example.education',
        'cellNumber': '0710000000',
        'message': message,
      });
      await _close(ui);
      await ui.wait(ui.text('How can we help?'));
      await ui.go('Contact us');
      await ui.wait(ui.field('Message'));
      await ui.settle();
      expect(_fieldText(ui, 'Message'), '');
      expect(server.contactWrites, hasLength(1));
    },
  );

  scenario(
    'contact protects against rapid duplicate submit and retries retained draft',
    (ui, server) async {
      await _open(ui, 'Contact us');
      await _person(ui);
      final pending = Completer<http.Response>();
      server.contactReply = (_) => pending.future;
      final submit = _button(ui, 'SUBMIT');
      // Invoke the actual button callback twice before the widget can rebuild:
      // merely disabling the next frame does not protect this race.
      await ui.tester.ensureVisible(submit);
      await ui.tester.pump();
      await ui.tester.tap(submit);
      await ui.tester.tap(submit);
      for (var i = 0; i < 20 && server.contactWrites.isEmpty; i++) {
        await ui.tester.pump(const Duration(milliseconds: 100));
      }
      expect(server.contactWrites, hasLength(1));
      await ui.tester.pump(const Duration(milliseconds: 100));
      expect(ui.tester.widget<ElevatedButton>(submit).onPressed, isNull);

      pending.complete(_json({'success': false}, 503));
      await ui.wait(ui.text('Service unavailable'));
      await _close(ui); // Footer close must not navigate away or discard text.
      expect(_fieldText(ui, 'Full Name'), 'Synthetic Contact');
      expect(_fieldText(ui, 'Email'), 'mobile+contact@example.invalid');
      expect(_fieldText(ui, 'Phone Number'), '+27710000000');
      expect(_fieldText(ui, 'Message'), 'Synthetic draft for retry');

      server.contactReply = (_) => _json({'success': false});
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Service unavailable'));
      await _close(ui, icon: true);
      expect(_fieldText(ui, 'Message'), 'Synthetic draft for retry');

      server.contactReply = (_) => http.Response('not json', 200);
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Service unavailable'));
      await _close(ui);
      expect(_fieldText(ui, 'Message'), 'Synthetic draft for retry');

      server.contactReply = (_) => _json({'success': true});
      await ui.tap(ui.text('SUBMIT'));
      await ui.wait(ui.text('Message sent'));
      expect(server.contactWrites, hasLength(4));
      expect(
        server.contactWrites,
        everyElement(equals(server.contactWrites.first)),
      );
      await _close(ui, icon: true);
      await ui.wait(ui.text('How can we help?'));
      // Returning to contact opens a fresh form, not the submitted draft.
      await ui.go('Contact us');
      await ui.wait(ui.field('Message'));
      await ui.settle();
      expect(_fieldText(ui, 'Message'), '');
      expect(server.contactWrites, hasLength(4));
    },
  );

  scenario(
    'tracking rejects blank, unknown and deleted references and encodes URL path',
    (ui, server) async {
      await _open(ui, 'Check Status');
      await ui.enter('Reference Number', '   ');
      await ui.tap(ui.text('CHECK STATUS'));
      expect(ui.text('Please enter your reference number'), findsOneWidget);
      expect(server.statusRequests, isEmpty);

      for (final (input, expected, icon) in [
        (' UNKNOWN-REFERENCE ', 'UNKNOWN-REFERENCE', false),
        ('E2E-DELETED-REFERENCE', 'E2E-DELETED-REFERENCE', true),
        (' REF/part?# value ', 'REF/part?# value', false),
      ]) {
        await ui.enter('Reference Number', input);
        await ui.tap(ui.text('CHECK STATUS'));
        await ui.wait(ui.text('Invalid reference number'));
        final uri = server.statusRequests.last;
        expect(uri.pathSegments, [
          'api',
          'tertiary_verify',
          'find_reported_institution',
          expected,
        ]);
        expect(uri.hasQuery, isFalse);
        expect(uri.hasFragment, isFalse);
        await _close(ui, icon: icon);
        expect(_fieldText(ui, 'Reference Number'), input);
        expect(ui.text('Invalid reference number'), findsNothing);
      }
      expect(server.statusRequests, hasLength(3));
    },
  );

  scenario(
    'tracking renders every investigation status including course reports',
    (ui, server) async {
      await _open(ui, 'Check Status');
      final statuses = [
        'Submitted',
        'Under Investigation',
        'Investigation Pending',
        'Closed',
      ];
      for (var i = 0; i < statuses.length; i++) {
        final status = statuses[i];
        final type = i == 0 ? 'Bogus Institute' : 'Bogus Courses';
        final reference = 'SYNTHETIC-REF-$i';
        server.statusReply = (_) => _json(_report(status, type, reference));
        await ui.enter('Reference Number', reference.toLowerCase());
        await ui.tap(ui.text('CHECK STATUS'));
        await ui.wait(ui.text('Status details'));
        expect(ui.text(status), findsOneWidget);
        expect(ui.text(type), findsOneWidget);
        expect(ui.text('Synthetic College'), findsOneWidget);
        expect(ui.text(reference), findsOneWidget);
        expect(ui.tester.takeException(), isNull);
        // X permits checking the next reference; footer CLOSE goes to Home.
        await _close(ui, icon: i < statuses.length - 1);
      }
      await ui.wait(ui.text('How can we help?'));
      expect(server.statusRequests, hasLength(statuses.length));
    },
  );

  scenario(
    'tracking failure and duplicate lookup guard recover without losing reference',
    (ui, server) async {
      await _open(ui, 'Check Status');
      await ui.enter('Reference Number', '  synthetic-retry  ');
      final pending = Completer<http.Response>();
      server.statusReply = (_) => pending.future;
      final check = _button(ui, 'CHECK STATUS');
      await ui.tester.ensureVisible(check);
      await ui.tester.pump();
      await ui.tester.tap(check);
      await ui.tester.tap(check);
      for (var i = 0; i < 20 && server.statusRequests.isEmpty; i++) {
        await ui.tester.pump(const Duration(milliseconds: 100));
      }
      expect(server.statusRequests, hasLength(1));
      await ui.wait(ui.text('CHECKING...'));
      final loading = _button(ui, 'CHECKING...');
      expect(ui.tester.widget<ElevatedButton>(loading).onPressed, isNull);

      pending.complete(_json({'error': 'unavailable'}, 503));
      await ui.wait(ui.text('Service unavailable. Please try again later.'));
      await _close(ui);
      expect(_fieldText(ui, 'Reference Number'), '  synthetic-retry  ');

      server.statusReply = (_) => http.Response('not json', 200);
      await ui.tap(ui.text('CHECK STATUS'));
      await ui.wait(ui.text('Service unavailable. Please try again later.'));
      await _close(ui, icon: true);
      expect(_fieldText(ui, 'Reference Number'), '  synthetic-retry  ');

      server.statusReply = (_) =>
          _json(_report('Closed', 'Bogus Courses', 'SYNTHETIC-RETRY'));
      await ui.tap(ui.text('CHECK STATUS'));
      await ui.wait(ui.text('Status details'));
      expect(ui.text('Closed'), findsOneWidget);
      expect(ui.text('Bogus Courses'), findsOneWidget);
      expect(ui.text('SYNTHETIC-RETRY'), findsOneWidget);
      expect(server.statusRequests, hasLength(3));
      expect(
        server.statusRequests.map((u) => u.pathSegments.last),
        everyElement('synthetic-retry'),
      );
      await _close(ui);
      await ui.wait(ui.text('How can we help?'));
    },
  );
}
