/// Competition ranking: equal scores share a place (1, 1, 3).
// ponytail: scans small game rosters; use a sorted rank pass for large tables.
int scoreRank(Iterable<int> scores, int score) =>
    1 + scores.where((other) => other < score).length;
