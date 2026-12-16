import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Restart drains ordered score writes and retries failed snapshots',
    () async {
      SharedPreferences.setMockInitialValues({});
      final pending = Completer<bool>();
      final write = LocalWrites.run('delayed', () => pending.future);
      var flushed = false;
      final flush = LocalWrites.flush().then((_) => flushed = true);
      await Future<void>.delayed(Duration.zero);
      expect(flushed, isFalse);
      pending.complete(true);
      await write;
      await flush;
      var fail = true;
      await expectLater(
        LocalWrites.run('retry', () async => !fail),
        throwsStateError,
      );
      await expectLater(LocalWrites.flush(), throwsStateError);
      fail = false;
      await LocalWrites.flush();
      final games = GameStateService();
      final players = PlayerService();
      unawaited(
        games.saveGameState(
          GameState(
            selectedPlayerIds: ['1'],
            rounds: [
              {'1': -40},
            ],
          ),
        ),
      );
      unawaited(games.clearGameState());
      unawaited(
        players.savePlayers([
          Player(id: '1', name: 'Player', wins: 4),
          Player(id: '2', name: 'Other winner', wins: 2),
          Player(id: '3', name: 'Non-winner', wins: 7),
        ]),
      );
      unawaited(players.incrementWins({'1', '2'}));
      await LocalWrites.flush();
      expect(await games.loadGameState(), isNull);
      expect((await players.loadPlayers()).map((p) => p.wins), [5, 3, 7]);
    },
  );
}
