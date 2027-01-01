import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/main.dart' show MyApp;
import 'package:tertiary_verify/service/session_provider.dart';

typedef Capture = Future<void> Function(String name);

/// Shared UI interactions for mocked widget and real-device test suites.
class MobileUi {
  MobileUi(this.tester, this.capture);
  final WidgetTester tester;
  final Capture capture;

  Finder text(String value) => find.text(value);
  Finder field(String label) => find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        (widget.decoration?.labelText == label ||
            widget.decoration?.hintText == label),
  );

  Future<void> wait(
    Finder finder, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    // Bounded polling also works when the application has an animated spinner.
    final rounds = timeout.inMilliseconds ~/ 100;
    for (var n = 0; n < rounds; n++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) return;
    }
    final visible = tester.allWidgets
        .whereType<Text>()
        .map((widget) => widget.data)
        .whereType<String>()
        .where((value) => value.trim().isNotEmpty)
        .take(45);
    final fields = tester.allWidgets.whereType<TextField>().map(
      (widget) =>
          '${widget.decoration?.labelText ?? widget.decoration?.hintText}: ${widget.controller?.text}',
    );
    fail(
      'Timed out waiting for $finder. Visible text: ${visible.join(' | ')}. '
      'Input values: ${fields.join(' | ')}',
    );
  }

  Future<void> settle() async {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 15),
    );
  }

  Future<void> tap(Finder finder) async {
    await wait(finder);
    expect(finder, findsOneWidget);
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> enter(String label, String value, {bool unfocus = true}) async {
    final target = field(label);
    await wait(target);
    expect(target, findsOneWidget);
    await tester.ensureVisible(target);
    await tester.pump(const Duration(milliseconds: 150));
    // Reacquire focus explicitly after route transitions/modal dismissals. The
    // Android keyboard can otherwise restore the previous composing value.
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.enterText(target, value);
      await tester.pump(const Duration(milliseconds: 200));
      if (unfocus) {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump(const Duration(milliseconds: 200));
        // A native keyboard can still resize the viewport while it closes.
        // Wait for the real inset (zero in mocked tests) before the next tap.
        for (
          var frame = 0;
          frame < 20 && tester.view.viewInsets.bottom > 0;
          frame++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pump(const Duration(milliseconds: 150));
      }
      if (tester.widget<TextField>(target).controller?.text == value) return;
    }
    expect(
      tester.widget<TextField>(target).controller?.text,
      value,
      reason: 'Text input did not commit the requested value for $label',
    );
  }

  Future<void> shot(String name) async {
    await settle();
    expect(tester.takeException(), isNull, reason: 'UI exception before $name');
    await capture(name);
  }

  Future<void> openHome({bool screenshots = false}) async {
    // Start with fresh navigation/provider state, without changing business logic.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SessionProvider(),
        child: const MyApp(),
      ),
    );
    await wait(text('DATA PRIVACY'));
    expect(text('Welcome!'), findsOneWidget);
    if (screenshots) await shot('01-welcome');
    await tap(text('GET STARTED'));
    await wait(text('How can we help?'));
    await settle();
    await wait(text('Search Institution'));
    if (screenshots) await shot('02-home');
  }

  Future<void> go(String name) async {
    final target = text(name);
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: find.descendant(
          of: find.byType(GridView),
          matching: find.byType(Scrollable),
        ),
      );
    }
    await tap(target);
  }

  Future<void> fillPerson(String email) async {
    await enter('Name', 'Synthetic');
    await enter('Surname', 'Reporter');
    await enter('Email address', email);
    await enter('Cell number', '0710000000');
  }

  Future<void> institutionSearch() async {
    await openHome(screenshots: true);
    await go('Search Institution');
    await wait(field('Enter keyword...'));
    await enter('Enter keyword...', 'E2E Public');
    await wait(text('E2E Public Approved'));
    expect(text('E2E Public Provisional'), findsOneWidget);
    for (final hidden in [
      'Pending',
      'Rejected',
      'Updating',
      'Deleted',
      'Expired dates',
      'Future dates',
    ]) {
      expect(text('E2E Public $hidden'), findsNothing);
    }
    await shot('03-institution-search');
    await enter('Enter keyword...', 'E2E-PUBLIC-0');
    await tap(
      find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: text('E2E Public Approved'),
          )
          .first,
    );
    await wait(text('MORE INFO'));
    await shot('04-institution-expanded');
    await tap(text('MORE INFO'));
    await wait(text('Institution Details'));
    await shot('05-institution-details');
    await wait(field('Enter course name...'));
    await enter('Enter course name...', 'E2E Public Course');
    await tap(
      find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: text('E2E Public Course'),
          )
          .first,
    );
    // Bring the expanded metadata into view before taking its screenshot.
    await wait(text('Course level'));
    await tester.ensureVisible(text('Course level'));
    await tester.pump(const Duration(milliseconds: 250));
    await shot('06-institution-course-expanded');
    await tap(find.byIcon(Icons.arrow_back_rounded));
    await settle();
    await enter('Enter keyword...', 'does-not-exist-17842');
    await wait(text('Institution not found'));
    await shot('07-institution-empty');
  }

  Future<void> courseSearch() async {
    await openHome();
    await go('Search Course');
    await wait(field('Enter course name...'));
    await enter('Enter course name...', 'E2E Public Course');
    await tap(
      find
          .descendant(
            of: find.byType(ExpansionTile),
            matching: text('E2E Public Course'),
          )
          .first,
    );
    await wait(text('E2E Public Approved'));
    expect(text('E2E Public Provisional'), findsOneWidget);
    expect(text('E2E Public Pending'), findsNothing);
    await shot('08-course-search-expanded');
    await tap(text('E2E Public Approved'));
    await wait(text('Institution Details'));
    await shot('09-course-institution-details');
    await tap(find.byIcon(Icons.arrow_back_rounded));
    await settle();
    await wait(text('Accredited Courses'));
    await enter('Enter course name...', 'not-a-real-course-128');
    await wait(text('Course not found'));
    await shot('10-course-empty');
  }

  Future<void> contact(
    String email, {
    bool failure = false,
    bool alreadyOpen = false,
    Future<void> Function(MobileUi)? beforeSubmit,
  }) async {
    if (!alreadyOpen) {
      await openHome();
      await go('Contact us');
    }
    await shot('11-contact-form');
    await tap(text('SUBMIT'));
    await wait(text('Please enter your full name'));
    await shot('12-contact-validation');
    await enter('Full Name', 'Synthetic Contact');
    await enter('Email', email);
    await enter('Phone Number', '+27710000000');
    await enter('Message', 'Mobile E2E contact message');
    await beforeSubmit?.call(this);
    await tap(text('SUBMIT'));
    await wait(text(failure ? 'Service unavailable' : 'Message sent'));
    await shot(failure ? '14-contact-failure' : '13-contact-success');
  }

  Future<void> reportInstitution(
    String email, {
    Future<void> Function(MobileUi)? beforeSubmit,
  }) async {
    await openHome();
    await go('Report Institution');
    await shot('15-institution-personal-details');
    await tap(text('NEXT'));
    await wait(text('Please enter your name'));
    await shot('16-institution-personal-validation');
    await fillPerson(email);
    await tap(text('NEXT'));
    await wait(text('Institution details'));
    await shot('17-institution-report-details');
    await tap(text('NEXT'));
    await wait(text('Please enter institution name').first);
    await enter('Institution Name', 'Mobile E2E Bogus College');
    await enter('Known as', 'Mobile Alias');
    await enter('Additional Info', 'Synthetic mobile institution report');
    await tap(text('PREVIOUS'));
    await wait(text('Personal details'));
    expect(find.text(email), findsOneWidget);
    await tap(text('NEXT'));
    expect(text('Mobile E2E Bogus College'), findsOneWidget);
    await tap(text('NEXT'));
    await wait(text('Institution address'));
    await shot('18-institution-address');
    await tap(text('SUBMIT'));
    await wait(text('Please enter address line 1'));
    await enter('Address line 1', '11 Mobile Test Road');
    await enter('Address line 2', 'Test Campus');
    await enter('Suburb/Area', 'Test Suburb');
    await enter('Postal code', '12345');
    await enter('Province', 'Gauteng', unfocus: false);
    await assertAutocompleteWidth('Province');
    await capture('47-province-suggestions');
    await tap(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.data == 'Gauteng',
      ),
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tap(text('SUBMIT'));
    await wait(
      text(
        'Invalid suburb code. Please enter a valid South African suburb code.',
      ),
    );
    await enter('Postal code', '1234');
    await beforeSubmit?.call(this);
    await tap(text('SUBMIT'));
    await wait(text('Institution reported'));
    await shot('19-institution-report-success');
  }

  Future<void> assertAutocompleteWidth(String label) async {
    final popup = find.byKey(ValueKey('autocomplete-options-$label'));
    await wait(popup);
    final fieldRect = tester.getRect(field(label));
    final popupRect = tester.getRect(popup);
    expect(popupRect.left, closeTo(fieldRect.left, 1));
    expect(popupRect.right, closeTo(fieldRect.right, 1));
    expect(popupRect.height, lessThanOrEqualTo(241));
  }

  Future<void> reportCourse(
    String email, {
    required bool manual,
    Future<void> Function(MobileUi)? beforeSubmit,
  }) async {
    await openHome();
    await go('Report Course');
    if (!manual) await shot('20-course-personal-details');
    await tap(text('NEXT'));
    await wait(text('Please enter your name'));
    await fillPerson(email);
    await tap(text('NEXT'));
    await wait(text('Course details'));
    if (!manual) {
      await shot('21-course-report-details');
      await tap(text('SUBMIT'));
      await wait(text('Please select an institution'));
      await shot('22-course-validation');
    }
    // Lookup responses arrive asynchronously; wait for selectable menu entries.
    await enter('Institution', 'E2E Public Approved', unfocus: false);
    await assertAutocompleteWidth('Institution');
    await wait(
      find.descendant(
        of: find.byType(ListTile),
        matching: text('E2E Public Approved'),
      ),
    );
    await tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: text('E2E Public Approved'),
      ),
    );
    FocusManager.instance.primaryFocus?.unfocus();
    if (manual) {
      await enter('Bogus course details', 'Mobile manual course');
    } else {
      await enter('Course', 'E2E Public Course', unfocus: false);
      await assertAutocompleteWidth('Course');
      await tap(
        find.descendant(
          of: find.byType(ListTile),
          matching: text('E2E Public Course'),
        ),
      );
      FocusManager.instance.primaryFocus?.unfocus();
    }
    await enter('Additional Info', 'Synthetic report details');
    await shot(
      manual ? '24-course-manual-completed' : '23-course-linked-completed',
    );
    await beforeSubmit?.call(this);
    await tap(text('SUBMIT'));
    await wait(text('Bogus course reported'));
    await shot(
      manual ? '26-course-manual-success' : '25-course-linked-success',
    );
  }

  Future<void> checkStatus(
    String reference,
    String name, {
    bool info = false,
    String? screenshotName,
    String? expectedReportType,
    String? expectedStatus,
  }) async {
    await openHome();
    await go('Check Status');
    if (info) {
      await shot('27-track-report');
      await tap(find.byIcon(Icons.info_outline));
      await wait(text('Reference number'));
      await shot('28-reference-help');
      await tap(text('OK'));
      await tap(find.byIcon(Icons.search_rounded));
      await wait(text('Please enter your reference number'));
      await shot('29-reference-validation');
      for (final missing in ['UNKNOWN-REFERENCE', 'E2E-DELETED-REFERENCE']) {
        await enter('Reference Number', missing);
        await tap(find.byIcon(Icons.search_rounded));
        await wait(text('Invalid reference number'));
        if (missing == 'UNKNOWN-REFERENCE') {
          await shot('30-reference-not-found');
        }
        await tap(find.byIcon(Icons.close));
        await settle();
        expect(
          text('Invalid reference number'),
          findsNothing,
          reason:
              'The previous error sheet must dismiss before checking another reference.',
        );
        await wait(field('Reference Number'));
      }
    }
    await enter('Reference Number', reference.toLowerCase());
    await tap(find.byIcon(Icons.search_rounded));
    await wait(text('Status details'));
    expect(text(name), findsOneWidget);
    expect(text(reference), findsOneWidget);
    if (expectedReportType != null)
      expect(text(expectedReportType), findsOneWidget);
    if (expectedStatus != null) expect(text(expectedStatus), findsOneWidget);
    await shot(
      screenshotName ??
          (info ? '31-reference-status' : '32-submitted-report-status'),
    );
  }
}
