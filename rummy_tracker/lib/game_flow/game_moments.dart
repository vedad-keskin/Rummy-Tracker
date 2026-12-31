import 'dart:math' as math;

import 'package:rummy_tracker/game_flow/late_join.dart';

/// The best or worst single round and who had it; [round] is set when it
/// happened only once.
typedef RoundMoment = ({int score, List<String> ids, int? round});

RoundMoment? _extreme(
  List<String> ids,
  List<Map<String, int>> rounds,
  Map<String, LateJoin> joins,
  int Function(int, int) pick,
) {
  final scores = [
    for (final (index, round) in rounds.indexed)
      for (final id in ids)
        if (round[id] case final score? when index >= (joins[id]?.after ?? 0))
          (id: id, round: index, score: score),
  ];
  if (scores.isEmpty) return null;
  final score = scores.map((s) => s.score).reduce(pick);
  final hits = scores.where((s) => s.score == score);
  return (
    score: score,
    ids: [
      for (final id in ids)
        if (hits.any((hit) => hit.id == id)) id,
    ],
    round: hits.length == 1 ? hits.single.round + 1 : null,
  );
}

/// The lowest score of one round, not counting rounds before someone joined.
/// [ids] are the players who finished.
RoundMoment? bestRound(
  List<String> ids,
  List<Map<String, int>> rounds, [
  Map<String, LateJoin> joins = const {},
]) => _extreme(ids, rounds, joins, math.min);

RoundMoment? worstRound(
  List<String> ids,
  List<Map<String, int>> rounds, [
  Map<String, LateJoin> joins = const {},
]) => _extreme(ids, rounds, joins, math.max);

/// The round after which a winner led, alone or shared, to the end; with a
/// shared win, those who held on longest. Nobody leads before they joined.
({List<String> ids, int round})? tookTheLead(
  List<String> ids,
  List<Map<String, int>> rounds, [
  Map<String, LateJoin> joins = const {},
]) {
  final totals = {for (final id in ids) id: joins[id]?.points ?? 0};
  final since = <String, int>{};
  for (final (index, round) in rounds.indexed) {
    for (final id in ids) {
      totals[id] = totals[id]! + (round[id] ?? 0);
    }
    final playing = [
      for (final id in ids)
        if ((joins[id]?.after ?? 0) <= index) id,
    ];
    // Everyone from the early rounds can have left since.
    if (playing.isEmpty) continue;
    final lowest = playing.map((id) => totals[id]!).reduce(math.min);
    for (final id in playing) {
      if (totals[id] == lowest) {
        since.putIfAbsent(id, () => index + 1);
      } else {
        since.remove(id);
      }
    }
  }
  if (since.isEmpty) return null;
  final first = since.values.reduce(math.min);
  return (
    ids: [
      for (final id in ids)
        if (since[id] == first) id,
    ],
    round: first,
  );
}
