import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/card_spin_route.dart';
import 'package:rummy_tracker/game_flow/game_moments.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const names = [
  'Mia',
  'Alexandria Montgomery',
  'Maksimilijanoslavović',
  'Leo',
  'Zoe',
  'Noa',
  'Ana',
  'Ben',
  'Ivy',
  'Max',
];

Future<void> open(
  WidgetTester tester,
  List<List<int>> rounds, {
  int shift = 0,
}) async {
  final count = rounds.first.length;
  final players = [
    for (var i = 0; i < count; i++)
      Player(id: '$i', name: names[(i + shift) % names.length]),
  ];
  final totals = [
    for (final (i, player) in players.indexed)
      MapEntry(player, rounds.fold(0, (sum, round) => sum + round[i])),
  ]..sort((a, b) => a.value.compareTo(b.value));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => BackgroundService()),
      ],
      child: MaterialApp(
        home: PhaseThreeWinScreen(
          rankings: totals,
          rounds: [
            for (final round in rounds)
              {for (var i = 0; i < count; i++) '$i': round[i]},
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  test('Moments name the right players and rounds', () {
    const rounds = [
      {'a': 35, 'b': -40, 'gone': -500},
      {'a': -140, 'b': 60, 'gone': 900},
      {'a': 60, 'b': -40},
    ];
    const ids = ['a', 'b'];
    final best = bestRound(ids, rounds)!;
    expect((best.score, best.round), (-140, 2));
    expect(best.ids, ['a']);
    // Both had 60 once: no single round to name.
    final worst = worstRound(ids, rounds)!;
    expect((worst.score, worst.round), (60, null));
    expect(worst.ids, ['a', 'b']);
    final lead = tookTheLead(ids, rounds)!;
    expect((lead.round, lead.ids.join()), (2, 'a'));

    // Losing the lead and winning it back counts from the last time.
    expect(
      tookTheLead(ids, [
        {'a': -10, 'b': 0},
        {'a': 50, 'b': 0},
        {'a': -90, 'b': 0},
      ])!.round,
      3,
    );
    // A shared win goes to whoever held on longest.
    final shared = tookTheLead(ids, [
      {'a': -40, 'b': 0},
      {'a': 0, 'b': -40},
    ])!;
    expect((shared.round, shared.ids.join()), (1, 'a'));
    expect(bestRound(ids, []), isNull);
    expect(tookTheLead(ids, []), isNull);
  });

  testWidgets('The card is dealt face down, then shows the winner', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester, [
      [-40, 20],
    ]);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CardBack), findsOneWidget);
    // Its printed side stays up until the card is edge-on.
    var analytics = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      analytics |= find
          .byKey(const ValueKey('win-analytics'))
          .evaluate()
          .isNotEmpty;
    }
    expect(analytics, isFalse);
    expect(find.text('Mia wins'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Analytics').hitTestable(), findsOneWidget);
  });

  testWidgets('Both sides of the card fit every screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final games = [
      [
        [-40, 20],
      ],
      // Everybody shares the win.
      [
        for (var r = 0; r < 3; r++) [0, 0, 0],
      ],
      [
        [35, -40, 62, 18],
        [-40, 55, 24, 71],
        [80, 100, -140, 46],
      ],
      [
        for (var r = 0; r < 40; r++)
          [for (var i = 0; i < 10; i++) (r * 7 + i * 13) % 60 - 20],
      ],
      [
        [-2147483648, 2147483647, 2147483647, -2147483648],
      ],
    ];
    for (final (size, textScale, language) in [
      (const Size(320, 568), 1.0, 'en'),
      (const Size(320, 568), 2.0, 'bs'),
      (const Size(640, 360), 1.0, 'bs'),
      (const Size(844, 390), 2.0, 'en'),
      (const Size(390, 844), 1.0, 'bs'),
      (const Size(768, 1024), 1.0, 'en'),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      for (final (index, game) in games.indexed) {
        final reason = '$size, text $textScale, $language, game $index';
        SharedPreferences.setMockInitialValues({'app_language': language});
        await open(tester, game, shift: index);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: reason);
        final analytics = find.byKey(const ValueKey('analytics'));
        for (final side in ['win-analytics', 'win-front']) {
          await tester.ensureVisible(analytics);
          await tester.pumpAndSettle();
          await tester.tap(analytics);
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey(side)), findsOneWidget, reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
        }
        for (final action in ['play-again', 'home']) {
          expect(
            find.byKey(ValueKey(action)).hitTestable(),
            findsOneWidget,
            reason: reason,
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    }
  });
}
