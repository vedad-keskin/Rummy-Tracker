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

/// The starting points worth showing, by player.
Map<String, int> startingPoints(Map<String, LateJoin> joins) => {
  for (final MapEntry(key: id, value: join) in joins.entries)
    if (join.points != 0) id: join.points,
};
