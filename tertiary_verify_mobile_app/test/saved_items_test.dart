import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tertiary_verify/model/course_detail.dart';
import 'package:tertiary_verify/model/institution.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/pages/saved_items_page.dart';
import 'package:tertiary_verify/service/saved_items.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

Institution institution(int id) => Institution(
  id: id,
  name: 'Test University',
  knownAs: '',
  cellNumber: 'private-not-saved',
  email: '',
  accreditedNumber: 'status-not-saved',
  addressList: [],
  image: '',
  accreditedStartDate: '',
  accreditedEndDate: '',
  applyLink: '',
  showApplyLink: false,
  status: 'APPROVED',
  statusDescription: 'Approved',
  prioritize: false,
);

CourseDetail course(String type) => CourseDetail(
  image: '',
  name: 'Business Studies',
  type: type,
  level: '6',
  institutions: [institution(1)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('tertiary_verify/local_data');
  String? record;
  bool failWrite = false;
  final originalHost = TertiaryVerifyService.hostName;
  setUp(() {
    record = null;
    failWrite = false;
    TertiaryVerifyService.hostName = 'https://bookmarks.test.invalid';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.arguments['key'], 'student-bookmarks-v1');
          if (call.method == 'read') return record;
          if (call.method == 'remove') {
            record = null;
            return null;
          }
          if (call.method == 'write') {
            if (failWrite) throw PlatformException(code: 'disk-full');
            record = call.arguments['value'] as String;
            return null;
          }
          throw MissingPluginException();
        });
  });
  tearDown(() {
    TertiaryVerifyService.hostName = originalHost;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'saved identities persist across store recreation, distinct qualification types, no private or status data',
    () async {
      final store = SavedItemsStore();
      expect(await store.toggle(SavedItem.institution(institution(1))), true);
      expect(await store.toggle(SavedItem.institution(institution(2))), true);
      expect(await store.toggle(SavedItem.course(course('Diploma'))), true);
      expect(await store.toggle(SavedItem.course(course('Degree'))), true);
      expect(record, isNot(contains('private-not-saved')));
      expect(record, isNot(contains('status-not-saved')));
      expect(record, isNot(contains('APPROVED')));
      final restored = SavedItemsStore();
      await restored.load();
      expect(restored.items.length, 4);
      expect(
        await restored.toggle(SavedItem.institution(institution(1))),
        true,
      );
      expect(restored.items.length, 3);
      final reopened = SavedItemsStore();
      await reopened.load();
      expect(reopened.items.length, 3);
      expect(await reopened.clear(), true);
      expect(reopened.items, isEmpty);
    },
  );

  test(
    'failed write does not display a false bookmark; backend scope does not leak',
    () async {
      final store = SavedItemsStore();
      failWrite = true;
      expect(await store.toggle(SavedItem.institution(institution(1))), false);
      expect(store.items, isEmpty);
      failWrite = false;
      expect(await store.toggle(SavedItem.institution(institution(1))), true);
      TertiaryVerifyService.hostName = 'https://other.test.invalid';
      final other = SavedItemsStore();
      await other.load();
      expect(other.items, isEmpty);
    },
  );

  test('corrupted local bookmark data can be cleared explicitly', () async {
    record = 'broken JSON';
    final store = SavedItemsStore();
    await store.load();
    expect(store.unavailable, isTrue);
    expect(await store.clear(), isTrue);
    expect(record, isNull);
    expect(store.unavailable, isFalse);
  });

  testWidgets(
    'bookmark UI saves, reopens shortlist, shows both kinds, and removes',
    (tester) async {
      final store = SavedItemsStore.instance;
      await store.reload();
      await tester.pumpWidget(
        MaterialApp(
          theme: Common.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  BookmarkButton.institution(institution(1)),
                  BookmarkButton.course(course('Diploma')),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SavedItemsPage()),
                    ),
                    child: const Text('Show saved'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save institution'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save course'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show saved'));
      await tester.pumpAndSettle();
      expect(find.text('Test University'), findsOneWidget);
      await tester.tap(find.text('Courses (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Business Studies'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove from saved'));
      await tester.pumpAndSettle();
      expect(find.text('No saved courses yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'saved shortlist fits compact large text, retains exact course and confirms clear',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final store = SavedItemsStore.instance;
      await store.reload();
      final selected = SavedItem.course(
        CourseDetail(
          image: '',
          name:
              'Advanced Diploma in Business Administration and Financial Management',
          type: 'Advanced Diploma',
          level: 'NQF 7',
          institutions: [],
        ),
      );
      await store.toggle(SavedItem.institution(institution(1)));
      await store.toggle(selected);
      SavedItem? opened;
      await tester.pumpWidget(
        MaterialApp(
          theme: Common.theme,
          home: const SavedItemsPage(),
          routes: {
            'search_course': (context) {
              opened = ModalRoute.of(context)!.settings.arguments as SavedItem;
              return Scaffold(
                appBar: AppBar(),
                body: const Text('Course result'),
              );
            },
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Institutions (1)'), findsOneWidget);
      expect(find.text('Courses (1)'), findsOneWidget);
      await tester.tap(find.text('Courses (1)'));
      await tester.pumpAndSettle();
      final view = find.text('View course');
      await tester.scrollUntilVisible(
        view,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(view);
      await tester.pumpAndSettle();
      await tester.tap(view);
      await tester.pumpAndSettle();
      expect(opened?.key, selected.key);
      expect(find.text('Course result'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final clear = find.text('Clear all');
      await tester.scrollUntilVisible(
        clear,
        -100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.items, hasLength(2));
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(store.items, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
