import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/game_flow/score_validation.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Scores reject malformed input and guard score and total boundaries',
    () {
      for (final input in [
        '',
        '-',
        '1.5',
        '0x10',
        '2147483648',
        '-2147483649',
        '999999999999999999999999999',
      ]) {
        expect(parseScore(input), isNull);
        expect(scoreError(input, []), 'invalid_score');
      }
      expect(parseScore('2147483647'), 2147483647);
      expect(parseScore('-2147483648'), -2147483648);
      expect(parseScore(' +0 '), 0);
      expect(scoreError('1', [9223372036854775807]), 'score_total_overflow');
      expect(scoreError('-1', [-9223372036854775808]), 'score_total_overflow');
      expect(scoreError('0', [9223372036854775807]), isNull);
      expect(scoreError('1', [-9223372036854775808]), isNull);
    },
  );
  test(
    'Ranks share places for every equal score, including positive totals',
    () {
      for (final scores in [
        [-40, -40, 0],
        [0, 0, 0],
        [7, 7, 7],
        [-40, 0, 0],
        [5, 5, 9],
      ]) {
        final sorted = [...scores]..sort();
        for (final score in scores) {
          expect(scoreRank(scores, score), sorted.indexOf(score) + 1);
        }
      }
      final legacy = GameState.fromJson({
        'selectedPlayerIds': ['ana', 'ben'],
      });
      expect(legacy.roundEntryPlayerIds, isEmpty);
    },
  );

  testWidgets('Live standings, resume, cancellation and shared career awards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final ana = Player(id: 'ana', name: 'QA_Ana', wins: 4);
    final vedo = Player(id: 'vedo', name: 'Vedo');
    final ben = Player(id: 'ben', name: 'QA_Ben', wins: 2);
    final service = PlayerService();
    final games = GameStateService();
    await service.savePlayers([vedo, ana, ben]);

    Finder button(String text) => find.widgetWithText(ElevatedButton, text);
    Finder row(String id) => find.byKey(ValueKey('player-$id'));
    void rank(String id, String text) {
      expect(
        find.descendant(of: row(id), matching: find.text(text)),
        findsOneWidget,
      );
    }

    void aligned(String id) {
      expect(
        tester.getTopLeft(row(id)).dy,
        tester.getTopLeft(find.byKey(ValueKey('scores-$id'))).dy,
      );
    }

    Future<void> flush() async => tester.runAsync(() => LocalWrites.flush());
    Future<void> close() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await flush();
    }

    Future<void> open(
      List<Player> players,
      GameState state, {
      double scale = 0.7,
    }) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => BackgroundService()),
          ],
          child: MaterialApp(
            // Ahem is wider than Android's monospace font in the fixed score cells.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: PhaseTwoTrackingScreen(
              selectedPlayers: players,
              savedState: state,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> enter(String score) async {
      await tester.enterText(find.byType(TextField), score);
      await tester.pumpAndSettle();
    }

    Future<void> tap(String text) async {
      await tester.tap(button(text));
      await tester.pumpAndSettle();
    }

    await open(
      [ana, vedo, ben],
      GameState(
        selectedPlayerIds: ['ana', 'vedo', 'ben'],
        rounds: [
          {'ana': -40, 'vedo': 0, 'ben': 200},
        ],
      ),
    );
    final oldScore = find.descendant(
      of: find.byKey(const ValueKey('scores-ana')),
      matching: find.text('-40'),
    );
    final hold = await tester.startGesture(tester.getCenter(oldScore));
    await tester.pump(const Duration(seconds: 3));
    await hold.up();
    await tester.pumpAndSettle();
    await enter('999999999999999999999999999');
    await tap('SAVE');
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '999999999999999999999999999',
    );
    await tester.tap(find.widgetWithText(TextButton, 'CANCEL'));
    await tester.pumpAndSettle();
    await tap('ADD ROUND');
    for (final invalid in [
      '999999999999999999999999999',
      '2147483648',
      '-',
      '',
    ]) {
      await enter(invalid);
      await tap('ADD POINT');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        invalid,
      );
      expect(
        find.text('Enter a whole number from -2147483648 to 2147483647.'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row('ana'), matching: find.text('-40 p')),
        findsOneWidget,
      );
      await tester.tap(row('ben'));
      await tester.pumpAndSettle();
      await tap('COMPLETE');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        invalid,
      );
      if (invalid == '999999999999999999999999999') {
        await flush();
        final invalidDraft = (await games.loadGameState())!;
        await close();
        await open([ben, vedo, ana], invalidDraft);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          invalid,
        );
        await tap('ADD POINT');
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          invalid,
        );
      }
    }
    await enter('-40');
    await tap('ADD POINT');
    await enter('-140');
    rank('vedo', '1ST');
    rank('ana', '2ND');
    expect(
      tester.getTopLeft(row('vedo')).dy,
      lessThan(tester.getTopLeft(row('ana')).dy),
    );
    aligned('ana');
    aligned('vedo');
    await tester.tap(find.byKey(const ValueKey('preset--40')));
    await tester.pumpAndSettle();
    rank('ana', '1ST');
    await tester.tap(find.byKey(const ValueKey('preset--140')));
    await tester.pumpAndSettle();
    rank('vedo', '1ST');
    await enter('0');
    rank('ana', '1ST');
    await enter('-80');
    rank('ana', '1ST');
    rank('vedo', '1ST');
    await enter('-140');
    expect(
      find.descendant(of: row('vedo'), matching: find.text('-140 p')),
      findsOneWidget,
    );
    await flush();
    final partial = (await games.loadGameState())!;
    expect(partial.roundEntryPlayerIds, ['ana', 'vedo', 'ben']);
    expect(partial.selectedPlayerIds[partial.currentPlayerIndex], 'vedo');
    await close();

    // Roster order differs from the saved session order after mid-game additions.
    await open([ben, vedo, ana], partial);
    rank('vedo', '1ST');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '-140',
    );
    await tap('ADD POINT');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '0',
    );
    expect(button('COMPLETE'), findsOneWidget);
    await enter('200');
    await tap('COMPLETE');
    rank('vedo', '1ST');
    rank('ana', '2ND');
    await flush();
    final completed = (await games.loadGameState())!;
    expect(completed.rounds.last, {'ana': -40, 'vedo': -140, 'ben': 200});
    expect(completed.roundEntryPlayerIds, isEmpty);
    await tap('ADD ROUND');
    await enter('500');
    rank('ana', '1ST');
    await tester.tap(find.byKey(const ValueKey('cancel-round')));
    await tester.pumpAndSettle();
    rank('vedo', '1ST');
    await close();

    // A legacy partial save reconstructs entry order from completed scores.
    final legacy = partial.toJson()..remove('roundEntryPlayerIds');
    await open([ben, ana, vedo], GameState.fromJson(legacy));
    await tap('ADD POINT');
    expect(button('COMPLETE'), findsOneWidget);
    await close();

    // First-round resume also sorts provisional totals before any completed round.
    await open(
      [ben, ana, vedo],
      GameState(
        selectedPlayerIds: ['ana', 'vedo', 'ben'],
        rounds: [],
        currentRound: {'ana': -40, 'vedo': -140, 'ben': 0},
        scoreControllers: {'ana': '-40', 'vedo': '-140', 'ben': '0'},
        currentPlayerIndex: 1,
        isInputExpanded: true,
        roundEntryPlayerIds: ['ana', 'vedo', 'ben'],
      ),
    );
    rank('vedo', '1ST');
    await tap('ADD POINT');
    expect(button('COMPLETE'), findsOneWidget);
    await close();

    // Adding a player appends to entry order; removing an earlier player keeps
    // the current input attached to its player rather than its old list index.
    await open(
      [ana, ben],
      GameState(
        selectedPlayerIds: ['ana', 'ben'],
        rounds: [
          {'ana': -40, 'ben': 200},
        ],
      ),
    );
    await tap('ADD ROUND');
    await tap('ADD POINT');
    expect(button('COMPLETE'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.person_add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vedo'));
    await tester.pumpAndSettle();
    expect(button('ADD POINT'), findsOneWidget);
    await enter('-140');
    await tester.tap(
      find.descendant(
        of: row('ana'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tap('REMOVE');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '-140',
    );
    await tap('ADD POINT');
    expect(button('COMPLETE'), findsOneWidget);
    await enter('-40');
    await tap('COMPLETE');
    await flush();
    expect((await games.loadGameState())!.rounds.last, {
      'ben': -140,
      'vedo': -40,
    });
    await close();

    // Removing the current player advances to the next remaining entry.
    await open(
      [ana, vedo, ben],
      GameState(
        selectedPlayerIds: ['ana', 'vedo', 'ben'],
        rounds: [
          {'ana': -40, 'vedo': 0, 'ben': 200},
        ],
      ),
    );
    await tap('ADD ROUND');
    await tap('ADD POINT');
    await enter('-140');
    await tester.tap(
      find.descendant(
        of: row('vedo'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tap('REMOVE');
    expect(button('COMPLETE'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '0',
    );
    await close();

    for (final scores in [
      [-40, -40, 0],
      [0, 0, 0],
      [7, 7, 7],
      [-40, 0, 0],
      [5, 5, 9],
    ]) {
      final players = [ben, ana, vedo];
      await service.savePlayers(players);
      final totals = {
        for (var i = 0; i < players.length; i++) players[i].id: scores[i],
      };
      await open(
        players,
        GameState(
          selectedPlayerIds: players.map((p) => p.id).toList(),
          rounds: [totals],
        ),
      );
      for (final p in players) {
        rank(p.id, switch (scoreRank(scores, totals[p.id]!)) {
          1 => '1ST',
          2 => '2ND',
          _ => '3RD',
        });
      }
      await tap('FINISH');
      await tester.tap(find.widgetWithText(TextButton, 'CANCEL'));
      await tester.pumpAndSettle();
      expect(
        (await service.loadPlayers()).map((p) => p.wins),
        players.map((p) => p.wins),
      );
      await tap('FINISH');
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: button('FINISH'),
      );
      await tester.tap(confirm);
      await tester.tap(confirm, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(PhaseThreeWinScreen), findsOneWidget);
      expect(find.byType(PhaseTwoTrackingScreen), findsNothing);
      await flush();
      expect(await games.loadGameState(), isNull);
      final expected = [
        for (var i = 0; i < players.length; i++)
          players[i].wins + (scoreRank(scores, scores[i]) == 1 ? 1 : 0),
      ];
      expect((await service.loadPlayers()).map((p) => p.wins), expected);
      for (final player in players) {
        final result = find.byKey(ValueKey('result-${player.id}'));
        expect(
          find.descendant(
            of: result,
            matching: find.text('#${scoreRank(scores, totals[player.id]!)}'),
          ),
          findsOneWidget,
        );
      }
      final language = tester
          .element(find.byType(PhaseThreeWinScreen))
          .read<LanguageService>();
      await language.setLanguage('bs');
      await tester.pumpAndSettle();
      expect(
        find.text(
          scores.where((s) => scoreRank(scores, s) == 1).length == 1
              ? 'POBJEDNIK'
              : 'POBJEDNICI',
        ),
        findsOneWidget,
      );
      expect((await service.loadPlayers()).map((p) => p.wins), expected);
      // Read the persisted roster independently, not just its cached Player objects.
      final prefs = await SharedPreferences.getInstance();
      final stored = (jsonDecode(prefs.getString('rummy_players')!) as List)
          .map((p) => p['wins']);
      expect(stored, expected);
      await close();
      await prefs.setString('app_language', 'en');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Several long winner names fit narrow screens and larger text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final rankings = [
      for (var i = 0; i < 3; i++)
        MapEntry(Player(id: '$i', name: 'Alexandria Montgomery $i'), -140),
    ];
    for (final language in ['en', 'bs']) {
      for (final width in [320.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        SharedPreferences.setMockInitialValues({'app_language': language});
        await tester.pumpWidget(
          MultiProvider(
            key: ValueKey('$language-$width'),
            providers: [
              ChangeNotifierProvider(create: (_) => LanguageService()),
              ChangeNotifierProvider(create: (_) => BackgroundService()),
            ],
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(1.25)),
                child: child!,
              ),
              home: PhaseThreeWinScreen(rankings: rankings),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(language == 'en' ? 'WINNERS' : 'POBJEDNICI'),
          findsOneWidget,
        );
        for (final entry in rankings) {
          expect(find.text(entry.key.name.toUpperCase()), findsNWidgets(2));
        }
        expect(find.text('#1'), findsNWidgets(3));
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
