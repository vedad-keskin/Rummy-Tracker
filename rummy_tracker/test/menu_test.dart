import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_one_selection.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/players_section/players_screen.dart';
import 'package:rummy_tracker/ranking_section/ranking_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> _saved({
  String language = 'en',
  List<String> players = const ['mia', 'leo'],
  int? rounds,
}) => {
  'app_language': language,
  'rummy_players': jsonEncode([
    for (final id in players) {'id': id, 'name': id, 'wins': 0},
  ]),
  if (rounds != null)
    'rummy_game_state': jsonEncode({
      'selectedPlayerIds': ['mia', 'leo'],
      'rounds': [
        for (var round = 0; round < rounds; round++) {'mia': 10, 'leo': -40},
      ],
    }),
};

Future<void> _pumpMenu(WidgetTester tester, Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => BackgroundService()),
      ],
      child: const MaterialApp(home: MainMenuScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

/// The box around a widget on screen, also when it is tilted.
Rect _bounds(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

void main() {
  const play = ValueKey('menu-play');
  const players = ValueKey('menu-players');
  const ranking = ValueKey('menu-ranking');

  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  testWidgets('Every card fits, reads clearly and opens on all screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (size, textScale, language) in [
      (const Size(320, 568), 1.0, 'en'),
      (const Size(320, 568), 2.0, 'bs'),
      (const Size(390, 844), 1.0, 'bs'),
      (const Size(390, 844), 2.0, 'en'),
      (const Size(640, 360), 1.0, 'en'),
      (const Size(640, 360), 2.0, 'bs'),
      (const Size(844, 390), 1.0, 'bs'),
      (const Size(768, 1024), 1.0, 'en'),
      (const Size(1024, 768), 1.3, 'bs'),
    ]) {
      final reason = '$size, text $textScale, $language';
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await _pumpMenu(tester, _saved(language: language, rounds: 11));
      expect(tester.takeException(), isNull, reason: reason);

      final front = tester.getRect(find.byKey(play));
      final english = language == 'en';
      for (final label in [
        english ? 'Players' : 'Igrači',
        english ? 'Ranking' : 'Rang lista',
      ]) {
        final rect = _bounds(tester, find.text(label));
        expect(rect.overlaps(front), isFalse, reason: '$label at $reason');
        expect(rect.left, greaterThanOrEqualTo(0), reason: reason);
        expect(rect.right, lessThanOrEqualTo(size.width), reason: reason);
        expect(rect.height, greaterThan(14), reason: '$label at $reason');
      }
      expect(
        find.text(english ? 'Continue\nround 12' : 'Nastavi\nrundu 12'),
        findsOneWidget,
        reason: reason,
      );
      // Nothing covers the logo, the cards or the footer.
      final logo = tester.getRect(find.bySemanticsLabel('Rummy Tracker'));
      expect(logo.shortestSide, greaterThan(110), reason: reason);
      final footer = tester.getRect(
        find.byKey(const ValueKey('change-background')),
      );
      final safe = Rect.fromLTRB(0, 24, size.width, size.height - 24);
      for (final key in [play, players, ranking]) {
        final card = _bounds(tester, find.byKey(key));
        expect(card.overlaps(logo.deflate(4)), isFalse, reason: reason);
        expect(card.overlaps(footer), isFalse, reason: reason);
        expect(card.top, greaterThanOrEqualTo(safe.top), reason: reason);
        expect(card.bottom, lessThanOrEqualTo(safe.bottom), reason: reason);
      }

      for (final (key, page) in [
        (players, PlayersScreen),
        (ranking, RankingScreen),
      ]) {
        final label = find.descendant(
          of: find.byKey(key),
          matching: find.byType(FittedBox),
        );
        await tester.tapAt(tester.getCenter(label.last));
        await tester.pumpAndSettle();
        expect(find.byType(page), findsOneWidget, reason: reason);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('Play continues a saved game, even when tapped twice', (
    tester,
  ) async {
    await _pumpMenu(tester, _saved(rounds: 2));
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byKey(play)),
      isSemantics(
        label: 'Continue round 3',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    final card = tester.widget<InkWell>(
      find.descendant(of: find.byKey(play), matching: find.byType(InkWell)),
    );
    // The second tap arrives while the first is still loading the game.
    card.onTap!();
    card.onTap!();
    await tester.pumpAndSettle();
    expect(find.byType(PhaseTwoTrackingScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(PhaseTwoTrackingScreen), findsNothing);
    expect(find.byType(MainMenuScreen), findsOneWidget);
  });

  testWidgets('Play says so when no saved game can continue', (tester) async {
    // One of the two players of the saved game was deleted.
    await _pumpMenu(tester, _saved(players: ['mia', 'zoe'], rounds: 2));
    expect(find.text('Play'), findsOneWidget);
    await tester.tap(find.byKey(play));
    await tester.pumpAndSettle();
    expect(find.byType(PhaseOneScreen), findsOneWidget);
  });

  testWidgets('A card spins into its page and back into the hand', (
    tester,
  ) async {
    await _pumpMenu(tester, _saved());
    double shown(Finder finder) => tester
        .widgetList<Opacity>(
          find.ancestor(of: finder, matching: find.byType(Opacity)),
        )
        .fold(1, (value, widget) => value * widget.opacity);
    final page = find.byType(PlayersScreen);

    await tester.tap(find.byKey(players));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    // One card is in the air, its place in the hand is empty.
    expect(find.byKey(players), findsNWidgets(2));
    expect(shown(find.byKey(players).first), 0);
    expect(shown(page), 0);
    await tester.pump(const Duration(milliseconds: 420));
    expect(shown(page), 1);
    expect(tester.getRect(page).width, lessThan(800));
    final state = tester.state(page);
    await tester.pumpAndSettle();
    expect(tester.state(page), same(state));
    expect(tester.getRect(page), const Rect.fromLTWH(0, 0, 800, 600));

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(players), findsNWidgets(2));
    // The card never blinks while it is handed back.
    for (var frame = 0; frame < 15; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final cards = find.byKey(players).evaluate().length;
      expect(
        cards == 2 || shown(find.byKey(players)) == 1,
        isTrue,
        reason: 'frame $frame',
      );
    }
    await tester.pumpAndSettle();
    expect(page, findsNothing);
    expect(shown(find.byKey(players)), 1);
    expect(tester.takeException(), isNull);

    // Reduced motion: no spin, only a short fade.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    await tester.tap(find.byKey(players));
    await tester.pump();
    expect(find.byKey(players), findsOneWidget);
    expect(shown(page), 1);
    await tester.pumpAndSettle();
    expect(page.hitTestable(), findsOneWidget);
  });

  testWidgets('The label updates when the menu is shown again', (tester) async {
    await _pumpMenu(tester, _saved());
    expect(find.text('Play'), findsOneWidget);
    await tester.tap(find.byKey(players));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'rummy_game_state',
      _saved(rounds: 4)['rummy_game_state']! as String,
    );
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('Continue\nround 5'), findsOneWidget);
  });
}
