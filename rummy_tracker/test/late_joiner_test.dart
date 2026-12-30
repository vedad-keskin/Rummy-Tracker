import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/game_moments.dart';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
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
final iman = Player(id: 'iman', name: 'Iman');
final nido = Player(id: 'nido', name: 'Nido');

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

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  test('Games saved before starting points existed still load', () {
    final state = GameState.fromJson({
      'selectedPlayerIds': ['vedo', 'iman'],
      'rounds': [
        {'vedo': -40, 'iman': 10},
      ],
    });
    expect(state.joins, isEmpty);
    expect(state.hasGameInProgress, isTrue);

    final game = PlayedGame.fromJson({
      'finishedAt': 0,
      'players': [vedo.toJson(), iman.toJson()],
      'rounds': [
        {'vedo': -40, 'iman': 10},
      ],
    });
    expect(game.joins, isEmpty);
    expect(game.totals, {'vedo': -40, 'iman': 10});
  });

  test('Nobody takes the lead before they joined', () {
    const rounds = [
      {'vedo': -40, 'nido': 0},
      {'vedo': -40, 'nido': 0},
      {'vedo': 50, 'nido': -40},
    ];
    final lead = tookTheLead(
      ['nido', 'vedo'],
      rounds,
      const {'nido': (points: -90, after: 2)},
    )!;
    expect((lead.ids.join(), lead.round), ('nido', 3));
    // Everyone from the first rounds has left.
    final late = tookTheLead(
      ['nido', 'vedo'],
      rounds,
      const {'nido': (points: 0, after: 2), 'vedo': (points: 0, after: 1)},
    )!;
    expect((late.ids.join(), late.round), ('nido', 3));
  });

  // One test for everything that saves: LocalWrites is a static queue.
  testWidgets('Starting points count from joining to past games', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    // Saved by an older version, without joins.
    SharedPreferences.setMockInitialValues({
      'rummy_players': jsonEncode([
        for (final player in [vedo, iman, nido]) player.toJson(),
      ]),
      'rummy_game_state': jsonEncode({
        'selectedPlayerIds': ['vedo', 'iman'],
        'rounds': [
          {'vedo': -40, 'iman': 10},
          {'vedo': -40, 'iman': 10},
        ],
      }),
    });
    // First use of the queue: it must belong to the test's own clock.
    await PlayerService().savePlayers(await PlayerService().loadPlayers());
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> type(String text) async {
      await tester.enterText(key('start-points'), text);
      await tester.pumpAndSettle();
    }

    Future<void> confirm(String text) =>
        tap(find.widgetWithText(ElevatedButton, text));
    Future<void> flush() async => tester.runAsync(() => LocalWrites.flush());
    Future<GameState> saved() async {
      await flush();
      return (await GameStateService().loadGameState())!;
    }

    // Closes the app and continues the game from the menu.
    Future<void> resume(int round) async {
      await flush();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await show(tester, const MainMenuScreen());
      expect(find.text('Continue\nround $round'), findsOneWidget);
      await tap(key('menu-play'));
      expect(find.byType(PhaseTwoTrackingScreen), findsOneWidget);
    }

    await resume(3);
    expect(key('start-label'), findsNothing);

    // An existing player: wrong points are refused, Back adds nobody.
    await tap(key('players'));
    await confirm('Add player');
    await tap(key('add-nido'));
    expect(find.text('Starting points for Nido'), findsOneWidget);
    expect(
      find.text('The lowest total leads. Totals now go from −80 to 20.'),
      findsOneWidget,
    );
    for (final wrong in ['-', '1.5', '2147483648']) {
      await type(wrong);
      await confirm('Add player');
      expect(
        find.text('Enter a whole number from -2147483648 to 2147483647.'),
        findsOneWidget,
        reason: wrong,
      );
    }
    await tap(find.text('Back'));
    expect(key('add-nido'), findsOneWidget);
    expect((await saved()).selectedPlayerIds, ['vedo', 'iman']);

    // The score of a Rummy, to be sure that it never counts as one.
    await tap(key('add-nido'));
    await type('500');
    await tap(key('start-sign'));
    await tap(key('start-sign'));
    await tap(key('start-sign'));
    await confirm('Add player');
    void nidoStarted() {
      expect(inside('start-nido', '−500'), findsOneWidget);
      expect(inside('total-nido', '−500'), findsOneWidget);
      expect(inside('cell-0-nido', '0'), findsOneWidget);
      expect(key('start-vedo'), findsNothing);
      expect(tester.widget<Text>(key('rank-nido')).data, '1st');
      expect(tester.widget<Text>(key('rank-vedo')).data, '2nd');
    }

    nidoStarted();
    expect((await saved()).joins, {'nido': (points: -500, after: 2)});
    await resume(3);
    nidoStarted();

    // Someone new, while a round is written. Backing out creates nobody.
    await tap(key('write-round'));
    await tap(key('preset--40'));
    await tap(key('players'));
    await confirm('Add player');
    await tester.enterText(find.byType(TextField), 'Amar');
    await tap(find.widgetWithText(ElevatedButton, 'Add'));
    await tap(find.widgetWithText(TextButton, 'Back'));
    expect(await PlayerService().loadPlayers(), hasLength(3));
    await tap(find.widgetWithText(ElevatedButton, 'Add'));
    await type('35');
    await confirm('Add player');
    final amar = (await PlayerService().loadPlayers()).last;
    expect(amar.name, 'Amar');
    expect(inside('total-${amar.id}', '35'), findsOneWidget);

    // Halfway through the round, the points survive again.
    await resume(3);
    expect(inside('start-${amar.id}', '35'), findsOneWidget);
    expect(inside('total-vedo', '−120'), findsOneWidget);
    await tap(key('pad-next'));
    await tap(key('pad-next'));
    await tap(key('key-5'));
    await tap(key('pad-next'));
    await tap(key('key-7'));
    expect(tester.widget<Text>(key('entry-summary')).data, 'Total 35 → 42');
    await tap(key('pad-next'));
    expect(find.text('Round 4'), findsOneWidget);
    expect((await saved()).rounds, hasLength(3));

    // Removing a joiner takes their points along; 0 leaves no start behind.
    await tap(key('players'));
    await tap(key('remove-${amar.id}'));
    await confirm('Remove');
    expect(key('start-${amar.id}'), findsNothing);
    await tap(key('players'));
    await confirm('Add player');
    await tap(key('add-${amar.id}'));
    await confirm('Add player');
    expect(key('start-${amar.id}'), findsNothing);
    expect(inside('total-${amar.id}', '0'), findsOneWidget);
    expect((await saved()).joins, {
      'nido': (points: -500, after: 2),
      amar.id: (points: 0, after: 3),
    });

    // The results and their analytics.
    await tap(key('finish'));
    await confirm('Finish game');
    expect(find.byType(PhaseThreeWinScreen), findsOneWidget);
    expect(find.text('Nido wins'), findsOneWidget);
    expect(find.text('with −495 points'), findsOneWidget);
    void analytics() {
      expect(inside('win_lead', 'Round 3'), findsOneWidget);
      expect(inside('win_margin', '375'), findsOneWidget);
      // The best round is a played one.
      expect(inside('win_best', '−40'), findsOneWidget);
    }

    await tap(key('analytics'));
    analytics();

    // The past game keeps it all, and records see only played rounds.
    await flush();
    final games = await GameHistoryService().loadGames();
    final game = games.single;
    expect(game.totals, {'nido': -495, 'vedo': -120, amar.id: 0, 'iman': 20});
    expect(game.wonBy('nido'), isTrue);
    expect(game.joins['nido'], (points: -500, after: 2));
    expect(mostRummies(games), isNull);
    expect(longestGame(games), 3);
    expect(lowestTotal(games)!.value, -495);
    await show(tester, PastGameScreen(game: game));
    expect(inside('start-nido', '−500'), findsOneWidget);
    expect(inside('total-nido', '−495'), findsOneWidget);
    await tap(key('analytics'));
    analytics();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await flush();
  });

  testWidgets('Starting points fit every screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const joins = <String, LateJoin>{
      'nido': (points: -2147483648, after: 12),
      'long': (points: 120, after: 0),
    };
    final players = [
      vedo,
      iman,
      nido,
      Player(id: 'long', name: 'Alexandria Montgomery'),
    ];
    final rounds = [
      for (var i = 0; i < 12; i++) {'vedo': -40, 'iman': i, 'long': 5},
    ];
    for (final (size, textScale, language) in [
      (const Size(320, 568), 1.0, 'en'),
      (const Size(320, 568), 2.0, 'bs'),
      (const Size(640, 360), 1.0, 'bs'),
      (const Size(844, 390), 2.0, 'en'),
      (const Size(390, 844), 1.0, 'bs'),
      (const Size(768, 1024), 1.0, 'en'),
    ]) {
      final reason = '$size, text $textScale, $language';
      SharedPreferences.setMockInitialValues({
        'app_language': language,
        'rummy_players': jsonEncode([
          for (final player in [...players, Player(id: 'said', name: 'Said')])
            player.toJson(),
        ]),
      });
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await show(
        tester,
        PhaseTwoTrackingScreen(
          selectedPlayers: players,
          savedState: GameState(
            selectedPlayerIds: [for (final player in players) player.id],
            rounds: rounds,
            joins: joins,
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      // The latest round is in view; the start line is above the first one.
      expect(key('round-12').hitTestable(), findsOneWidget, reason: reason);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
      await tester.pumpAndSettle();
      expect(key('start-long').hitTestable(), findsOneWidget, reason: reason);
      expect(
        tester.getRect(key('start-label')).bottom,
        lessThan(tester.getRect(key('round-1')).top),
        reason: reason,
      );
      // Writing a round brings its own line back, not the one before it.
      // In landscape that stops a line short, with or without a start line.
      if (size.width > size.height) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -5000),
        );
        await tester.pumpAndSettle();
      }
      await tester.tap(key('write-round'));
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byType(CustomScrollView));
      final cell = tester.getRect(key('cell-12-vedo'));
      expect(
        cell.bottom,
        lessThanOrEqualTo(sheet.bottom + 0.5),
        reason: reason,
      );
      // The smallest screen with huge text shows less than one line.
      if (cell.height <= sheet.height) {
        expect(cell.top, greaterThanOrEqualTo(sheet.top - 0.5), reason: reason);
      }

      await tester.tap(key('players'));
      await tester.pumpAndSettle();
      final add = find.widgetWithText(
        ElevatedButton,
        language == 'en' ? 'Add player' : 'Dodaj igrača',
      );
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(key('add-said'));
      await tester.pumpAndSettle();
      // With the keyboard up and the longest message.
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
      await tester.enterText(key('start-points'), '99999999999');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('-2147483648'),
        findsOneWidget,
        reason: reason,
      );
      expect(tester.takeException(), isNull, reason: reason);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
