import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/main.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/pages/directory_cache_notice.dart';
import 'package:tertiary_verify/service/directory_cache.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'mobile_ui.dart';

class _MemoryStore implements DirectoryCacheStore {
  String? value;
  bool broken = false;
  int writes = 0;
  @override
  Future<String?> read() async {
    if (broken) throw StateError('storage unavailable');
    return value;
  }

  @override
  Future<void> write(String data) async {
    if (broken) throw StateError('storage unavailable');
    writes++;
    value = data;
  }

  @override
  Future<void> remove() async {
    if (broken) throw StateError('storage unavailable');
    value = null;
  }
}

const _host = 'https://offline-directory.example.invalid/api';
final _institutionsUri = Uri.parse('$_host/find_accredited_institutions');
final _coursesUri = Uri.parse('$_host/find_accredited_courses');
Uri _detailUri(int id) => Uri.parse('$_host/find_institution_course/$id');

Map<String, dynamic> _institution(int id) => {
  'id': id,
  'name': 'Example College $id',
  'knownAs': '',
  'cellNumber': '',
  'email': 'public@example.invalid',
  'accreditedNumber': 'INST-$id',
  'addressList': ['Campus $id, Gauteng'],
  'image': '',
  'accreditedStartDate': '01/01/2025',
  'accreditedEndDate': '01/01/2030',
  'applyLink': '',
  'prioritize': false,
  'status': 'APPROVED',
  'statusDescription': 'Approved',
  'unexpectedPrivateField': 'DO-NOT-CACHE',
};

final _course = {
  'id': 15,
  'name': 'Business Administration',
  'type': 'Diploma',
  'level': 'NQF 6',
  'institutionList': List.generate(50, (i) => _institution(i + 1)),
  'unexpectedPrivateField': 'DO-NOT-CACHE',
};

final _institutionCourses = [
  {
    'id': 15,
    'description': 'Business Administration',
    'courseType': 'Diploma',
    'courseLevel': 'NQF 6',
    'unexpectedPrivateField': 'DO-NOT-CACHE',
  },
];

class _Api {
  bool offline = false;
  int? status;
  Object? institutions = [_institution(1)];
  final requests = <http.Request>[];
  http.Client client() => MockClient((request) async {
    requests.add(request);
    if (offline) throw http.ClientException('No connection');
    if (status != null) return http.Response('{}', status!);
    final endpoint = request.url.pathSegments;
    if (endpoint.last == 'get_welcome_data') {
      return http.Response(
        '{"success":true,"dataPrivacyUrl":"https://example.invalid/privacy"}',
        200,
      );
    }
    if (endpoint.last == 'save_statistic') {
      return http.Response('{"success":true}', 200);
    }
    if (endpoint.last == 'find_accredited_institutions') {
      return http.Response(jsonEncode(institutions), 200);
    }
    if (endpoint.last == 'find_accredited_courses') {
      return http.Response(jsonEncode([_course]), 200);
    }
    if (endpoint.contains('find_institution_course')) {
      return http.Response(jsonEncode(_institutionCourses), 200);
    }
    if (endpoint.last == 'contact_us') {
      return http.Response('{"success":true}', 200);
    }
    if (endpoint.contains('find_reported_institution')) {
      return http.Response('{"success":false,"errorMessage":"Not found"}', 200);
    }
    throw StateError('Unexpected request: ${request.url}');
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MemoryStore store;
  late _Api api;
  late DateTime clock;
  late DirectoryCache originalCache;
  late String originalHost;

  setUp(() {
    store = _MemoryStore();
    api = _Api();
    clock = DateTime.utc(2027, 1, 2, 3);
    originalCache = TertiaryVerifyService.directoryCache;
    originalHost = TertiaryVerifyService.hostName;
    TertiaryVerifyService.hostName = _host;
    TertiaryVerifyService.directoryCache = DirectoryCache(
      store: store,
      now: () => clock,
    );
  });
  tearDown(() {
    TertiaryVerifyService.directoryCache = originalCache;
    TertiaryVerifyService.hostName = originalHost;
  });

  test(
    'catalogues, 50 course providers and visited detail survive cache recreation',
    () async {
      await http.runWithClient(() async {
        final institutionLive =
            await TertiaryVerifyService.loadAccreditedInstitutions();
        final courseLive = await TertiaryVerifyService.loadAccreditedCourses();
        final detailLive = await TertiaryVerifyService.loadInstitutionCourses(
          1,
        );
        final checkedAt = clock;
        expect(institutionLive.isCached, isFalse);
        expect(courseLive.isCached, isFalse);
        expect(detailLive.isCached, isFalse);
        expect(courseLive.items.single.institutions.length, 50);
        expect(
          TertiaryVerifyService.isCachedInstitution(
            institutionLive.items.single,
          ),
          isFalse,
        );
        expect(
          TertiaryVerifyService.directoryCheckedAtFor(
            institutionLive.items.single,
          ),
          checkedAt,
        );
        expect(store.value, isNot(contains('DO-NOT-CACHE')));

        // Simulate restart: recreate the cache with the same device storage.
        clock = clock.add(const Duration(hours: 3));
        TertiaryVerifyService.directoryCache = DirectoryCache(
          store: store,
          now: () => clock,
        );
        api.offline = true;
        final institutionSaved =
            await TertiaryVerifyService.loadAccreditedInstitutions();
        final courseSaved = await TertiaryVerifyService.loadAccreditedCourses();
        final detailSaved = await TertiaryVerifyService.loadInstitutionCourses(
          1,
        );
        expect(institutionSaved.isCached, isTrue);
        expect(institutionSaved.checkedAt, checkedAt);
        expect(institutionSaved.items.single.accreditedNumber, 'INST-1');
        expect(institutionSaved.items.single.addressList, [
          'Campus 1, Gauteng',
        ]);
        expect(courseSaved.isCached, isTrue);
        expect(courseSaved.checkedAt, checkedAt);
        expect(courseSaved.items.single.institutions.length, 50);
        expect(detailSaved.isCached, isTrue);
        expect(detailSaved.items.single.name, 'Business Administration');
        final provider = courseSaved.items.single.institutions.last;
        expect(TertiaryVerifyService.isCachedInstitution(provider), isTrue);
        expect(
          TertiaryVerifyService.directoryCheckedAtFor(provider),
          checkedAt,
        );
        // Unvisited institution courses cannot appear as empty/successful offline.
        await expectLater(
          TertiaryVerifyService.loadInstitutionCourses(2),
          throwsA(isA<http.ClientException>()),
        );
        // Legacy callers without a cached notice keep live-only behavior.
        await expectLater(
          TertiaryVerifyService.fetchAccreditedInstitutions(),
          throwsA(isA<http.ClientException>()),
        );
      }, api.client);
    },
  );

  test(
    'first offline visit has no data; other sources cannot read cache',
    () async {
      await http.runWithClient(() async {
        api.offline = true;
        await expectLater(
          TertiaryVerifyService.loadAccreditedInstitutions(),
          throwsA(isA<http.ClientException>()),
        );
        api.offline = false;
        await TertiaryVerifyService.loadAccreditedInstitutions();
        TertiaryVerifyService.hostName = 'https://another.example.invalid/api';
        api.offline = true;
        await expectLater(
          TertiaryVerifyService.loadAccreditedInstitutions(),
          throwsA(isA<http.ClientException>()),
        );
      }, api.client);
    },
  );

  test(
    'retry replaces previous cache including an explicit empty response',
    () async {
      await http.runWithClient(() async {
        await TertiaryVerifyService.loadAccreditedInstitutions();
        clock = clock.add(const Duration(days: 1));
        api.status = 503;
        final unavailable =
            await TertiaryVerifyService.loadAccreditedInstitutions();
        expect(unavailable.isCached, isTrue);
        expect(unavailable.checkedAt, isNot(clock));
        api.status = null;
        api.institutions = [];
        final empty = await TertiaryVerifyService.loadAccreditedInstitutions();
        expect(empty.items, isEmpty);
        expect(empty.isCached, isFalse);
        expect(empty.checkedAt, clock);
        api.offline = true;
        final cachedEmpty =
            await TertiaryVerifyService.loadAccreditedInstitutions();
        expect(cachedEmpty.items, isEmpty);
        expect(cachedEmpty.isCached, isTrue);
        expect(cachedEmpty.checkedAt, clock);
      }, api.client);
    },
  );

  test('expired, corrupt or denied snapshots are never substituted', () async {
    await http.runWithClient(() async {
      await TertiaryVerifyService.loadAccreditedInstitutions();
      clock = clock.add(const Duration(days: 31));
      api.offline = true;
      await expectLater(
        TertiaryVerifyService.loadAccreditedInstitutions(),
        throwsA(isA<http.ClientException>()),
      );
      api.offline = false;
      await TertiaryVerifyService.loadAccreditedInstitutions();
      api.institutions = 'malformed';
      await expectLater(
        TertiaryVerifyService.loadAccreditedInstitutions(),
        throwsFormatException,
      );
      api.status = 403;
      await expectLater(
        TertiaryVerifyService.loadAccreditedInstitutions(),
        throwsException,
      );
      api.status = null;
      api.offline = true;
      await expectLater(
        TertiaryVerifyService.loadAccreditedInstitutions(),
        throwsA(isA<http.ClientException>()),
      );
      store.value = '{"version":1,"entries":';
      await expectLater(
        TertiaryVerifyService.loadAccreditedCourses(),
        throwsA(isA<http.ClientException>()),
      );
    }, api.client);
  });

  test(
    'contact and report lookups never persist private information or pretend offline success',
    () async {
      await http.runWithClient(() async {
        final sent = await TertiaryVerifyService.sendContactUsMessage(
          name: 'Synthetic Reporter',
          email: 'private@example.invalid',
          phone: '0710000000',
          message: 'Private contact message',
        );
        expect(sent, isTrue);
        await TertiaryVerifyService.findReportedInstitution('PRIVATE-REF');
        expect(store.value, isNull);
        expect(store.writes, 0);
        api.offline = true;
        final failed = await TertiaryVerifyService.sendContactUsMessage(
          name: 'Synthetic Reporter',
          email: 'private@example.invalid',
          phone: '0710000000',
          message: 'Private contact message',
        );
        expect(failed, isFalse);
        final status = await TertiaryVerifyService.findReportedInstitution(
          'PRIVATE-REF',
        );
        expect(status.success, isFalse);
        expect(store.writes, 0);
      }, api.client);
    },
  );

  test('storage failure never breaks successful live reads', () async {
    store.broken = true;
    await http.runWithClient(() async {
      final fresh = await TertiaryVerifyService.loadAccreditedInstitutions();
      expect(fresh.items.length, 1);
      expect(fresh.isCached, isFalse);
      api.offline = true;
      await expectLater(
        TertiaryVerifyService.loadAccreditedInstitutions(),
        throwsA(isA<http.ClientException>()),
      );
    }, api.client);
  });

  test(
    'cache is bounded, serialized and only allows public endpoint paths',
    () async {
      final cache = TertiaryVerifyService.directoryCache;
      await cache.save(_institutionsUri, [_institution(1)], clock);
      await cache.save(_coursesUri, [_course], clock);
      await Future.wait(
        List.generate(55, (index) {
          final id = index + 1;
          return cache.save(
            _detailUri(id),
            _institutionCourses,
            clock.subtract(Duration(seconds: 55 - id)),
          );
        }),
      );
      final raw = jsonDecode(store.value!)['entries'] as Map;
      expect(raw.length, DirectoryCache.maxEntries);
      expect(raw.containsKey(_institutionsUri.toString()), isTrue);
      expect(raw.containsKey(_coursesUri.toString()), isTrue);
      expect(raw.containsKey(_detailUri(55).toString()), isTrue);
      expect(raw.containsKey(_detailUri(1).toString()), isFalse);
      final before = store.value;
      await cache.save(Uri.parse('$_host/find_reported_institution/PRIVATE'), [
        'secret',
      ], clock);
      expect(store.value, before);
      await cache.save(_coursesUri, ['x' * DirectoryCache.maxBytes], clock);
      // Oversized responses do not replace the previous snapshot with partial data.
      expect(await cache.read(_coursesUri), isNull);
      expect(await cache.read(_institutionsUri), isNotNull);
      expect(
        utf8.encode(store.value!).length,
        lessThanOrEqualTo(DirectoryCache.maxBytes),
      );
    },
  );

  test('native persistence adapter uses app-local allowlisted key', () async {
    String? deviceFile;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(NativeDirectoryCacheStore.channel, (
      call,
    ) async {
      expect((call.arguments as Map)['key'], NativeDirectoryCacheStore.key);
      switch (call.method) {
        case 'read':
          return deviceFile;
        case 'write':
          deviceFile = (call.arguments as Map)['value'] as String;
          return null;
        case 'remove':
          deviceFile = null;
          return null;
        default:
          throw StateError('Unexpected method');
      }
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        NativeDirectoryCacheStore.channel,
        null,
      ),
    );
    final first = DirectoryCache(now: () => clock);
    await first.save(_institutionsUri, [_institution(1)], clock);
    final second = DirectoryCache(now: () => clock);
    expect((await second.read(_institutionsUri))!.checkedAt, clock);
    await second.clear();
    expect(await first.read(_institutionsUri), isNull);
  });

  testWidgets(
    'real catalogue screens reopen offline, then refresh live results',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final ui = MobileUi(tester, (_) async {});
      await http.runWithClient(() async {
        // Load both directory catalogues and a visited institution's courses.
        await ui.openHome();
        await ui.go('Search Course');
        await ui.wait(ui.text('Business Administration'));
        await ui.tap(find.byTooltip('Back'));
        await ui.settle();
        await ui.go('Search Institution');
        await ui.wait(ui.text('Example College 1'));
        await ui.tap(ui.text('Example College 1'));
        await ui.tap(ui.text('MORE INFO'));
        await ui.wait(ui.field('Enter course name...'));
        await ui.settle();
        expect(find.byType(DirectoryCacheNotice), findsNothing);

        // Simulate application restart while disconnected, not merely in-memory
        // search data remaining on a previous route.
        clock = clock.add(const Duration(hours: 4));
        TertiaryVerifyService.directoryCache = DirectoryCache(
          store: store,
          now: () => clock,
        );
        api.offline = true;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => SessionProvider(),
            child: const MyApp(),
          ),
        );
        await ui.wait(ui.text('Retry loading privacy information'));
        await ui.tap(ui.text('GET STARTED'));
        await ui.wait(ui.text('How can we help?'));
        await ui.settle();
        await ui.go('Search Course');
        await ui.wait(ui.text('Business Administration'));
        expect(find.byType(DirectoryCacheNotice), findsOneWidget);
        expect(find.textContaining('Last checked:'), findsOneWidget);
        await ui.tap(ui.text('Business Administration'));
        await ui.wait(ui.text('View all 50 institutions'));
        await ui.tap(find.byTooltip('Back'));
        await ui.settle();
        await ui.go('Search Institution');
        await ui.wait(ui.text('Example College 1'));
        expect(find.text('Saved information'), findsOneWidget);
        await ui.enter('Enter keyword...', 'Gauteng');
        await ui.tap(ui.text('Example College 1'));
        await ui.tap(ui.text('MORE INFO'));
        await ui.wait(ui.field('Enter course name...'));
        await ui.settle();
        expect(find.byType(DirectoryCacheNotice), findsNWidgets(2));
        expect(tester.takeException(), isNull);

        // Refresh the same list after connectivity returns with a new record.
        await ui.tap(find.byTooltip('Back'));
        await ui.settle();
        api.offline = false;
        api.institutions = [_institution(2)];
        await ui.tap(find.byTooltip('Refresh directory'));
        await ui.wait(ui.text('Example College 2'));
        expect(find.byType(DirectoryCacheNotice), findsNothing);
        expect(ui.text('Example College 1'), findsNothing);
        expect(tester.takeException(), isNull);
      }, api.client);
    },
  );

  testWidgets(
    'offline notice exposes date, stale warning and retry on compact device',
    (tester) async {
      var refreshed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 320,
                child: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.5),
                  ),
                  child: DirectoryCacheNotice(
                    checkedAt: DateTime.utc(2027, 1, 2, 3),
                    compact: true,
                    onRetry: () => refreshed = true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Saved information'), findsOneWidget);
      expect(find.textContaining('Last checked:'), findsOneWidget);
      expect(find.text('Status may have changed.'), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh directory'));
      expect(refreshed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
