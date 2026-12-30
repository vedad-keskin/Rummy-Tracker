import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/components/team_credits_dialog.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/main.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Google Play has no update; unanswered, its check outlives the test.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('rummy_tracker/updates'),
          (_) async => {'status': 'unavailable'},
        );
    PackageInfo.setMockInitialValues(
      appName: 'Rummy Tracker',
      packageName: 'com.rummy.tracker',
      version: '9.8.7',
      buildNumber: '42',
      buildSignature: '',
    );
  });

  const joker = ValueKey('credits-joker');
  const maker = ValueKey('credits-maker');

  testWidgets('Credits need a hold; the joker turns over to who made the app', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final language = tester
        .element(find.byType(MainMenuScreen))
        .read<LanguageService>();
    final credits = find.byKey(const ValueKey('app-credits'));
    expect(tester.getSize(credits).shortestSide, greaterThanOrEqualTo(48));
    expect(find.byKey(const ValueKey('privacy-policy')), findsNothing);
    expect(find.byIcon(Icons.privacy_tip_outlined), findsNothing);
    expect(find.byTooltip('About Rummy Tracker'), findsNothing);
    await tester.tap(credits);
    await tester.pumpAndSettle();
    expect(find.byType(TeamCreditsDialog), findsNothing);

    await tester.longPress(credits);
    await tester.pumpAndSettle();
    expect(find.text('Credits'), findsOneWidget);
    expect(find.byKey(joker), findsOneWidget);
    expect(find.byKey(maker), findsNothing);
    // The studio is printed in ink; its own cream would vanish on the paper.
    final studio = tester.widget<Image>(
      find.descendant(of: find.byKey(joker), matching: find.byType(Image)),
    );
    expect(studio.color, sheetInk);
    expect(studio.semanticLabel, 'Nightfall Studio');

    await tester.tap(find.byKey(joker));
    await tester.pumpAndSettle();
    expect(find.byKey(joker), findsNothing);
    expect(find.text('Vedad Keskin'), findsOneWidget);
    expect(find.text('Project lead'), findsOneWidget);
    expect(find.text('Version 9.8.7'), findsOneWidget);
    expect(find.textContaining('Build'), findsNothing);

    await language.setLanguage('bs');
    await tester.pumpAndSettle();
    expect(find.text('Zasluge'), findsOneWidget);
    expect(find.text('Voditelj projekta'), findsOneWidget);
    expect(find.text('Verzija 9.8.7'), findsOneWidget);
    await tester.tap(find.byKey(maker));
    await tester.pumpAndSettle();
    expect(find.byKey(joker), findsOneWidget);
    await tester.tap(find.byTooltip('Nazad'));
    await tester.pumpAndSettle();
    expect(find.byType(TeamCreditsDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (size, textScale) in [
    (const Size(320, 568), 2.0),
    (const Size(360, 800), 1.0),
    (const Size(640, 360), 1.0),
    (const Size(640, 360), 2.0),
    (const Size(768, 1024), 1.0),
  ]) {
    testWidgets('Credits are dealt and fit at $size with text $textScale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('app-credits')));
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(joker)).dy, greaterThan(size.height));
      await tester.pumpAndSettle();

      final wide = size.width > size.height;
      final safe = Rect.fromLTRB(0, 24, size.width, size.height - 24);
      final back = tester.getRect(find.byTooltip('Back'));
      void fits(Key side) {
        final card = tester.getRect(find.byKey(side));
        expect(card.height, greaterThan(250));
        expect(safe.contains(card.topLeft), isTrue);
        expect(safe.contains(card.bottomRight), isTrue);
        expect(card.overlaps(back), isFalse);
        if (!wide) {
          final hint = find.text('Tap the card to turn it over');
          expect(card.bottom, lessThan(tester.getRect(hint).top));
        }
      }

      fits(joker);
      if (!wide) {
        await tester.tap(find.byKey(joker));
        await tester.pumpAndSettle();
      }
      // Landscape shows both sides next to each other.
      expect(find.byKey(joker), wide ? findsOneWidget : findsNothing);
      fits(maker);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(TeamCreditsDialog), findsNothing);
    });
  }

  testWidgets('Reduced-motion credits are still; Back dismisses during entry', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final trigger = find.byKey(const ValueKey('app-credits'));
    await tester.longPress(trigger);
    await tester.pump();
    final position = tester.getCenter(find.byKey(joker));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getCenter(find.byKey(joker)), position);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TeamCreditsDialog), findsNothing);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();
    for (final useSystemBack in [false, true]) {
      await tester.longPress(trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      if (useSystemBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('Back'));
      }
      await tester.pumpAndSettle();
      expect(find.byType(TeamCreditsDialog), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
