import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'package:tertiary_verify/service/saved_items.dart';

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

Future<void> _pick(MobileUi ui, String label, String value) async {
  final field = find.byKey(ValueKey('filter-$label'));
  await ui.tester.ensureVisible(field);
  await ui.tap(field);
  await ui.tester.pumpAndSettle();
  await ui.tap(ui.text(value).last);
  await ui.tester.pumpAndSettle();
}

Future<void> _openFilters(MobileUi ui) async {
  await ui.tap(find.byKey(const ValueKey('directory-filters')));
  await ui.wait(ui.text('Refine results'));
  await ui.tester.pumpAndSettle();
  _assertActionsInOneRow(ui);
}

void _assertActionsInOneRow(MobileUi ui) {
  final reset = find.ancestor(
    of: ui.text('Reset filters'),
    matching: find.byType(ElevatedButton),
  );
  final apply = find.ancestor(
    of: ui.text('Apply filters'),
    matching: find.byType(ElevatedButton),
  );
  final resetRect = ui.tester.getRect(reset);
  final applyRect = ui.tester.getRect(apply);
  expect(resetRect.top, closeTo(applyRect.top, 1));
  expect(resetRect.bottom, closeTo(applyRect.bottom, 1));
  expect(resetRect.width, closeTo(applyRect.width, 1));
  expect(applyRect.right, lessThan(resetRect.left));
}

Future<void> _apply(MobileUi ui) async {
  final action = ui.text('Apply filters');
  await ui.tester.ensureVisible(action);
  await ui.tap(action);
  await ui.settle();
}

void main() {
  _scenario(
    'province and accreditation intersect, count includes only matches',
    (ui, api) async {
      api.institutions = [
        _alpha,
        _beta,
        {
          ..._alpha,
          'id': 3,
          'name': 'Multi Campus College',
          'addressList': ['Street, Northern Cape', 'Road, GAUTENG'],
        },
        {
          ..._alpha,
          'id': 4,
          'name': 'False positive',
          'addressList': ['Gauteng Road, Mokopane, Limpopo'],
        },
      ];
      await ui.openHome();
      await ui.go('Search Institution');
      await ui.wait(ui.text('4 institutions found'));
      await _openFilters(ui);
      await _pick(ui, 'province', 'Gauteng');
      await _pick(ui, 'accreditation status', 'Approved');
      await _apply(ui);
      expect(ui.text('1 institution found'), findsOneWidget);
      expect(ui.text('Multi Campus College'), findsOneWidget);
      expect(ui.text('Beta College'), findsNothing);
      expect(ui.text('False positive'), findsNothing);
      expect(ui.text('Filters (2)'), findsOneWidget);
      await ui.enter('Enter keyword...', 'missing');
      expect(ui.text('0 institutions found'), findsOneWidget);
      await ui.enter('Enter keyword...', '');
      expect(ui.text('1 institution found'), findsOneWidget);
      await _openFilters(ui);
      await _pick(ui, 'accreditation status', 'Provisionally approved');
      await _apply(ui);
      expect(ui.text('Beta College'), findsOneWidget);
      expect(ui.text('Multi Campus College'), findsNothing);
      await ui.tap(find.byTooltip('Clear filters'));
      expect(ui.text('4 institutions found'), findsOneWidget);
      expect(ui.text('Filters'), findsOneWidget);
    },
  );

  _scenario('qualification and NQF filters combine with text and reset', (
    ui,
    api,
  ) async {
    api.courses = [
      _course,
      _otherCourse,
      {
        ..._otherCourse,
        'name': 'Business',
        'type': 'National Certificate',
        'level': 'NQF 7',
      },
    ];
    await ui.openHome();
    await ui.go('Search Course');
    await ui.wait(ui.text('3 courses found'));
    await _openFilters(ui);
    await _pick(ui, 'qualification type', 'National Certificate');
    await _pick(ui, 'nqf level', 'NQF 7');
    await _apply(ui);
    expect(ui.text('1 course found'), findsOneWidget);
    expect(ui.text('Business'), findsOneWidget);
    expect(ui.text('Engineering'), findsNothing);
    expect(ui.text('Accounting'), findsNothing);
    await ui.enter('Enter course name...', '  BUSINESS ');
    expect(ui.text('1 course found'), findsOneWidget);
    await ui.enter('Enter course name...', 'engineering');
    expect(ui.text('0 courses found'), findsOneWidget);
    await ui.enter('Enter course name...', '');
    await _openFilters(ui);
    final reset = ui.text('Reset filters');
    await ui.tester.ensureVisible(reset);
    await ui.tap(reset);
    await _apply(ui);
    expect(ui.text('3 courses found'), findsOneWidget);
  });

  _scenario('saved course route selects the exact name and qualification', (
    ui,
    api,
  ) async {
    api.courses = [
      _course,
      {..._course, 'type': 'Diploma', 'level': 'NQF 6'},
      {..._course, 'name': 'Engineering Extension'},
    ];
    final saved = SavedItem(
      kind: 'course',
      key: 'synthetic',
      name: 'Engineering',
      type: 'National Certificate',
      level: 'NQF 4',
    );
    await ui.openHome();
    final homeContext = ui.tester.element(ui.text('How can we help?'));
    Navigator.of(homeContext).pushNamed('search_course', arguments: saved);
    await ui.wait(ui.text('1 course found'));
    expect(
      find.descendant(
        of: find.byType(ExpansionTile),
        matching: ui.text('Engineering'),
      ),
      findsOneWidget,
    );
    expect(ui.text('Engineering Extension'), findsNothing);
    expect(ui.text('Diploma · NQF 6'), findsNothing);
    await ui.tap(find.byTooltip('Clear filters'));
    expect(ui.text('3 courses found'), findsOneWidget);
  });

  _scenario(
    'compact phone enlarged text filter sheet does not overflow',
    (ui, api) async {
      await ui.openHome();
      await ui.go('Search Institution');
      await ui.wait(ui.text('2 institutions found'));
      await _openFilters(ui);
      await _pick(ui, 'province', 'Gauteng');
      await _apply(ui);
      expect(ui.text('1 institution found'), findsOneWidget);
      expect(ui.text('Beta College'), findsOneWidget);
    },
    size: const Size(320, 568),
    scale: 1.4,
  );
  _scenario(
    'bookmark glyph aligns with both expanded cards and preserves touch target',
    (ui, api) async {
      Future<void> verify(String tooltip, IconData glyph) async {
        final target = find.byTooltip(tooltip);
        await ui.wait(target);
        await ui.tester.ensureVisible(target);
        await ui.tester.pumpAndSettle();
        final icon = find.descendant(of: target, matching: find.byIcon(glyph));
        final row = find.ancestor(of: target, matching: find.byType(Row)).first;
        final iconRect = ui.tester.getRect(icon);
        final rowRect = ui.tester.getRect(row);
        final hitRect = ui.tester.getRect(target);
        expect(iconRect.right, closeTo(rowRect.right, 1));
        expect(hitRect.width, greaterThanOrEqualTo(48));
        expect(hitRect.height, greaterThanOrEqualTo(48));
      }

      await ui.openHome();
      await ui.go('Search Institution');
      await ui.wait(ui.text('Alpha Academy'));
      await ui.enter('Enter keyword...', 'Alpha');
      await ui.tap(
        find.descendant(
          of: find.byType(ExpansionTile),
          matching: ui.text('Alpha Academy'),
        ),
      );
      await verify('Save institution', Icons.bookmark_border_rounded);
      await ui.tap(find.byTooltip('Save institution'));
      await verify('Remove from saved', Icons.bookmark_rounded);
      await ui.tap(find.byTooltip('Home'));
      await ui.go('Search Course');
      await ui.wait(ui.text('Engineering'));
      await ui.enter('Enter course name...', 'Engineering');
      await ui.tap(
        find.descendant(
          of: find.byType(ExpansionTile),
          matching: ui.text('Engineering'),
        ),
      );
      await verify('Save course', Icons.bookmark_border_rounded);
      await ui.tap(find.byTooltip('Save course'));
      await verify('Remove from saved', Icons.bookmark_rounded);
    },
  );
}
