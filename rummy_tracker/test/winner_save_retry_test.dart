import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class FailingStore extends InMemorySharedPreferencesStore {
  FailingStore() : super.empty();
  bool failRoster = false;
  bool failRemoval = false;
  final rosterSnapshots = <Object>[];

  @override
  Future<bool> setValue(String type, String key, Object value) async {
    final saved = await super.setValue(type, key, value);
    if (key == 'flutter.rummy_players') {
      rosterSnapshots.add(value);
      // Simulate an uncertain write: data reached storage, but success was lost.
      if (failRoster) return false;
    }
    return saved;
  }

  @override
  Future<bool> remove(String key) async {
    if (key == 'flutter.rummy_game_state' && failRemoval) return false;
    return super.remove(key);
  }
}

void main() {
  testWidgets(
    'Retry saves the same joint award and only then clears the game',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final originalStore = SharedPreferencesStorePlatform.instance;
      final store = FailingStore();
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(
        () => SharedPreferencesStorePlatform.instance = originalStore,
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1000, 1800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final players = [
        Player(id: 'ana', name: 'Ana', wins: 4),
        Player(id: 'ben', name: 'Ben', wins: 2),
      ];
      await PlayerService().savePlayers(players);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => BackgroundService()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(0.7)),
              child: child!,
            ),
            home: PhaseTwoTrackingScreen(
              selectedPlayers: players,
              savedState: GameState(
                selectedPlayerIds: ['ana', 'ben'],
                rounds: [
                  {'ana': -40, 'ben': -40},
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() => LocalWrites.flush());
      store.rosterSnapshots.clear();
      store.failRoster = true;
      final sheet = find.byKey(const ValueKey('finish-sheet'));
      await tester.tap(find.byKey(const ValueKey('finish')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: sheet,
          matching: find.widgetWithText(ElevatedButton, 'Finish game'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save the result. Retry to finish the game.'),
        findsOneWidget,
      );
      expect(find.byType(PhaseThreeWinScreen), findsNothing);
      expect(await GameStateService().loadGameState(), isNotNull);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Keep playing'))
            .onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Try again'));
      await tester.pumpAndSettle();
      expect(store.rosterSnapshots.length, 2);
      expect(store.rosterSnapshots.toSet().length, 1);

      store.failRoster = false;
      store.failRemoval = true;
      await tester.tap(find.widgetWithText(ElevatedButton, 'Try again'));
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(find.byType(PhaseThreeWinScreen), findsNothing);
      store.failRemoval = false;
      await tester.tap(find.widgetWithText(ElevatedButton, 'Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(PhaseThreeWinScreen), findsOneWidget);
      expect(store.rosterSnapshots.length, 3);
      expect(store.rosterSnapshots.toSet().length, 1);
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      expect((await PlayerService().loadPlayers()).map((p) => p.wins), [5, 3]);
      // The retries kept the game once, with everything it needs.
      final game = (await GameHistoryService().loadGames()).single;
      expect(game.players.map((p) => p.name), ['Ana', 'Ben']);
      expect(game.totals, {'ana': -40, 'ben': -40});
      expect(game.ranks, {'ana': 1, 'ben': 1});
      expect(await GameStateService().loadGameState(), isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.runAsync(() => LocalWrites.flush());
    },
  );
}
