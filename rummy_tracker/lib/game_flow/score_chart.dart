import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

// Checked for contrast on the paper and for color blindness between
// neighbors; assigned in finishing order and never cycled.
const _seriesColors = [
  Color(0xFF1F63B8),
  Color(0xFFC2500F),
  Color(0xFF00856A),
  Color(0xFFA06A00),
  Color(0xFFC23A7C),
  Color(0xFF3D7A12),
  Color(0xFF5A43B0),
  Color(0xFFC4302B),
];

/// Up to this many names fit beside the ends of their lines.
const _maxEndLabels = 4;

/// A dash before the player came into the game.
String _totalText(int? total) => total == null ? '–' : sheetScore(total);

/// Running totals per player across rounds; drag or tap to read a round.
class ScoreChart extends StatefulWidget {
  /// Best first.
  final List<Player> players;
  final List<Map<String, int>> rounds;

  /// Late joiners; their lines begin where they came in.
  final Map<String, LateJoin> joins;

  const ScoreChart({
    super.key,
    required this.players,
    required this.rounds,
    this.joins = const {},
  });

  @override
  State<ScoreChart> createState() => _ScoreChartState();
}

class _ScoreChartState extends State<ScoreChart> {
  int? _selected;
  late final List<Player> _players = widget.players
      .take(_seriesColors.length)
      .toList();
  late final List<List<int?>> _series = [
    for (final player in _players) _runningTotals(player.id),
  ];

  bool get _endLabels => _players.length <= _maxEndLabels;

  /// Null for the rounds before the player joined.
  List<int?> _runningTotals(String id) {
    final (:points, :after) = widget.joins[id] ?? (points: 0, after: 0);
    var total = points;
    final totals = [
      total,
      for (final round in widget.rounds) total += round[id] ?? 0,
    ];
    return [
      for (final (index, total) in totals.indexed) index < after ? null : total,
    ];
  }

  void _select(Offset position, double width, {bool toggle = false}) {
    final rounds = widget.rounds.length;
    final x =
        (position.dx - _ChartPainter.left) /
        (width - _ChartPainter.left - _ChartPainter.right(_endLabels));
    final index = (x * rounds).round().clamp(0, rounds);
    setState(() => _selected = toggle && index == _selected ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    final index = _selected ?? widget.rounds.length;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  language.translate('win_chart'),
                  style: sheetText(18, height: 1.15),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              language.translate('sheet_round').replaceAll('{n}', '$index'),
              style: sheetText(
                15,
                weight: _selected == null ? FontWeight.w600 : FontWeight.w700,
                color: _selected == null ? sheetMuted : sheetInk,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 184,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Semantics(
                label: [
                  for (final (i, player) in _players.indexed)
                    '${player.name} ${_totalText(_series[i][index])}',
                ].join(', '),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _select(d.localPosition, width, toggle: true),
                  onHorizontalDragStart: (d) => _select(d.localPosition, width),
                  onHorizontalDragUpdate: (d) =>
                      _select(d.localPosition, width),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 900),
                    curve: const Interval(
                      0.15,
                      1,
                      curve: Curves.easeInOutCubic,
                    ),
                    builder: (context, progress, _) => CustomPaint(
                      size: Size.infinite,
                      painter: _ChartPainter(
                        series: _series,
                        names: _endLabels
                            ? [for (final player in _players) player.name]
                            : null,
                        progress: progress,
                        selected: _selected,
                        textScaler: scaler,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (!_endLabels) ...[const SizedBox(height: 8), _legend(index)],
      ],
    );
  }

  Widget _legend(int index) => ExcludeSemantics(
    child: Wrap(
      spacing: 14,
      runSpacing: 5,
      children: [
        for (final (i, player) in _players.indexed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: _seriesColors[i],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 104),
                child: Text(
                  player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sheetText(14, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _totalText(_series[i][index]),
                    maxLines: 1,
                    style: sheetText(14),
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

class _ChartPainter extends CustomPainter {
  static const left = 38.0;
  static double right(bool endLabels) => endLabels ? 84 : 8;
  static const _top = 6.0;
  static const _bottom = 20.0;

  final List<List<int?>> series;

  /// Written beside the ends of the lines; null when a legend does it.
  final List<String>? names;
  final double progress;
  final int? selected;
  final TextScaler textScaler;

  _ChartPainter({
    required this.series,
    required this.names,
    required this.progress,
    required this.selected,
    required this.textScaler,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    final rounds = series.first.length - 1;
    final values = series.expand((s) => s).nonNulls;
    var low = math.min(0, values.reduce(math.min)).toDouble();
    var high = math.max(0, values.reduce(math.max)).toDouble();
    if (high == low) high = low + 1;
    final pad = (high - low) * 0.08;
    low -= pad;
    high += pad;

    final plot = Rect.fromLTRB(
      left,
      _top,
      size.width - right(names != null),
      size.height - _bottom,
    );
    double y(num value) =>
        plot.bottom - plot.height * (value - low) / (high - low);
    Offset point(int i, int value) => Offset(
      plot.left + plot.width * (rounds == 0 ? 0 : i / rounds),
      y(value),
    );

    // Recessive grid: zero line plus the extremes.
    final grid = Paint()..strokeWidth = 1;
    for (final value in {0, values.reduce(math.max), values.reduce(math.min)}) {
      final dy = y(value);
      grid.color = sheetInk.withValues(alpha: value == 0 ? 0.45 : 0.14);
      canvas.drawLine(Offset(plot.left, dy), Offset(plot.right, dy), grid);
      if (value != 0 && (dy - y(0)).abs() < 14) continue;
      final label = _text(
        // The axis has room for about five characters.
        value.abs() < 10000 ? sheetScore(value) : compactScore(value),
        13,
        color: sheetMuted,
      );
      label.paint(
        canvas,
        Offset(plot.left - 6 - label.width, dy - label.height / 2),
      );
    }

    // Round ticks from 1 in even steps, always ending on the last round.
    final step = math.max(1, (rounds / 5).ceil());
    for (var i = 1; i <= rounds; i++) {
      final onStep = (i - 1) % step == 0 && rounds - i >= step;
      if (!onStep && i != rounds) continue;
      final label = _text('$i', 13, color: sheetMuted);
      label.paint(
        canvas,
        Offset(point(i, 0).dx - label.width / 2, size.height - label.height),
      );
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, plot.left + plot.width * progress + 6, size.height),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Winner last so its line sits on top.
    for (var s = series.length - 1; s >= 0; s--) {
      final joined = series[s].indexWhere((value) => value != null);
      final start = point(joined, series[s][joined]!);
      final path = Path()..moveTo(start.dx, start.dy);
      for (var i = joined + 1; i <= rounds; i++) {
        final p = point(i, series[s][i]!);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, line..color = _seriesColors[s]);
    }
    canvas.restore();

    if (progress < 1) return;
    final index = selected ?? rounds;
    if (selected != null) {
      final x = point(index, 0).dx;
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = sheetInk.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
    }
    for (var s = series.length - 1; s >= 0; s--) {
      final value = series[s][index];
      if (value == null) continue;
      final p = point(index, value);
      canvas.drawCircle(p, 6.5, Paint()..color = sheetPaper);
      canvas.drawCircle(p, 4.5, Paint()..color = _seriesColors[s]);
    }
    if (names != null) _paintEnds(canvas, size, plot, y, index);
  }

  /// Name and total beside each line's end, moved apart where lines end close
  /// together. The players come best first, so the lowest line is the first.
  void _paintEnds(
    Canvas canvas,
    Size size,
    Rect plot,
    double Function(num) y,
    int index,
  ) {
    final x = plot.right + 12;
    final width = size.width - x - 14;
    final labels = [
      for (var s = 0; s < series.length; s++)
        (
          name: _text(names![s], 14, maxWidth: width),
          total: _text(
            (series[s][index] ?? 0).abs() < 1000000
                ? _totalText(series[s][index])
                : compactScore(series[s][index]!),
            14,
            weight: FontWeight.w600,
            maxWidth: width,
          ),
        ),
    ];
    final height = labels.first.name.height + labels.first.total.height;
    final tops = [for (final s in series) y(s.last!) - height / 2];
    // Up from the bottom edge, then back down where the top is reached.
    var limit = size.height - height;
    for (var s = 0; s < tops.length; s++) {
      limit = tops[s] = math.min(tops[s], limit);
      limit -= height + 5;
    }
    limit = 0;
    for (var s = tops.length - 1; s >= 0; s--) {
      limit = tops[s] = math.max(tops[s], limit);
      limit += height + 5;
    }
    for (final (s, label) in labels.indexed) {
      canvas.drawCircle(
        Offset(x + 4, tops[s] + label.name.height / 2),
        4,
        Paint()..color = _seriesColors[s],
      );
      label.name.paint(canvas, Offset(x + 13, tops[s]));
      label.total.paint(canvas, Offset(x + 13, tops[s] + label.name.height));
    }
  }

  TextPainter _text(
    String text,
    double size, {
    Color color = sheetInk,
    FontWeight weight = FontWeight.w700,
    double maxWidth = double.infinity,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: sheetText(size, weight: weight, color: color, height: 1.1),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.progress != progress ||
      old.selected != selected ||
      old.series != series ||
      old.textScaler != textScaler;
}
