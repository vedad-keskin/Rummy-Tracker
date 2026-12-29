/// Signed score text used on the results screens: `+200`, `-40`, `0`.
String formatScore(int score) => score > 0 ? '+$score' : '$score';

/// Score text on the sheet: `200`, `−40`, with a true minus sign.
String sheetScore(int score) => '$score'.replaceFirst('-', '\u2212');

/// [sheetScore] shortened to `2.1B` style, for columns too narrow for all of
/// a huge score's digits.
String compactScore(int score) {
  final size = score.abs().toDouble();
  for (final (limit, unit) in const [
    (1e12, 'T'),
    (1e9, 'B'),
    (1e6, 'M'),
    (1e3, 'K'),
  ]) {
    if (size < limit) continue;
    // Cut rather than round, so 999 999 never reads as 1000K.
    final tenths = (size / limit * 10).floor() / 10;
    return '${score < 0 ? '\u2212' : ''}${tenths.toStringAsFixed(1)}$unit';
  }
  return sheetScore(score);
}
