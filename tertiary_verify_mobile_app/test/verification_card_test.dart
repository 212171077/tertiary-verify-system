import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tertiary_verify/model/institution.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/pages/verification_card.dart';

Institution institution({
  String status = 'PROV-APPROVED',
  String accreditedNumber = 'NQF-123',
  String name = 'Example Tertiary Institution',
}) => Institution(
  id: 42,
  name: name,
  knownAs: 'ITI',
  cellNumber: '0710000000',
  email: 'private@example.invalid',
  accreditedNumber: accreditedNumber,
  addressList: [],
  image: 'assets/images/institution.png',
  accreditedStartDate: '2025-01-01',
  accreditedEndDate: '2028-12-31',
  applyLink: '',
  showApplyLink: false,
  status: status,
  statusDescription: '',
  prioritize: false,
);

VerificationSnapshot snapshot({bool cached = false, DateTime? checkedAt}) =>
    VerificationSnapshot(
      institution: institution(),
      checkedAt: checkedAt,
      isCached: cached,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = VerificationSharing.platform;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test(
    'share data carries only public accreditation information and true retrieval time',
    () {
      final item = snapshot(checkedAt: DateTime.utc(2027, 1, 2, 4, 5));
      expect(item.summary, contains('Provisionally approved'));
      expect(item.summary, contains('NQF-123'));
      expect(item.summary, contains('Valid until: 2028-12-31'));
      expect(item.summary, contains('Directory checked: 2027-01-02 04:05 UTC'));
      expect(item.summary, contains('not an accreditation certificate'));
      expect(item.summary, isNot(contains('private@example.invalid')));
      expect(item.summary, isNot(contains('0710000000')));
    },
  );

  test('stored record never appears to be newly verified', () {
    final cached = snapshot(
      cached: true,
      checkedAt: DateTime.utc(2026, 12, 30),
    );
    expect(cached.summary, contains('2026-12-30 00:00 UTC'));
    expect(cached.summary, contains('Status may have changed'));
    final unknown = snapshot();
    expect(unknown.summary, contains('Retrieval time unavailable'));
    expect(unknown.summary, contains('Status may have changed'));
  });

  test('missing number and unknown status are not labelled approved', () {
    final item = VerificationSnapshot(
      institution: institution(status: '', accreditedNumber: ''),
      checkedAt: null,
      isCached: true,
    );
    expect(item.approved, false);
    expect(item.provisional, false);
    expect(item.summary, contains('Accreditation status: Not available'));
    expect(item.summary, contains('Accreditation number: Not available'));
  });

  testWidgets('compact and enlarged-text card has no layout exceptions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: Common.theme,
        builder: (_, child) => MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.6),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: VerificationCard(
              snapshot: VerificationSnapshot(
                institution: institution(
                  name:
                      'A long fictional institution name for testing narrow phones',
                ),
                checkedAt: DateTime.utc(2027, 1, 2),
                isCached: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Directory checked'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('share image dispatches once and restores the share action', (
    tester,
  ) async {
    int calls = 0;
    Uint8List? png;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'shareImage');
      png = call.arguments['png'] as Uint8List;
      calls++;
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: Common.theme,
        home: Scaffold(
          body: VerificationShareSheet(
            snapshot: snapshot(
              cached: true,
              checkedAt: DateTime.utc(2026, 12, 30),
            ),
          ),
        ),
      ),
    );
    expect(
      find.text('Stored directory record. Status may have changed.'),
      findsOneWidget,
    );
    final share = find.byKey(const ValueKey('share-verification-image'));
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && png == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(png, isNotNull);
    expect(png!.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(tester.widget<ElevatedButton>(share).onPressed, isNotNull);
    expect(find.textContaining('Image sharing is unavailable'), findsNothing);
  });

  testWidgets('native share error leaves a copy-details fallback', (
    tester,
  ) async {
    // Image rasterization is exercised by the host Flutter engine; the platform
    // channel is mocked because native share sheets are not available in widgets.
    Uint8List? png;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'shareImage');
      png = call.arguments['png'] as Uint8List;
      throw PlatformException(code: 'SHARE_UNAVAILABLE');
    });
    String? clipboard;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'] as String;
      }
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: Common.theme,
        home: Scaffold(
          body: VerificationShareSheet(
            snapshot: snapshot(checkedAt: DateTime.utc(2027, 1, 2)),
          ),
        ),
      ),
    );
    final share = find.byKey(const ValueKey('share-verification-image'));
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pump();
    // Asynchronous engine PNG encoding is outside the widget fake clock.
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && png == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(png, isNotNull);
    expect(png!.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(find.textContaining('Image sharing is unavailable'), findsOneWidget);
    final copy = find.text('Copy details');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(clipboard, contains('Directory checked: 2027-01-02 00:00 UTC'));
    expect(find.text('Verification details copied.'), findsOneWidget);
  });
}
