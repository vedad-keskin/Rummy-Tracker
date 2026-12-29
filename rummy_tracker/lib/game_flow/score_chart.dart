import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

// Categorical dark-surface palette, assigned in finishing order and never cycled.
const _seriesColors = [
  Color(0xFF338CED),
  Color(0xFFE76624),
  Color(0xFF00A888),
  Color(0xFFD28E05),
  Color(0xFFE24D8B),
  Color(0xFF0AAC23),
  Color(0xFF9887EF),
  Color(0xFFEB6263),
];
const _surface = Color(0xFF151515);

/// Running totals per player across rounds; drag or tap to read a round.
class ScoreChart extends StatefulWidget {
  final List<Player> players;
  final List<Map<String, int>> rounds;
  final Animation<double> reveal;

  const ScoreChart({
    super.key,
    required this.players,
    required this.rounds,
    required this.reveal,
  });

  @override
  State<ScoreChart> createState() => _ScoreChartState();
}

class _ScoreChartState extends State<ScoreChart> {
  int? _selected;
  late List<Player> _players;
  late List<List<int>> _series;

  @override
  void initState() {
    super.initState();
    _build();
  }

  @override
  void didUpdateWidget(ScoreChart old) {
    super.didUpdateWidget(old);
    if (old.players != widget.players || old.rounds != widget.rounds) _build();
  }

  void _build() {
    _players = widget.players.take(_seriesColors.length).toList();
    _series = [for (final player in _players) _runningTotals(player.id)];
  }

  List<int> _runningTotals(String id) {
    var total = 0;
    return [0, for (final round in widget.rounds) total += round[id] ?? 0];
  }

  void _select(Offset position, double width, {bool toggle = false}) {
    final rounds = widget.rounds.length;
    final x =
        (position.dx - _ChartPainter.left) /
        (width - _ChartPainter.left - _ChartPainter.right);
    final index = (x * rounds).round().clamp(0, rounds);
    setState(() => _selected = toggle && index == _selected ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    final index = _selected ?? widget.rounds.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.show_chart_rounded,
                size: 16,
                color: Colors.white.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  language.translate('score_progress'),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    fontFamily: 'serif',
                  ),
                ),
              ),
              Text(
                '${language.translate('round')} $index',
                style: TextStyle(
                  color: Colors.white.withValues(
                    alpha: _selected == null ? 0.35 : 0.9,
                  ),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 130,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _select(
                  d.localPosition,
                  constraints.maxWidth,
                  toggle: true,
                ),
                onHorizontalDragStart: (d) =>
                    _select(d.localPosition, constraints.maxWidth),
                onHorizontalDragUpdate: (d) =>
                    _select(d.localPosition, constraints.maxWidth),
                child: AnimatedBuilder(
                  animation: widget.reveal,
                  builder: (context, _) => CustomPaint(
                    size: Size.infinite,
                    painter: _ChartPainter(
                      series: _series,
                      progress: widget.reveal.value,
                      selected: _selected,
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _players.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _seriesColors[i],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 96),
                      child: Text(
                        _players[i].name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatScore(_series[i][index]),
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  static const left = 36.0;
  static const right = 8.0;
  static const _top = 6.0;
  static const _bottom = 18.0;

  final List<List<int>> series;
  final double progress;
  final int? selected;
  final TextScaler textScaler;

  _ChartPainter({
    required this.series,
    required this.progress,
    required this.selected,
    required this.textScaler,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    final rounds = series.first.length - 1;
    final values = series.expand((s) => s);
    var low = math.min(0, values.reduce(math.min)).toDouble();
    var high = math.max(0, values.reduce(math.max)).toDouble();
    if (high == low) high = low + 1;
    final pad = (high - low) * 0.08;
    low -= pad;
    high += pad;

    final plot = Rect.fromLTRB(
      left,
      _top,
      size.width - right,
      size.height - _bottom,
    );
    Offset point(int i, int value) => Offset(
      plot.left + plot.width * (rounds == 0 ? 0 : i / rounds),
      plot.bottom - plot.height * (value - low) / (high - low),
    );
    double y(double value) =>
        plot.bottom - plot.height * (value - low) / (high - low);

    // Recessive grid: zero line plus the extremes.
    final grid = Paint()..strokeWidth = 1;
    final extremes = <double>{
      values.reduce(math.max).toDouble(),
      values.reduce(math.min).toDouble(),
    };
    for (final value in {0.0, ...extremes}) {
      final dy = y(value);
      grid.color = Colors.white.withValues(alpha: value == 0 ? 0.22 : 0.08);
      canvas.drawLine(Offset(plot.left, dy), Offset(plot.right, dy), grid);
      if (value != 0 && (dy - y(0)).abs() < 12) continue;
      _label(
        canvas,
        // The axis has room for about five characters.
        value.abs() < 10000 ? '${value.toInt()}' : compactScore(value.toInt()),
        Offset(plot.left - 6, dy),
        alignRight: true,
      );
    }

    // Round ticks from 1 in even steps, always ending on the last round.
    final step = math.max(1, (rounds / 5).ceil());
    for (var i = 1; i <= rounds; i++) {
      final onStep = (i - 1) % step == 0 && rounds - i >= step;
      if (!onStep && i != rounds) continue;
      _label(
        canvas,
        '$i',
        Offset(point(i, 0).dx, plot.bottom + 10),
        center: true,
      );
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, plot.left + plot.width * progress + 6, size.height),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Winner last so its line sits on top.
    for (var s = series.length - 1; s >= 0; s--) {
      final path = Path()..moveTo(point(0, 0).dx, point(0, 0).dy);
      for (var i = 1; i <= rounds; i++) {
        final p = point(i, series[s][i]);
        path.lineTo(p.dx, p.dy);
      }
      line.color = _seriesColors[s].withValues(
        alpha: selected == null ? 1 : 0.75,
      );
      canvas.drawPath(path, line);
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
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
    }
    for (var s = series.length - 1; s >= 0; s--) {
      final p = point(index, series[s][index]);
      canvas.drawCircle(p, 6, Paint()..color = _surface);
      canvas.drawCircle(p, 4, Paint()..color = _seriesColors[s]);
    }
  }

  void _label(
    Canvas canvas,
    String text,
    Offset anchor, {
    bool alignRight = false,
    bool center = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.45),
          fontSize: 10,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler.clamp(maxScaleFactor: 1.2),
    )..layout();
    final dx = alignRight
        ? anchor.dx - painter.width
        : center
        ? anchor.dx - painter.width / 2
        : anchor.dx;
    painter.paint(canvas, Offset(dx, anchor.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.progress != progress ||
      old.selected != selected ||
      old.series != series ||
      old.textScaler != textScaler;
}
