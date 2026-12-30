import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/game_flow/score_validation.dart';
import 'package:rummy_tracker/game_flow/tracking/score_pad.dart';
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

  test('Keypad edits build signed whole numbers', () {
    String type(List<String> keys, {String from = '0', bool fresh = true}) {
      var text = from;
      for (final key in keys) {
        text = applyPadKey(text, key, fresh: fresh);
        fresh = false;
      }
      return text;
    }

    expect(type(['4', '0']), '40');
    expect(type(['sign', '4', '0']), '-40');
    expect(type(['4', '0', 'sign']), '-40');
    expect(type(['sign'], from: '-40', fresh: false), '40');
    // A preset or a new player starts fresh: the next digit replaces it.
    expect(type(['7'], from: '-140'), '7');
    expect(type(['7'], from: '-140', fresh: false), '-1407');
    expect(type(['back'], from: '-140', fresh: false), '-14');
    expect(type(['back', 'back'], from: '-4', fresh: false), '0');
    expect(type(['back'], from: '-4', fresh: false), '-');
    expect(type(['clear'], from: '-140', fresh: false), '0');
    expect(type(['0', '0', '5']), '5');
    // Ten digits reach past the int32 range so the range error can show.
    expect(type('99999999999'.split('')), '9999999999');
    expect(parseScore(type('2147483648'.split(''))), isNull);
    expect(type(['3'], from: '1.5', fresh: false), '153');
  });

  test('Sheet scores use a true minus and shorten only huge numbers', () {
    expect(sheetScore(200), '200');
    expect(sheetScore(-40), '−40');
    expect(compactScore(-500), '−500');
    expect(compactScore(12345), '12.3K');
    expect(compactScore(999999), '999.9K');
    expect(compactScore(-2147483648), '−2.1B');
    expect(compactScore(4294967296000), '4.2T');
  });

  testWidgets('Live standings, resume, cancellation and shared career awards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final ana = Player(id: 'ana', name: 'QA_Ana', wins: 4);
    final vedo = Player(id: 'vedo', name: 'Vedo');
    final ben = Player(id: 'ben', name: 'QA_Ben', wins: 2);
    final service = PlayerService();
    final games = GameStateService();
    await service.savePlayers([vedo, ana, ben]);
    const rangeError = 'Enter a whole number from -2147483648 to 2147483647.';

    // Scores are shown with a true minus sign; the checks use a plain one.
    String plain(String? text) => text!.replaceFirst('−', '-');
    Finder cell(int round, String id) =>
        find.byKey(ValueKey('cell-${round - 1}-$id'));
    String score(int round, String id) => plain(
      tester
          .widget<Text>(
            find.descendant(of: cell(round, id), matching: find.byType(Text)),
          )
          .data,
    );
    void rank(String id, int place) => expect(
      tester.widget<Text>(find.byKey(ValueKey('rank-$id'))).data,
      ['1st', '2nd', '3rd'][place - 1],
    );
    void total(String id, String text) => expect(
      plain(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(ValueKey('total-$id')),
                matching: find.byType(Text),
              ),
            )
            .data,
      ),
      text,
    );
    String shown() => plain(
      tester.widget<Text>(find.byKey(const ValueKey('score-display'))).data,
    );
    void nextSays(String text) => expect(
      find.descendant(
        of: find.byKey(const ValueKey('pad-next')),
        matching: find.text(text),
      ),
      findsOneWidget,
    );
    Future<void> flush() async => tester.runAsync(() => LocalWrites.flush());
    Future<void> close() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await flush();
    }

    Future<void> open(List<Player> players, GameState state) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => BackgroundService()),
          ],
          child: MaterialApp(
            home: PhaseTwoTrackingScreen(
              selectedPlayers: players,
              savedState: state,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> key(String name) async {
      await tester.tap(find.byKey(ValueKey('key-$name')));
      await tester.pumpAndSettle();
    }

    // Clears, then types [score] on the keypad: '-' presses the sign key.
    Future<void> enter(String score) async {
      await tester.longPress(find.byKey(const ValueKey('key-back')));
      await tester.pumpAndSettle();
      for (final char in score.split('')) {
        await key(char == '-' ? 'sign' : char);
      }
    }

    Future<void> tapOn(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> tap(String key) => tapOn(find.byKey(ValueKey(key)));
    Future<void> next() => tap('pad-next');
    Future<void> confirm(String text) =>
        tapOn(find.widgetWithText(ElevatedButton, text));

    await open(
      [ana, vedo, ben],
      GameState(
        selectedPlayerIds: ['ana', 'vedo', 'ben'],
        rounds: [
          {'ana': -40, 'vedo': 0, 'ben': 200},
        ],
      ),
    );
    expect(find.text('Round 2'), findsOneWidget);

    // Tapping a past score corrects it in place.
    await tapOn(cell(1, 'ana'));
    expect(find.text('Round 1'), findsOneWidget);
    await enter('2147483648');
    await next();
    expect(shown(), '2147483648');
    expect(find.text(rangeError), findsOneWidget);
    await tap('pad-back');
    expect(score(1, 'ana'), '-40');
    total('ana', '-40');
    await tapOn(cell(1, 'ana'));
    await tap('preset--140');
    // The total follows along while typing, but is saved only on Save.
    total('ana', '-140');
    await flush();
    expect((await games.loadGameState())!.rounds.single['ana'], -40);
    await next();
    expect(score(1, 'ana'), '-140');
    total('ana', '-140');
    await flush();
    expect((await games.loadGameState())!.rounds.single['ana'], -140);
    await tapOn(cell(1, 'ana'));
    await enter('-40');
    // System back closes the correction without saving it or leaving.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(score(1, 'ana'), '-140');
    await tapOn(cell(1, 'ana'));
    await enter('-40');
    await next();
    expect(score(1, 'ana'), '-40');

    await tap('write-line');
    expect(find.byKey(const ValueKey('write-round')), findsNothing);
    expect(shown(), '');
    for (final invalid in ['2147483648', '-']) {
      await enter(invalid);
      await next();
      expect(shown(), invalid);
      expect(find.text(rangeError), findsOneWidget);
      total('ana', '-40');
      await tapOn(cell(2, 'ben'));
      await next();
      // The blocked round returns to the invalid entry.
      expect(shown(), invalid);
      if (invalid == '2147483648') {
        await flush();
        final invalidDraft = (await games.loadGameState())!;
        await close();
        await open([ben, vedo, ana], invalidDraft);
        expect(shown(), invalid);
        await next();
        expect(shown(), invalid);
        expect(find.text(rangeError), findsOneWidget);
      }
    }
    await enter('-40');
    final columns = {
      for (final id in ['ana', 'vedo', 'ben'])
        id: tester.getRect(cell(1, id)).left,
    };
    await next();
    await enter('-140');
    rank('vedo', 1);
    rank('ana', 2);
    // Places change; columns never move.
    for (final entry in columns.entries) {
      expect(tester.getRect(cell(1, entry.key)).left, entry.value);
    }
    await tap('preset--40');
    rank('ana', 1);
    await tap('preset--140');
    rank('vedo', 1);
    await enter('0');
    rank('ana', 1);
    await enter('-80');
    rank('ana', 1);
    rank('vedo', 1);
    await enter('-140');
    total('vedo', '-140');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry-summary'))).data,
      'Total 0 → −140',
    );
    await flush();
    final partial = (await games.loadGameState())!;
    expect(partial.roundEntryPlayerIds, ['ana', 'vedo', 'ben']);
    expect(partial.selectedPlayerIds[partial.currentPlayerIndex], 'vedo');
    await close();

    // Roster order differs from the saved session order after mid-game additions.
    await open([ben, vedo, ana], partial);
    rank('vedo', 1);
    expect(shown(), '-140');
    await tap('pad-back');
    expect(shown(), '-40');
    await next();
    await next();
    expect(shown(), '');
    nextSays('Save round');
    // A past score can be corrected mid-round without losing the draft.
    await tapOn(cell(1, 'ben'));
    await enter('100');
    await next();
    expect(score(1, 'ben'), '100');
    expect(score(2, 'vedo'), '-140');
    await enter('200');
    await next();
    rank('vedo', 1);
    rank('ana', 2);
    expect(find.text('Round 3'), findsOneWidget);
    await flush();
    final completed = (await games.loadGameState())!;
    expect(completed.rounds.last, {'ana': -40, 'vedo': -140, 'ben': 200});
    expect(completed.roundEntryPlayerIds, isEmpty);
    await tap('write-round');
    await enter('500');
    rank('ana', 3);
    total('ana', '420');
    // Closing asks before throwing typed scores away.
    await tap('close');
    await tapOn(find.widgetWithText(TextButton, 'Keep writing'));
    expect(shown(), '500');
    await tap('close');
    await confirm('Discard round');
    total('ana', '-80');
    rank('vedo', 1);
    await tap('write-round');
    await tap('close');
    expect(find.byKey(const ValueKey('write-round')), findsOneWidget);
    await close();

    // A legacy partial save reconstructs entry order from completed scores.
    final legacy = partial.toJson()..remove('roundEntryPlayerIds');
    await open([ben, ana, vedo], GameState.fromJson(legacy));
    await next();
    nextSays('Save round');
    await close();

    // Drafts saved by older versions may hold text the keypad cannot type.
    await open(
      [ana, ben],
      GameState(
        selectedPlayerIds: ['ana', 'ben'],
        rounds: [],
        scoreControllers: {'ana': '999999999999999999999999999', 'ben': '0'},
        isInputExpanded: true,
        roundEntryPlayerIds: ['ana', 'ben'],
      ),
    );
    expect(shown(), '999999999999999999999999999');
    await next();
    expect(find.text(rangeError), findsOneWidget);
    expect(shown(), '999999999999999999999999999');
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
    rank('vedo', 1);
    await next();
    nextSays('Save round');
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
    await tap('write-round');
    await next();
    nextSays('Save round');
    await tap('players');
    expect(find.text('Remove'), findsNothing);
    await confirm('Add player');
    await tap('add-vedo');
    await confirm('Add player');
    nextSays('Vedo');
    await enter('-140');
    await tap('players');
    await tap('remove-ana');
    await confirm('Remove');
    expect(cell(1, 'ana'), findsNothing);
    expect(shown(), '-140');
    await next();
    nextSays('Save round');
    await enter('-40');
    await next();
    await flush();
    expect((await games.loadGameState())!.rounds.last, {
      'ben': -140,
      'vedo': -40,
    });
    // Two players remain: nobody can be removed.
    await tap('players');
    expect(
      find.text(
        'A game needs at least 2 players, so nobody can be removed now.',
      ),
      findsOneWidget,
    );
    expect(find.text('Remove'), findsNothing);
    await tapOn(find.text('Done'));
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
    await tap('write-round');
    await next();
    await enter('-140');
    await tap('players');
    await tap('remove-vedo');
    await confirm('Remove');
    nextSays('Save round');
    expect(shown(), '');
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
        rank(p.id, scoreRank(scores, totals[p.id]!));
      }
      await tap('finish');
      await tapOn(find.widgetWithText(TextButton, 'Keep playing'));
      expect(
        (await service.loadPlayers()).map((p) => p.wins),
        players.map((p) => p.wins),
      );
      await tap('finish');
      final finish = find.widgetWithText(ElevatedButton, 'Finish game');
      await tester.tap(finish);
      await tester.tap(finish, warnIfMissed: false);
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
      // The winners are on the card, everyone else below it.
      final headline = find.byKey(const ValueKey('win-headline'));
      for (final player in players) {
        final place = scoreRank(scores, totals[player.id]!);
        final result = find.byKey(ValueKey('result-${player.id}'));
        expect(
          tester.widget<Text>(headline).data!.contains(player.name),
          place == 1,
        );
        expect(
          find.descendant(
            of: result,
            matching: find.text(['1st', '2nd', '3rd'][place - 1]),
          ),
          place == 1 ? findsNothing : findsOneWidget,
        );
      }
      final language = tester
          .element(find.byType(PhaseThreeWinScreen))
          .read<LanguageService>();
      await language.setLanguage('bs');
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(headline).data,
        endsWith(
          scores.where((s) => scoreRank(scores, s) == 1).length == 1
              ? ' pobjeđuje'
              : ' pobjeđuju',
        ),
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
        final headline = tester
            .widget<Text>(find.byKey(const ValueKey('win-headline')))
            .data!;
        for (final entry in rankings) {
          expect(headline, contains(entry.key.name));
        }
        expect(headline, endsWith(language == 'en' ? ' win' : ' pobjeđuju'));
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
