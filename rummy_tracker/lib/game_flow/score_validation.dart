int? parseScore(String text) {
  final input = text.trim();
  if (!RegExp(r'^[+-]?[0-9]+$').hasMatch(input)) return null;
  final value = int.tryParse(input);
  return value != null && value >= -2147483648 && value <= 2147483647
      ? value
      : null;
}

String? scoreError(String text, Iterable<int> otherScores) {
  final value = parseScore(text);
  if (value == null) return 'invalid_score';
  final total = otherScores.fold(
    BigInt.from(value),
    (sum, score) => sum + BigInt.from(score),
  );
  return total < -(BigInt.one << 63) || total >= (BigInt.one << 63)
      ? 'score_total_overflow'
      : null;
}
