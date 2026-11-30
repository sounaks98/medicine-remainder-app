import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/app/app_startup.dart';
import 'package:medicine_remainder_app/app/splash/dose_ai_splash_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpSplash(WidgetTester tester, {Size? surfaceSize}) async {
    if (surfaceSize != null) {
      await tester.binding.setSurfaceSize(surfaceSize);
    }
    await tester.pumpWidget(
      const MaterialApp(home: DoseAiSplashScreen()),
    );
    await tester.pump();
  }

  testWidgets('splash fits default and 320×640 surfaces without overflow',
      (WidgetTester tester) async {
    await pumpSplash(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Dose AI'), findsOneWidget);
    expect(find.image(const AssetImage(kDoseAiLogoAsset)), findsOneWidget);

    await pumpSplash(tester, surfaceSize: const Size(320, 640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows title and tagline immediately', (WidgetTester tester) async {
    await pumpSplash(tester);
    expect(find.text('Your medicines, remembered.'), findsOneWidget);
  });

  group('AppStartup gate', () {
    const appKey = Key('next-app');

    Future<AppStartupData> immediateInit() async {
      return const AppStartupData(Text('AppReady', key: appKey));
    }

    Widget buildNext(AppStartupData data) => data.root;

    testWidgets('immediate init shows app after first frame',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppStartup(initialize: immediateInit, appBuilder: buildNext),
        ),
      );
      await tester.pump();
      expect(find.byKey(appKey), findsOneWidget);
    });

    testWidgets('hanging init keeps splash', (WidgetTester tester) async {
      final completer = Completer<AppStartupData>();

      await tester.pumpWidget(
        MaterialApp(
          home: AppStartup(
            initialize: () => completer.future,
            appBuilder: buildNext,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Dose AI'), findsOneWidget);
      expect(find.byKey(appKey), findsNothing);
    });

    testWidgets('failed init shows error and does not build app',
        (WidgetTester tester) async {
      final previousOnError = FlutterError.onError;
      final reported = <FlutterErrorDetails>[];
      FlutterError.onError = (details) => reported.add(details);
      addTearDown(() => FlutterError.onError = previousOnError);

      await tester.pumpWidget(
        MaterialApp(
          home: AppStartup(
            initialize: () async => throw StateError('init failed'),
            appBuilder: buildNext,
          ),
        ),
      );
      await tester.pump();

      expect(reported, isNotEmpty);
      expect(find.textContaining('init failed'), findsOneWidget);
      expect(find.byKey(appKey), findsNothing);
    });
  });
}