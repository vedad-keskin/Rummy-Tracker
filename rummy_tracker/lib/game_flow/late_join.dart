/// How someone came into a game that was already going: the [points] they
/// started with, and [after] how many finished rounds. Kept apart from the
/// rounds, so starting points never count as a played round.
typedef LateJoin = ({int points, int after});

Map<String, dynamic> lateJoinsToJson(Map<String, LateJoin> joins) => {
  for (final MapEntry(key: id, value: join) in joins.entries)
    id: {'points': join.points, 'after': join.after},
};

/// Empty for games saved before starting points existed.
Map<String, LateJoin> lateJoinsFromJson(Object? json) => {
  for (final MapEntry(key: id, value: join)
      in (json as Map? ?? const {}).entries)
    id as String: (points: join['points'] as int, after: join['after'] as int),
};

/// [rounds] without the zeros for rounds played before someone joined, so a
/// player missing from a round did not play it. Games saved by 3.5.0 hold a 0
/// for each of those rounds. Points typed over such a 0 are part of the
/// player's total, so they stay.
List<Map<String, int>> playedRounds(
  List<Map<String, int>> rounds,
  Map<String, LateJoin> joins,
) => [
  for (final (index, round) in rounds.indexed)
    {
      for (final MapEntry(key: id, value: score) in round.entries)
        if (score != 0 || index >= (joins[id]?.after ?? 0)) id: score,
    },
];

/// The starting points worth showing, by player.
Map<String, int> startingPoints(Map<String, LateJoin> joins) => {
  for (final MapEntry(key: id, value: join) in joins.entries)
    if (join.points != 0) id: join.points,
};
