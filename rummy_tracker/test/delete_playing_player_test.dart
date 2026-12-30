import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/players_section/players_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

// Own file: LocalWrites is a static queue, so it needs a fresh isolate.
void main() {
  testWidgets('Deleting someone from the unfinished game says what happens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'rummy_players': jsonEncode([
        for (final (id, name, wins) in [
          ('vedo', 'Vedo', 3),
          ('said', 'Said', 0),
          ('iman', 'Iman', 0),
          ('nido', 'Nido', 0),
          ('amar', 'Amar', 0),
        ])
          {'id': id, 'name': name, 'wins': wins},
      ]),
      'rummy_game_state': jsonEncode({
        'selectedPlayerIds': ['vedo', 'said', 'iman'],
        'rounds': [
          {'vedo': -40, 'said': 10, 'iman': 25},
        ],
      }),
    });
    // First use of the queue: it must belong to the test's own clock.
    await PlayerService().savePlayers(await PlayerService().loadPlayers());
    Future<void> start() async {
      await tester.runAsync(() => LocalWrites.flush());
      await tester.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => BackgroundService()),
          ],
          child: const MaterialApp(home: MainMenuScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> ask(String id) async {
      await tap(key('player-$id'));
      await tap(key('card-delete'));
    }

    Future<void> back() async {
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }

    Future<List<String>> roster() async => [
      for (final player in await PlayerService().loadPlayers()) player.id,
    ];

    await start();
    expect(find.text('Continue\nround 2'), findsOneWidget);
    await tap(key('menu-players'));
    expect(find.byType(PlayersScreen), findsOneWidget);

    // Not in the game: the message stays as it was.
    await ask('nido');
    expect(find.text('This cannot be undone.'), findsOneWidget);
    await tap(find.text('Delete player'));
    expect(await roster(), ['vedo', 'said', 'iman', 'amar']);

    // Two would remain: the game goes on without them. Keeping changes nothing.
    const leaves =
        'Iman is in your unfinished game and will be removed from it, '
        'with all their scores. This cannot be undone.';
    await ask('iman');
    expect(find.text(leaves), findsOneWidget);
    await tap(find.text('Keep player'));
    expect(await roster(), contains('iman'));
    // Two taps ask only once.
    final delete = tester.widget<ElevatedButton>(key('card-delete'));
    delete.onPressed!();
    delete.onPressed!();
    await tester.pumpAndSettle();
    expect(find.text(leaves), findsOneWidget);
    await tap(find.text('Delete player'));
    expect(await GameStateService().loadOpenGame(), isNotNull);
    await start();
    expect(find.text('Continue\nround 2'), findsOneWidget);
    await tap(key('menu-play'));
    expect(find.byType(PhaseTwoTrackingScreen), findsOneWidget);
    expect(key('total-said'), findsOneWidget);
    expect(key('total-iman'), findsNothing);
    await start();
    await tap(key('menu-players'));

    // One would remain: the game ends, once it is confirmed.
    await ask('vedo');
    expect(
      find.text(
        'Vedo is in your unfinished game. Fewer than 2 players would be '
        'left, so the game will end and its scores will be lost. '
        '3 wins on the ranking will be deleted too. This cannot be undone.',
      ),
      findsOneWidget,
    );
    await tap(find.text('Keep player'));
    expect(await GameStateService().loadGameState(), isNotNull);
    await tap(key('card-delete'));
    await tap(find.text('Delete player'));
    expect(await roster(), ['said', 'amar']);
    await tester.runAsync(() => LocalWrites.flush());
    expect(await GameStateService().loadGameState(), isNull);

    // Said was in that game, but it is over.
    await ask('said');
    expect(find.text('This cannot be undone.'), findsOneWidget);
    await tap(find.text('Keep player'));
    await back();
    expect(find.text('Play'), findsOneWidget);

    // The same in Bosnian.
    await GameStateService().saveGameState(
      GameState(
        selectedPlayerIds: ['said', 'amar'],
        rounds: [
          {'said': -40, 'amar': 10},
        ],
      ),
    );
    await (await SharedPreferences.getInstance()).setString(
      'app_language',
      'bs',
    );
    await start();
    await tap(key('menu-players'));
    await ask('said');
    expect(find.textContaining('igra završiti'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
