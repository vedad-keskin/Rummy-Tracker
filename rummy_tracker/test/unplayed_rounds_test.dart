import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/game_moments.dart';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/ranking_section/past_game_screen.dart';
import 'package:rummy_tracker/ranking_section/ranking_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));
Finder inside(String name, String text) =>
    find.descendant(of: key(name), matching: find.text(text));

final vedo = Player(id: 'vedo', name: 'Vedo');
final said = Player(id: 'said', name: 'Said');
final iman = Player(id: 'iman', name: 'Iman');

Future<void> show(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => BackgroundService()),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

// Own file: LocalWrites is a static queue, so it needs a fresh isolate.
void main() {
  test('A past game with backfilled zeros leaves them out', () {
    // As 3.5.0 stored it: Iman joined after round 2 with 25 points.
    final game = PlayedGame.fromJson({
      'finishedAt': 0,
      'players': [vedo.toJson(), said.toJson(), iman.toJson()],
      'rounds': [
        {'vedo': 10, 'said': 20, 'iman': 0},
        {'vedo': 30, 'said': 40, 'iman': 0},
        {'vedo': 50, 'said': 60, 'iman': 70},
      ],
      'joins': {
        'iman': {'points': 25, 'after': 2},
      },
    });
    final ids = ['vedo', 'said', 'iman'];
    expect(game.rounds.map((round) => round['iman']), [null, null, 70]);
    expect(game.totals, {'vedo': 90, 'said': 120, 'iman': 95});
    final best = bestRound(ids, game.rounds)!;
    expect((best.score, best.ids.join(), best.round), (10, 'vedo', 1));
    final worst = worstRound(ids, game.rounds)!;
    expect((worst.score, worst.ids.join(), worst.round), (70, 'iman', 3));
    expect(longestGame([game]), 3);

    // Saving it again must not bring the zeros back.
    final again = PlayedGame.fromJson(
      jsonDecode(jsonEncode(game.toJson())) as Map<String, dynamic>,
    );
    expect(again.rounds, game.rounds);
    expect(again.totals, game.totals);
  });

  test('Zeros that were played stay', () {
    final rounds = playedRounds(
      [
        {'vedo': 0, 'iman': 0},
        {'vedo': 10, 'iman': 0},
      ],
      const {'iman': (points: 0, after: 1)},
    );
    expect(rounds, [
      {'vedo': 0},
      {'vedo': 10, 'iman': 0},
    ]);
  });

  test('Points typed into an earlier round keep the total, not a record', () {
    // 3.5.0 let people write over the backfilled zeros.
    final game = PlayedGame.fromJson({
      'finishedAt': 0,
      'players': [vedo.toJson(), iman.toJson()],
      'rounds': [
        {'vedo': 10, 'iman': 35},
        {'vedo': 10, 'iman': -500},
        {'vedo': 10, 'iman': 0},
        {'vedo': 10, 'iman': 20},
      ],
      'joins': {
        'iman': {'points': 5, 'after': 3},
      },
    });
    expect(game.totals, {'vedo': 40, 'iman': -440});
    expect(game.rounds.map((round) => round['iman']), [35, -500, null, 20]);
    final ids = ['iman', 'vedo'];
    expect(bestRound(ids, game.rounds, game.joins)!.score, 10);
    final worst = worstRound(ids, game.rounds, game.joins)!;
    expect((worst.score, worst.ids.join(), worst.round), (20, 'iman', 4));
    expect(mostRummies([game]), isNull);
  });

  testWidgets('Rounds before joining are blank through resume and history', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'rummy_players': jsonEncode([
        for (final player in [vedo, said, iman]) player.toJson(),
      ]),
      'rummy_game_state': jsonEncode({
        'selectedPlayerIds': ['vedo', 'said'],
        'rounds': [
          {'vedo': 10, 'said': 10},
        ],
      }),
    });
    // First use of the queue: it must belong to the test's own clock.
    await PlayerService().savePlayers(await PlayerService().loadPlayers());
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> confirm(String text) =>
        tap(find.widgetWithText(ElevatedButton, text));
    Future<void> flush() async => tester.runAsync(() => LocalWrites.flush());
    Future<GameState> saved() async {
      await flush();
      return (await GameStateService().loadGameState())!;
    }

    Future<void> resume() async {
      await flush();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await show(tester, const MainMenuScreen());
      await tap(key('menu-play'));
      expect(find.byType(PhaseTwoTrackingScreen), findsOneWidget);
    }

    Future<void> addIman([String? points]) async {
      await tap(key('players'));
      await confirm('Add player');
      await tap(key('add-iman'));
      if (points != null) {
        await tester.enterText(key('start-points'), points);
      }
      await confirm('Add player');
    }

    // Blank, and not open to correction: they never played it.
    Future<void> blank() async {
      expect(
        find.descendant(of: key('cell-0-iman'), matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(inside('cell-0-iman', ''), findsOneWidget);
      await tap(key('cell-0-iman'));
      expect(key('score-display'), findsNothing);
      expect(key('key-5'), findsNothing);
    }

    await resume();
    await addIman();
    await blank();
    expect(inside('total-iman', '0'), findsOneWidget);
    expect((await saved()).rounds.single, {'vedo': 10, 'said': 10});
    await resume();
    await blank();

    // Round 2: everyone scores 10.
    await tap(key('write-round'));
    for (var i = 0; i < 3; i++) {
      await tap(key('key-1'));
      await tap(key('key-0'));
      await tap(key('pad-next'));
    }
    expect(inside('cell-1-iman', '10'), findsOneWidget);

    // Every played score can still be corrected, the joiner's too.
    Future<void> correct(String cell, String was, List<String> keys) async {
      await tap(key(cell));
      expect(tester.widget<Text>(key('entry-summary')).data, 'Was $was');
      for (final name in keys) {
        await tap(key('key-$name'));
      }
      await tap(key('pad-next'));
      expect(key('score-display'), findsNothing);
    }

    await correct('cell-0-vedo', '10', ['3', '5']);
    await correct('cell-1-iman', '10', ['7']);
    expect(inside('total-vedo', '45'), findsOneWidget);
    expect(inside('total-iman', '7'), findsOneWidget);
    await blank();
    await resume();
    expect(inside('cell-0-vedo', '35'), findsOneWidget);
    expect(inside('cell-1-iman', '7'), findsOneWidget);
    expect(inside('total-iman', '7'), findsOneWidget);
    await correct('cell-0-vedo', '35', ['1', '0']);

    // Removed and added again, Iman starts over: round 2 is no longer theirs.
    await tap(key('players'));
    await tap(key('remove-iman'));
    await confirm('Remove');
    await addIman();
    expect(inside('cell-1-iman', ''), findsOneWidget);
    expect(inside('total-iman', '0'), findsOneWidget);
    expect((await saved()).rounds.last, {'vedo': 10, 'said': 10});

    // Starting points still count, show, and add up with a corrected score.
    await tap(key('players'));
    await tap(key('remove-iman'));
    await confirm('Remove');
    await addIman('25');
    expect(inside('start-iman', '25'), findsOneWidget);
    expect(inside('total-iman', '25'), findsOneWidget);
    await tap(key('write-round'));
    for (var i = 0; i < 3; i++) {
      await tap(key('key-5'));
      await tap(key('pad-next'));
    }
    await correct('cell-2-iman', '5', ['8']);
    await resume();
    expect(inside('start-iman', '25'), findsOneWidget);
    expect(inside('cell-1-iman', ''), findsOneWidget);
    expect(inside('total-iman', '33'), findsOneWidget);

    // A game saved by 3.5.0, with its backfilled zero.
    await flush();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await GameStateService().saveGameState(
      GameState(
        selectedPlayerIds: ['vedo', 'said', 'iman'],
        rounds: [
          {'vedo': 10, 'said': 10, 'iman': 0},
          {'vedo': 10, 'said': 10, 'iman': 10},
        ],
        joins: const {'iman': (points: 0, after: 1)},
      ),
    );
    await resume();
    await blank();
    expect(inside('total-iman', '10'), findsOneWidget);
    expect((await saved()).rounds.first, {'vedo': 10, 'said': 10});

    // Everything played was a 10; a counted zero would be Iman's alone.
    void analytics() {
      for (final moment in ['win_best', 'win_worst']) {
        expect(inside(moment, '10'), findsOneWidget);
        expect(inside(moment, 'Iman, Vedo and Said'), findsOneWidget);
      }
    }

    await tap(key('finish'));
    await confirm('Finish game');
    expect(find.text('with 10 points'), findsOneWidget);
    await tap(key('analytics'));
    analytics();

    await flush();
    final games = await GameHistoryService().loadGames();
    final game = games.single;
    expect(game.rounds.first.containsKey('iman'), isFalse);
    expect(game.totals, {'iman': 10, 'vedo': 20, 'said': 20});
    final stored = jsonDecode(
      (await SharedPreferences.getInstance()).getString('rummy_game_history')!,
    );
    expect(stored.single['rounds'].first, {'vedo': 10, 'said': 10});

    await show(tester, PastGameScreen(game: game));
    expect(inside('cell-0-iman', ''), findsOneWidget);
    expect(inside('cell-1-iman', '10'), findsOneWidget);
    expect(inside('total-iman', '10'), findsOneWidget);
    await tap(key('analytics'));
    analytics();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await flush();
  });
}
