import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/ranking_section/past_game_screen.dart';
import 'package:rummy_tracker/ranking_section/ranking_screen.dart';
import 'package:rummy_tracker/ranking_section/ranking_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));
Finder inside(String name, String text) =>
    find.descendant(of: key(name), matching: find.text(text));

final names = {
  'mia': 'Mia',
  'leo': 'Leo',
  'zoe': 'Zoe',
  'long': 'Alexandria Montgomery',
  'new': 'Noa',
  'gone': 'Gone',
};

/// [ids] best first.
PlayedGame game(int day, List<String> ids, List<List<int>> rounds) =>
    PlayedGame(
      finishedAt: DateTime(DateTime.now().year, 3, day),
      players: [for (final id in ids) Player(id: id, name: names[id]!)],
      rounds: [for (final round in rounds) Map.fromIterables(ids, round)],
    );

/// Oldest first, as they are stored.
final games = [
  game(
    1,
    ['mia', 'leo', 'gone'],
    [
      [-500, 20, 30],
      [-40, 10, 50],
    ],
  ),
  // A shared win.
  game(
    2,
    ['mia', 'leo'],
    [
      [-40, 0],
      [0, -40],
    ],
  ),
  game(
    3,
    ['leo', 'long'],
    [
      [-500, 1000000],
      [-500, 50],
      [10, -40],
    ],
  ),
  game(
    4,
    ['gone', 'leo', 'mia'],
    [
      [-40, 20, 30],
    ],
  ),
];

Map<String, Object> stored({
  bool history = true,
  bool wins = true,
  int players = 5,
  String language = 'en',
}) => {
  'app_language': language,
  'rummy_players': jsonEncode([
    for (final (id, won) in const [
      ('leo', 2),
      ('mia', 7),
      ('zoe', 0),
      ('long', 2),
      ('new', 0),
    ].take(players))
      {'id': id, 'name': names[id], 'wins': wins ? won : 0},
  ]),
  if (history)
    'rummy_game_history': jsonEncode([for (final g in games) g.toJson()]),
};

Future<void> open(WidgetTester tester) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => BackgroundService()),
      ],
      child: const MaterialApp(home: RankingScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  test('Win rates and records count shared wins and skipped games', () {
    final newestFirst = games.reversed.toList();
    expect(winRates(newestFirst), {
      'mia': (won: 2, played: 3),
      'leo': (won: 2, played: 4),
      'gone': (won: 1, played: 2),
      'long': (won: 0, played: 1),
    });
    final lowest = lowestTotal(newestFirst)!;
    expect(lowest.value, -990);
    expect(lowest.holders, {'leo'});
    final streak = longestStreak(newestFirst)!;
    expect(streak.value, 2);
    // Mia did not play the third game, which does not end the streak.
    expect(streak.holders, {'mia', 'leo'});
    final rummies = mostRummies(newestFirst)!;
    expect(rummies.value, 2);
    expect(rummies.holders, {'leo'});
    expect(longestGame(newestFirst), 3);

    expect(lowestTotal([]), isNull);
    expect(longestStreak([]), isNull);
    expect(mostRummies([games[1]]), isNull);
    expect(longestGame([]), 0);
  });

  test('Damaged history opens as empty', () async {
    for (final value in ['oops', '{}', '[1]', '[{"players":[]}]']) {
      SharedPreferences.setMockInitialValues({'rummy_game_history': value});
      expect(await GameHistoryService().loadGames(), isEmpty, reason: value);
    }
  });

  testWidgets('Podium, win rate, records, past games and reset', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(stored());
    await open(tester);
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    double top(String id) => tester.getTopLeft(key('podium-$id')).dy;
    double left(String id) => tester.getTopLeft(key('podium-$id')).dx;

    // The winner stands in the middle; level players stand equally high.
    expect(left('leo'), lessThan(left('mia')));
    expect(left('mia'), lessThan(left('long')));
    expect(top('mia'), lessThan(top('leo')));
    expect(inside('podium-mia', '7'), findsOneWidget);
    expect(inside('podium-leo', 'wins'), findsOneWidget);
    expect(inside('standing-zoe', '4th'), findsOneWidget);
    expect(inside('standing-new', '4th'), findsOneWidget);

    await tap(key('tab-rate'));
    expect(inside('podium-mia', '67%'), findsOneWidget);
    expect(inside('podium-mia', '2 of 3'), findsOneWidget);
    expect(inside('podium-leo', '50%'), findsOneWidget);
    expect(inside('podium-long', '0%'), findsOneWidget);
    expect(inside('standing-zoe', '–'), findsNWidgets(2));

    await tap(key('tab-records'));
    expect(inside('record_lowest', '−990'), findsOneWidget);
    expect(inside('record_lowest', 'Leo'), findsOneWidget);
    expect(inside('record_streak', 'Mia and Leo'), findsOneWidget);
    expect(inside('record_rummies', '2'), findsOneWidget);
    expect(inside('record_rounds', '3'), findsOneWidget);

    // Newest first, with the saved name of a deleted player.
    expect(inside('past-game-0', '4 Mar'), findsOneWidget);
    expect(inside('past-game-0', 'Gone won'), findsOneWidget);
    expect(inside('past-game-2', 'Mia and Leo won'), findsOneWidget);
    await tap(key('past-game-1'));
    expect(find.byType(PastGameScreen), findsOneWidget);
    expect(find.text('3 Mar'), findsOneWidget);
    await tap(key('cell-0-leo'));
    expect(tester.takeException(), isNull);
    // The sheet turns over to its analytics and back.
    expect(key('past-analytics'), findsNothing);
    await tap(key('analytics'));
    expect(key('cell-0-leo'), findsNothing);
    expect(inside('win_best', '−500'), findsOneWidget);
    expect(inside('win_margin', '1001000'), findsOneWidget);
    await tap(find.text('Score sheet'));
    expect(key('cell-0-leo'), findsOneWidget);
    expect(key('past-analytics'), findsNothing);
    await tap(find.byTooltip('Back'));

    // Reset asks first, then clears both and keeps the roster order.
    await tap(key('reset-wins'));
    await tap(find.text('Keep everything'));
    expect(key('past-game-0'), findsOneWidget);
    await tap(key('reset-wins'));
    expect(find.textContaining('past games'), findsOneWidget);
    await tap(find.widgetWithText(ElevatedButton, 'Reset ranking'));
    expect(key('past-game-0'), findsNothing);
    final players = await PlayerService().loadPlayers();
    expect(players.map((p) => p.id), ['leo', 'mia', 'zoe', 'long', 'new']);
    expect(players.every((p) => p.wins == 0), isTrue);
    expect(await GameHistoryService().loadGames(), isEmpty);
    await tap(key('tab-wins'));
    expect(find.textContaining('No wins yet'), findsOneWidget);
    expect(top('leo'), top('mia'));

    // The history keeps only the newest games.
    final service = GameHistoryService();
    for (var i = 0; i < 501; i++) {
      await service.addGame(games[i == 0 ? 0 : 1]);
    }
    final kept = await service.loadGames();
    expect(kept, hasLength(500));
    expect(kept.last.players, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ranking and past games fit every screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
      for (final (players, wins, history) in [
        (5, true, true),
        (5, false, false),
        // Only players who are new since the saved games.
        (2, true, false),
        (1, true, true),
        (0, true, true),
      ]) {
        final reason = '$size, text $textScale, $language, $players players';
        SharedPreferences.setMockInitialValues(
          stored(
            language: language,
            players: players,
            wins: wins,
            history: history,
          ),
        );
        await open(tester);
        expect(tester.takeException(), isNull, reason: reason);
        if (players > 0) {
          for (final tab in ['rate', 'records', 'wins']) {
            await tester.tap(key('tab-$tab'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$reason, $tab');
          }
        }
        if (players == 5 && history) {
          final past = key('past-game-1');
          if (past.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              past,
              120,
              scrollable: find.byType(Scrollable).last,
            );
          }
          await Scrollable.ensureVisible(tester.element(past), alignment: 0.5);
          await tester.pumpAndSettle();
          await tester.tap(past);
          await tester.pumpAndSettle();
          expect(find.byType(PastGameScreen), findsOneWidget, reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
          // Wide screens show both sides without a button.
          if (size.width < 624) await tester.tap(key('analytics'));
          await tester.pumpAndSettle();
          expect(key('past-analytics'), findsOneWidget, reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    }
  });

  testWidgets('Win rate survives a history of deleted players', (tester) async {
    SharedPreferences.setMockInitialValues({
      ...stored(players: 3),
      'rummy_game_history': jsonEncode([
        game(
          1,
          ['gone', 'long'],
          [
            [-40, 10],
          ],
        ).toJson(),
      ]),
    });
    await open(tester);
    await tester.tap(key('tab-rate'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(key('standing-leo'), findsOneWidget);
  });
}
