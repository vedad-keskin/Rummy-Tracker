import 'dart:convert';

import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A finished game, kept with the names its players had that day.
class PlayedGame {
  PlayedGame({
    required this.finishedAt,
    required this.players,
    required List<Map<String, int>> rounds,
    this.joins = const {},
  }) : rounds = playedRounds(rounds, joins);

  final DateTime finishedAt;

  /// Best first.
  final List<Player> players;
  final List<Map<String, int>> rounds;

  /// Players who came into the running game, by id.
  final Map<String, LateJoin> joins;

  late final Map<String, int> totals = {
    for (final player in players)
      player.id: rounds.fold(
        joins[player.id]?.points ?? 0,
        (sum, round) => sum + (round[player.id] ?? 0),
      ),
  };

  late final Map<String, int> ranks = {
    for (final MapEntry(key: id, value: total) in totals.entries)
      id: scoreRank(totals.values, total),
  };

  bool wonBy(String id) => ranks[id] == 1;

  Map<String, dynamic> toJson() => {
    'finishedAt': finishedAt.millisecondsSinceEpoch,
    'players': [
      for (final player in players) {'id': player.id, 'name': player.name},
    ],
    'rounds': [
      // Scores of players who left during the game are not kept.
      for (final round in rounds)
        {
          for (final player in players)
            if (round[player.id] case final score?) player.id: score,
        },
    ],
    if (joins.isNotEmpty) 'joins': lateJoinsToJson(joins),
  };

  factory PlayedGame.fromJson(Map<String, dynamic> json) => PlayedGame(
    finishedAt: DateTime.fromMillisecondsSinceEpoch(json['finishedAt'] as int),
    players: [
      for (final player in json['players'] as List)
        Player.fromJson(player as Map<String, dynamic>),
    ],
    rounds: [
      for (final round in json['rounds'] as List)
        Map<String, int>.from(round as Map),
    ],
    joins: lateJoinsFromJson(json['joins']),
  );
}

class GameHistoryService {
  static const _storageKey = 'rummy_game_history';

  // ponytail: one JSON list in preferences; move to a database if people ever
  // need more than this many games.
  static const _maxGames = 500;

  /// Newest first.
  Future<List<PlayedGame>> loadGames() async =>
      _decode(await SharedPreferences.getInstance()).reversed.toList();

  static List<PlayedGame> _decode(SharedPreferences prefs) {
    try {
      return [
        for (final game
            in jsonDecode(prefs.getString(_storageKey) ?? '[]') as List)
          PlayedGame.fromJson(game as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> addGame(PlayedGame game) {
    String? encoded;
    return LocalWrites.run(_storageKey, () async {
      final prefs = await SharedPreferences.getInstance();
      if (encoded == null) {
        final games = [..._decode(prefs), game];
        // Retrying a failed write must not add the game twice.
        encoded = jsonEncode([
          for (final game in games.skip(
            games.length > _maxGames ? games.length - _maxGames : 0,
          ))
            game.toJson(),
        ]);
      }
      return prefs.setString(_storageKey, encoded!);
    });
  }

  Future<void> clear() => LocalWrites.run(_storageKey, () async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.remove(_storageKey);
  });
}
