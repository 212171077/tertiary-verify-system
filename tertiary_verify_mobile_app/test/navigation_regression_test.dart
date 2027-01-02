import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/pages/home_page.dart';
import 'package:tertiary_verify/pages/failure_bottom_sheet.dart';
import 'package:tertiary_verify/pages/success_bottom_sheet.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

Widget harness() => ChangeNotifierProvider(
  create: (_) => SessionProvider(),
  child: MaterialApp(
    theme: Common.theme,
    routes: {
      '/': (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.pushNamed(context, 'home'),
          child: const Text('WELCOME'),
        ),
      ),
      'home': (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.pushNamed(context, 'form'),
          child: const Text('HOME'),
        ),
      ),
      'form': (_) => const _Form(),
    },
  ),
);

class _Form extends StatefulWidget {
  const _Form();
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Common.buildAppBar(context),
    body: Column(
      children: [
        TextField(controller: controller),
        TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => const FailureBottomSheet(
              title: 'Service unavailable',
              message: 'Try again',
              navTo: 'home',
              eventDesc: 'Failure closed',
              eventTitle: 'Form',
            ),
          ),
          child: const Text('FAIL'),
        ),
        TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => const SuccessBottomSheet(
              title: 'Completed',
              message: 'Success',
              navTo: 'home',
              eventDesc: 'Success closed',
              eventTitle: 'Form',
            ),
          ),
          child: const Text('SUCCEED'),
        ),
      ],
    ),
  );
}

void main() {
  for (final closeByIcon in [true, false]) {
    testWidgets(
      'result sheet close ${closeByIcon ? 'icon' : 'button'} preserves retry draft and removes completed form',
      (tester) async {
        final saved = TertiaryVerifyService.hostName;
        TertiaryVerifyService.hostName = 'https://navigation.test.invalid/api';
        addTearDown(() => TertiaryVerifyService.hostName = saved);
        await http.runWithClient(
          () async {
            await tester.pumpWidget(harness());
            await tester.tap(find.text('WELCOME'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('HOME'));
            await tester.pumpAndSettle();
            await tester.enterText(find.byType(TextField), 'draft information');
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.tap(find.text('FAIL'));
            await tester.pumpAndSettle();
            final close = closeByIcon
                ? find.byTooltip('Close')
                : find.text('CLOSE');
            await tester.tap(close);
            await tester.pumpAndSettle();
            expect(find.text('draft information'), findsOneWidget);
            expect(find.text('HOME'), findsNothing);
            await tester.tap(find.text('SUCCEED'));
            await tester.pumpAndSettle();
            await tester.tap(close);
            await tester.pumpAndSettle();
            expect(find.text('HOME'), findsOneWidget);
            expect(find.text('draft information'), findsNothing);
            Navigator.of(tester.element(find.text('HOME'))).pop();
            await tester.pumpAndSettle();
            expect(find.text('WELCOME'), findsOneWidget);
          },
          () => MockClient((request) async {
            expect(request.url.host, 'navigation.test.invalid');
            return http.Response(jsonEncode({'success': true}), 200);
          }),
        );
      },
    );
  }

  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(900, 600),
  ]) {
    testWidgets(
      'home service navigation layout at ${size.width}x${size.height} with enlarged text',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => SessionProvider(),
            child: MaterialApp(
              theme: Common.theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const HomePage(),
            ),
          ),
        );
        for (final name in [
          'Search Institution',
          'Search Course',
          'Report Institution',
          'Report Course',
          'Contact us',
          'Check Status',
        ]) {
          final finder = find.text(name);
          if (finder.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              finder,
              90,
              scrollable: find.descendant(
                of: find.byType(GridView),
                matching: find.byType(Scrollable),
              ),
            );
          } else {
            await tester.ensureVisible(finder);
          }
          await tester.pumpAndSettle();
          expect(finder, findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
