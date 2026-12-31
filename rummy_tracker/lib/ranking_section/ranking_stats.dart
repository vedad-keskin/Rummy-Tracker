import 'dart:math' as math;

import 'package:rummy_tracker/game_flow/tracking/score_pad.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';

/// Games won and played, per player, over [games].
Map<String, ({int won, int played})> winRates(List<PlayedGame> games) {
  final rates = <String, ({int won, int played})>{};
  for (final game in games) {
    for (final player in game.players) {
      final (:won, :played) = rates[player.id] ?? (won: 0, played: 0);
      rates[player.id] = (
        won: won + (game.wonBy(player.id) ? 1 : 0),
        played: played + 1,
      );
    }
  }
  return rates;
}

/// The best value and everyone who reached it.
typedef GameRecord = ({int value, Set<String> holders});

GameRecord? _best(Iterable<(String, int)> values, {bool lowest = false}) {
  int? best;
  final holders = <String>{};
  for (final (id, value) in values) {
    if (best == null || (lowest ? value < best : value > best)) {
      best = value;
      holders.clear();
    }
    if (value == best) holders.add(id);
  }
  return best == null ? null : (value: best, holders: holders);
}

GameRecord? lowestTotal(List<PlayedGame> games) => _best([
  for (final game in games)
    for (final MapEntry(key: id, value: total) in game.totals.entries)
      (id, total),
], lowest: true);

/// Wins in a row over the games someone took part in; [games] newest first.
GameRecord? longestStreak(List<PlayedGame> games) {
  final running = <String, int>{};
  final best = <String, int>{};
  for (final game in games.reversed) {
    for (final player in game.players) {
      final streak = game.wonBy(player.id) ? (running[player.id] ?? 0) + 1 : 0;
      running[player.id] = streak;
      best[player.id] = math.max(best[player.id] ?? 0, streak);
    }
  }
  return _best([for (final e in best.entries) (e.key, e.value)]);
}

/// Null until someone has a Rummy.
GameRecord? mostRummies(List<PlayedGame> games) {
  final counts = <String, int>{};
  for (final game in games) {
    for (final (index, round) in game.rounds.indexed) {
      for (final MapEntry(key: id, value: score) in round.entries) {
        if (index < (game.joins[id]?.after ?? 0)) continue;
        if (score == rummyScore) counts[id] = (counts[id] ?? 0) + 1;
      }
    }
  }
  return _best([for (final e in counts.entries) (e.key, e.value)]);
}

int longestGame(List<PlayedGame> games) =>
    games.fold(0, (longest, game) => math.max(longest, game.rounds.length));
