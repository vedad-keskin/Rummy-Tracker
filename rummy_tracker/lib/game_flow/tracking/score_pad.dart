import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';

const rummyScore = -500;

/// The three ways to win a round: translation key and score.
const winScores = [
  ('sheet_win', -40),
  ('sheet_hand', -140),
  ('sheet_rummy', rummyScore),
];
const _padRows = [
  ['1', '2', '3'],
  ['4', '5', '6'],
  ['7', '8', '9'],
  ['sign', '0', 'back'],
];

/// Ten digits reach past the int32 range, so out-of-range entries still show
/// the range error instead of silently stopping.
const _maxDigits = 10;

/// Applies one keypad [key] (a digit, `sign`, `back` or `clear`) to [text].
/// When [fresh], the next digit starts a new number instead of appending.
String applyPadKey(String text, String key, {required bool fresh}) {
  final negative = text.trimLeft().startsWith('-');
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  switch (key) {
    case 'clear':
      return '0';
    case 'sign':
      if (negative) return digits.isEmpty ? '0' : digits;
      return digits.isEmpty || int.tryParse(digits) == 0 ? '-' : '-$digits';
    case 'back':
      final rest = digits.isEmpty ? '' : digits.substring(0, digits.length - 1);
      if (rest.isEmpty) return negative && digits.isNotEmpty ? '-' : '0';
      return negative ? '-$rest' : rest;
    default:
      final keepSign = negative && (!fresh || digits.isEmpty);
      final base = fresh || digits == '0' ? '' : digits;
      final next = (base + key).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      if (next.length > _maxDigits) return text;
      return keepSign ? '-$next' : next;
  }
}

/// The keypad under the sheet: whose score it is, the three winning scores,
/// digits, and the button that moves on.
class ScorePad extends StatelessWidget {
  final String playerName;

  /// What the entry does to the player's total.
  final String summary;

  /// Shown in place of [summary] while the entry is not a usable score.
  final String? error;
  final ValueChanged<String> onKey;
  final ValueChanged<int> onWin;
  final String Function(String key) translate;
  final String backLabel;
  final VoidCallback? onBack;
  final String nextLabel;

  /// Who comes after this player, if anyone.
  final String? nextName;
  final VoidCallback onNext;
  final double keyHeight;

  /// Stacks the winning scores beside the digits, for short, wide screens.
  final bool winsBeside;

  static const _gap = 8.0;

  const ScorePad({
    super.key,
    required this.playerName,
    required this.summary,
    required this.onKey,
    required this.onWin,
    required this.translate,
    required this.backLabel,
    required this.onBack,
    required this.nextLabel,
    required this.onNext,
    this.nextName,
    this.error,
    this.keyHeight = 48,
    this.winsBeside = false,
  });

  @override
  Widget build(BuildContext context) {
    const gap = _gap;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                flex: error == null ? 1 : 2,
                child: Text(
                  playerName,
                  key: const ValueKey('entry-player'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sheetText(23, color: Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: error == null ? 1 : 3,
                child: error == null
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          summary,
                          key: const ValueKey('entry-summary'),
                          maxLines: 1,
                          style: sheetText(
                            17,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : Text(
                        error!,
                        key: const ValueKey('score-error'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: sheetText(
                          14,
                          weight: FontWeight.w600,
                          color: sheetYellow,
                          height: 1.15,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: gap),
          if (!winsBeside) ...[
            Row(
              children: [
                for (final (index, win) in winScores.indexed) ...[
                  if (index > 0) const SizedBox(width: gap),
                  Expanded(child: _win(win, keyHeight)),
                ],
              ],
            ),
            const SizedBox(height: gap),
          ],
          Row(
            children: [
              if (winsBeside) ...[
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      for (final (index, win) in winScores.indexed) ...[
                        if (index > 0) const SizedBox(height: gap),
                        // Three buttons share the height of four key rows.
                        _win(win, (keyHeight * 4 + gap) / 3),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: gap),
              ],
              Expanded(
                flex: 13,
                child: Column(
                  children: [
                    for (final (index, row) in _padRows.indexed) ...[
                      if (index > 0) const SizedBox(height: gap),
                      Row(
                        children: [
                          for (final (column, key) in row.indexed) ...[
                            if (column > 0) const SizedBox(width: gap),
                            Expanded(child: _key(key)),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: gap),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    _PadButton(
                      key: const ValueKey('pad-back'),
                      height: keyHeight,
                      background: Colors.transparent,
                      foreground: sheetPaper,
                      border: sheetPaper,
                      fontSize: 18,
                      onTap: onBack,
                      label: backLabel,
                    ),
                    const SizedBox(height: gap),
                    _PadButton(
                      key: const ValueKey('pad-next'),
                      height: keyHeight * 3 + gap * 2,
                      background: sheetYellow,
                      foreground: sheetInk,
                      fontSize: 21,
                      onTap: onNext,
                      label: nextLabel,
                      detail: nextName,
                      labelLines: 2,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _win((String, int) win, double height) {
    final (label, score) = win;
    return _PadButton(
      key: ValueKey('preset-$score'),
      height: height,
      background: sheetRed,
      foreground: Colors.white,
      fontSize: 17,
      onTap: () => onWin(score),
      label: winsBeside
          ? translate(label)
          : '${translate(label)} ${sheetScore(score)}',
      detail: winsBeside ? sheetScore(score) : null,
    );
  }

  Widget _key(String key) => _PadButton(
    key: ValueKey('key-$key'),
    height: keyHeight,
    background: sheetPaper,
    foreground: sheetInk,
    fontSize: 23,
    onTap: () => onKey(key),
    onLongPress: key == 'back' ? () => onKey('clear') : null,
    semanticsLabel: switch (key) {
      'sign' => translate('sheet_sign'),
      'back' => translate('sheet_delete'),
      _ => null,
    },
    label: key == 'sign' ? '+/\u2212' : key,
    icon: key == 'back' ? Icons.backspace_outlined : null,
  );
}

class _PadButton extends StatelessWidget {
  final double height;
  final Color background;
  final Color foreground;
  final Color? border;
  final double fontSize;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String label;
  final String? detail;

  /// A tall button may break its label between words rather than shrink it.
  final int labelLines;
  final String? semanticsLabel;
  final IconData? icon;

  const _PadButton({
    super.key,
    required this.height,
    required this.background,
    required this.foreground,
    required this.fontSize,
    required this.onTap,
    required this.label,
    this.border,
    this.onLongPress,
    this.detail,
    this.labelLines = 1,
    this.semanticsLabel,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: border == null
          ? BorderSide.none
          : BorderSide(color: border!, width: 2),
    );
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: semanticsLabel ?? [label, ?detail].join(' '),
        excludeSemantics: true,
        child: Material(
          color: background,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            onLongPress: onLongPress,
            child: Container(
              height: height,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: icon != null
                    ? Icon(icon, color: foreground, size: 24)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: labelLines == 1
                                  ? double.infinity
                                  : MediaQuery.textScalerOf(context).scale(94),
                            ),
                            child: Text(
                              label,
                              maxLines: labelLines,
                              textAlign: TextAlign.center,
                              style: sheetText(
                                fontSize,
                                color: foreground,
                                height: labelLines == 1 ? null : 1.1,
                              ),
                            ),
                          ),
                          if (detail != null)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 110),
                              child: Text(
                                detail!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: sheetText(
                                  16,
                                  weight: FontWeight.w600,
                                  color: foreground,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
