import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/card_spin_route.dart';
import 'package:rummy_tracker/components/how_to_play_button.dart';
import 'package:rummy_tracker/components/language_switch.dart';
import 'package:rummy_tracker/layouts/how_to_play_screen.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/layouts/splash_screen.dart';
import 'package:rummy_tracker/main.dart';

void main() {
  // Not the small logos on the backs of the cards.
  final logo = find.byWidgetPredicate(
    (widget) => widget is Image && widget.semanticLabel == 'Rummy Tracker',
  );
  const cards = ['menu-players', 'menu-ranking', 'menu-play'];

  /// The opacity [finder] is really shown with.
  double shown(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(
        find.ancestor(of: finder, matching: find.byType(Opacity)),
      )
      .fold(1, (value, widget) => value * widget.opacity);

  /// Starts the app up to the first frame of the intro. Pictures may or may not
  /// finish loading in a test; the splash does not wait long for them.
  Future<void> startIntro(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    final menu = find.byType(MainMenuScreen);
    for (var i = 0; i < 20 && menu.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(menu, findsOneWidget);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Google Play has no update; unanswered, its check outlives the test.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('rummy_tracker/updates'),
          (_) async => {'status': 'unavailable'},
        );
  });

  testWidgets('Intro waits for a window and survives a tiny one', (
    tester,
  ) async {
    // Android can lay out the first frame before the window is sized.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size.zero;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MainMenuScreen), findsNothing);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(360, 40);
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
    expect(find.byType(MainMenuScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(640, 360),
    const Size(768, 1024),
  ]) {
    testWidgets(
      'Intro reaches the menu and header controls receive taps at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetPadding);

        final safeRect = Rect.fromLTWH(0, 24, size.width, size.height - 48);
        final screen = Offset.zero & size;
        await startIntro(tester);
        expect(shown(tester, logo), lessThan(1));

        // The logo starts in the middle, before any card is in sight.
        await tester.pump(const Duration(milliseconds: 400));
        expect(shown(tester, logo), 1);
        final logoStart = tester.getCenter(logo);
        expect((logoStart - screen.center).distance, lessThan(1));
        expect(find.byType(CardBack), findsNWidgets(3));
        for (final back in find.byType(CardBack).evaluate()) {
          final box = back.renderObject! as RenderBox;
          final rect = MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          );
          expect(rect.overlaps(screen), isFalse);
        }

        // All three lie face down, and a tap does nothing yet.
        await tester.pump(const Duration(milliseconds: 700));
        expect(find.byType(CardBack), findsNWidgets(3));
        await tester.tapAt(tester.getCenter(find.byType(CardBack).last));
        expect(shown(tester, find.byType(LanguageSwitch)), 0);

        await tester.pump(const Duration(milliseconds: 700));
        expect(find.byType(CardBack), findsNothing);
        final places = [
          for (final card in cards) tester.getRect(find.byKey(ValueKey(card))),
        ];
        final logoPlace = tester.getRect(logo);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.byType(SplashScreen), findsNothing);
        expect(find.byType(MainMenuScreen), findsOneWidget);
        // The dealt cards are the menu: nothing jumps when the intro ends.
        for (final (index, card) in cards.indexed) {
          final rect = tester.getRect(find.byKey(ValueKey(card)));
          expect(
            (rect.topLeft - places[index].topLeft).distance,
            lessThan(0.5),
          );
        }
        expect(tester.getRect(logo), logoPlace);
        expect((logoPlace.center - logoStart).distance, greaterThan(20));
        expect(shown(tester, find.byType(LanguageSwitch)), 1);
        expect(tester.takeException(), isNull);
        expect(find.text('Play'), findsOneWidget);
        expect(find.text('Players'), findsOneWidget);
        expect(find.text('Ranking'), findsOneWidget);
        final backgroundButton = find.byKey(
          const ValueKey('change-background'),
        );
        expect(
          tester.getSize(backgroundButton).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getRect(backgroundButton).bottom,
          lessThanOrEqualTo(safeRect.bottom),
        );

        // Tap the painted controls, including where scroll padding overlaps.
        final language = find.byType(LanguageSwitch);
        final instructions = find.byType(HowToPlayButton);
        await tester.tapAt(tester.getCenter(language));
        await tester.pumpAndSettle();
        expect(find.text('Igraj'), findsOneWidget);
        await tester.tapAt(tester.getCenter(language));
        await tester.pumpAndSettle();
        expect(find.text('Play'), findsOneWidget);

        final instructionsRect = tester.getRect(instructions);
        for (final tap in [
          instructionsRect.center,
          Offset(instructionsRect.left + 12, instructionsRect.center.dy),
          Offset(instructionsRect.right - 12, instructionsRect.center.dy),
        ]) {
          await tester.tapAt(tap);
          await tester.pumpAndSettle();
          expect(find.byType(HowToPlayScreen), findsOneWidget);
          await tester.tap(
            find.descendant(
              of: find.byType(HowToPlayScreen),
              matching: find.byIcon(Icons.arrow_back_ios_new_rounded),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(HowToPlayScreen), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Reduced motion fades to the menu without dealing cards', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await startIntro(tester);
    expect(find.byType(CardBack), findsNothing);
    expect(shown(tester, logo), 1);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Play'), findsOneWidget);
    expect(logo, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Disposing the intro early leaves no delayed navigation', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Play'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'Tables that were pictures keep their color, others fall back',
    () async {
      for (final (saved, table) in [
        (1, CardTable.green),
        (3, CardTable.midnight),
        (4, CardTable.teal),
        (5, CardTable.burgundy),
        (2, CardTable.red),
        ('broken', CardTable.red),
      ]) {
        SharedPreferences.setMockInitialValues({'app_background': saved});
        final backgrounds = BackgroundService();
        await backgrounds.loaded;
        expect(backgrounds.table, table, reason: '$saved');
        expect(backgrounds.everyGame, isFalse);
        backgrounds.dispose();
      }
    },
  );
}
