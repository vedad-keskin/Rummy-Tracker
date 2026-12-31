import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/score_validation.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// The game written out like a paper score pad: one column per player, one
/// row per round, totals on top. Columns keep their place all game; the place
/// line and the yellow column show who leads.
class ScoreSheet extends StatefulWidget {
  final List<Player> players;
  final Map<String, int> totals;

  /// Place of each player; empty before anyone has scored.
  final Map<String, int> ranks;

  /// A player missing from a round did not play it; that cell stays blank.
  final List<Map<String, int>> rounds;

  /// Points late joiners started with; a line above the first round.
  final Map<String, int> starts;
  final String startLabel;

  /// Text typed so far for the round being written, or null between rounds.
  final Map<String, String>? draft;

  /// The cell the keypad writes to. [activeText] is shown in place of its
  /// saved score.
  final int? activeRound;
  final String? activePlayerId;
  final String activeText;

  /// Null on a sheet that is only for reading.
  final void Function(int round, String playerId)? onCell;

  /// The empty next line, shown between rounds.
  final String writeLabel;
  final VoidCallback? onWrite;
  final String Function(int rank) placeLabel;
  final String roundLabel;

  const ScoreSheet({
    super.key,
    required this.players,
    required this.totals,
    required this.ranks,
    required this.rounds,
    required this.placeLabel,
    required this.roundLabel,
    this.starts = const {},
    this.startLabel = '',
    this.draft,
    this.activeRound,
    this.activePlayerId,
    this.activeText = '',
    this.onCell,
    this.writeLabel = '',
    this.onWrite,
  });

  @override
  State<ScoreSheet> createState() => _ScoreSheetState();
}

class _ScoreSheetState extends State<ScoreSheet> {
  static const _gutter = 30.0;
  static const _minColumn = 42.0;
  final _vertical = ScrollController();
  final _horizontal = ScrollController();
  double _rowHeight = 46;
  double _column = _minColumn;
  Size? _size;

  int get _rowCount => widget.rounds.length + (widget.draft == null ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(jump: true));
  }

  @override
  void didUpdateWidget(ScoreSheet old) {
    super.didUpdateWidget(old);
    final oldCount = old.rounds.length + (old.draft == null ? 0 : 1);
    if (oldCount != _rowCount ||
        old.players.length != widget.players.length ||
        old.activeRound != widget.activeRound ||
        old.activePlayerId != widget.activePlayerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  /// Keeps the active cell in view; between rounds, the latest round.
  void _reveal({bool jump = false}) {
    if (!mounted) return;
    final row = widget.activeRound;
    if (row == null) {
      if (_vertical.hasClients) {
        _scroll(_vertical, _vertical.position.maxScrollExtent, jump);
      }
      return;
    }
    final line = row + (widget.starts.isEmpty ? 0 : 1);
    _show(_vertical, line * _rowHeight, _rowHeight, jump);
    final column = widget.players.indexWhere(
      (p) => p.id == widget.activePlayerId,
    );
    // The round numbers stay pinned over the left edge.
    _show(_horizontal, column * _column, _column + _gutter, jump, _column);
  }

  /// Scrolls just far enough to show a range, in whole steps of [step].
  void _show(
    ScrollController controller,
    double start,
    double size,
    bool jump, [
    double? step,
  ]) {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (start < position.pixels) {
      _scroll(controller, start, jump);
    } else if (start + size > position.pixels + position.viewportDimension) {
      final offset = start + size - position.viewportDimension;
      _scroll(
        controller,
        step == null ? offset : (offset / step).ceil() * step,
        jump,
      );
    }
  }

  void _scroll(ScrollController controller, double offset, bool jump) {
    final target = offset.clamp(0.0, controller.position.maxScrollExtent);
    if (jump || MediaQuery.disableAnimationsOf(context)) {
      controller.jumpTo(target);
    } else {
      controller.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = widget.players.length;
        _column = math.max(
          _minColumn,
          (constraints.maxWidth - _gutter) / count,
        );
        _rowHeight = 46 * scale.clamp(1.0, 1.4);
        // The keypad opening, an error line or a rotation can cover the row.
        if (_size != constraints.biggest) {
          _size = constraints.biggest;
          WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
        }
        // Short screens leave out the place line so more rounds stay visible.
        final short = constraints.maxHeight < 230;
        final (name, total, cell) = _column >= 72
            ? (short ? 16.0 : 19.0, short ? 21.0 : 32.0, 21.0)
            : _column >= 54
            ? (16.0, 22.0, 17.0)
            : (12.0, 16.0, 14.0);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: sheetPaper,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(
                color: Color(0x73001A26),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            // Removing a player can pull the scrolled sheet back without the
            // controller saying so; the pinned parts must follow.
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == Axis.horizontal) {
                  setState(() {});
                }
                return false;
              },
              child: SingleChildScrollView(
                controller: _horizontal,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: _gutter + _column * count,
                  height: constraints.maxHeight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        children: [
                          _header(name, total, short: short),
                          Positioned(
                            top: 0,
                            bottom: 0,
                            left: 0,
                            width: _gutter,
                            child: _Pinned(
                              controller: _horizontal,
                              child: const ColoredBox(color: sheetPaper),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        height: 4,
                        decoration: const BoxDecoration(
                          border: Border.symmetric(
                            horizontal: BorderSide(color: sheetInk),
                          ),
                        ),
                      ),
                      Expanded(child: _rows(cell, constraints.maxWidth)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The leader's column is yellow, unless everyone is level.
  Color _tint(String id) =>
      widget.ranks[id] == 1 && widget.ranks.values.any((rank) => rank > 1)
      ? sheetLeader
      : sheetLeader.withValues(alpha: 0);

  /// Only the color animates: columns must resize at once when a player joins
  /// or the screen turns, or the row would briefly be too wide.
  Widget _tinted(String id, {required Widget child}) => SizedBox(
    width: _column,
    child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      color: _tint(id),
      child: child,
    ),
  );

  Widget _header(double nameSize, double totalSize, {required bool short}) {
    final scaler = MediaQuery.textScalerOf(context);
    Widget line(double size, double factor, Widget child) =>
        SizedBox(height: scaler.scale(size) * factor, child: child);
    return Row(
      children: [
        const SizedBox(width: _gutter),
        for (final player in widget.players)
          _tinted(
            player.id,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: short ? 4 : 8),
              child: Column(
                children: [
                  if (!short)
                    line(
                      14,
                      1.25,
                      widget.ranks[player.id] == null
                          ? const SizedBox.shrink()
                          : Text(
                              widget.placeLabel(widget.ranks[player.id]!),
                              key: ValueKey('rank-${player.id}'),
                              style: sheetText(14, weight: FontWeight.w600),
                            ),
                    ),
                  line(
                    nameSize,
                    1.25,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      // Names shrink a little before they are cut off.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: (_column - 4) / 0.8,
                          ),
                          child: Text(
                            player.name,
                            key: ValueKey('player-${player.id}'),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: sheetText(nameSize),
                          ),
                        ),
                      ),
                    ),
                  ),
                  line(
                    totalSize,
                    1.2,
                    _SheetNumber(
                      widget.totals[player.id] ?? 0,
                      key: ValueKey('total-${player.id}'),
                      width: _column,
                      style: sheetText(totalSize),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _rows(double cellSize, double visibleWidth) {
    return CustomScrollView(
      controller: _vertical,
      slivers: [
        if (widget.starts.isNotEmpty)
          SliverToBoxAdapter(
            child: SizedBox(height: _rowHeight, child: _startRow(cellSize)),
          ),
        // Not SliverFixedExtentList: scrolled away from its end, that keeps its
        // old length when a round is added, and [_reveal] stops a line short.
        // A new extent builder on every build makes this one measure again.
        SliverVariedExtentList.builder(
          itemExtentBuilder: (index, _) =>
              index < _rowCount ? _rowHeight : null,
          itemCount: _rowCount,
          itemBuilder: (context, round) => _row(round, cellSize),
        ),
        if (widget.onWrite != null)
          SliverToBoxAdapter(
            child: _Pinned(
              controller: _horizontal,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    key: const ValueKey('write-line'),
                    onTap: widget.onWrite,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: visibleWidth,
                      height: _rowHeight,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: _ruled,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.writeLabel,
                          style: sheetText(
                            17,
                            weight: FontWeight.w600,
                            color: sheetMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        // Empty ruled lines down to the end of the page.
        SliverFillRemaining(
          hasScrollBody: false,
          child: CustomPaint(painter: _RuledLines(_rowHeight)),
        ),
      ],
    );
  }

  static final _ruled = BoxDecoration(
    border: Border(top: BorderSide(color: sheetInk.withValues(alpha: 0.16))),
  );

  Widget _row(int round, double cellSize) => _line(
    Text(
      '${round + 1}',
      key: ValueKey('round-${round + 1}'),
      style: sheetText(15, weight: FontWeight.w600, color: sheetMuted),
    ),
    (player) => _cell(round, player, cellSize),
  );

  Widget _startRow(double cellSize) => _line(
    ExcludeSemantics(
      child: Text(
        widget.startLabel,
        key: const ValueKey('start-label'),
        style: sheetText(15, weight: FontWeight.w600, color: sheetMuted),
      ),
    ),
    (player) {
      final points = widget.starts[player.id];
      if (points == null) return const SizedBox.shrink();
      return Semantics(
        label: '${player.name}, ${widget.startLabel}, ${sheetScore(points)}',
        excludeSemantics: true,
        child: Center(
          key: ValueKey('start-${player.id}'),
          child: _SheetNumber(
            points,
            width: _column,
            style: _scoreStyle(cellSize, negative: points < 0),
          ),
        ),
      );
    },
  );

  static TextStyle _scoreStyle(double size, {required bool negative}) =>
      sheetText(
        size,
        weight: negative ? FontWeight.w700 : FontWeight.w500,
        color: negative ? sheetRedInk : sheetInk,
      );

  /// One ruled line: [label] in the gutter, then a [cell] for every player.
  Widget _line(Widget label, Widget Function(Player player) cell) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: _ruled,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: _gutter),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final player in widget.players)
                  _tinted(player.id, child: cell(player)),
              ],
            ),
          ),
          _Pinned(
            controller: _horizontal,
            child: Container(
              width: _gutter,
              color: sheetPaper,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(fit: BoxFit.scaleDown, child: label),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(int round, Player player, double size) {
    final active =
        round == widget.activeRound && player.id == widget.activePlayerId;
    final finished = round < widget.rounds.length;
    final unplayed = finished && !widget.rounds[round].containsKey(player.id);
    final text = active
        ? widget.activeText
        : finished
        ? '${widget.rounds[round][player.id] ?? ''}'
        : widget.draft?[player.id] ?? '';
    final value = parseScore(text);
    final style = _scoreStyle(size, negative: text.startsWith('-'));
    // Nothing to correct in a round they did not play.
    final onCell = unplayed ? null : widget.onCell;
    return Semantics(
      button: onCell != null,
      label:
          '${player.name}, ${widget.roundLabel} ${round + 1}, '
          '${value == null ? text : sheetScore(value)}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('cell-$round-${player.id}'),
        onTap: onCell == null ? null : () => onCell(round, player.id),
        behavior: HitTestBehavior.opaque,
        child: Container(
          decoration: active
              ? BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: sheetInk, width: 3),
                )
              : null,
          alignment: Alignment.center,
          padding: active ? const EdgeInsets.symmetric(horizontal: 4) : null,
          child: active
              // What is being typed is never shortened, only shrunk.
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text.replaceFirst('-', '\u2212'),
                    key: const ValueKey('score-display'),
                    maxLines: 1,
                    softWrap: false,
                    style: style,
                  ),
                )
              : value == null
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text.replaceFirst('-', '\u2212'),
                    maxLines: 1,
                    softWrap: false,
                    style: style,
                  ),
                )
              : _SheetNumber(value, width: _column, style: style),
        ),
      ),
    );
  }
}

/// A score on one line: shrunk to fit its column, or shortened to `2.1B` when
/// shrinking would make the full number too small to read.
class _SheetNumber extends StatelessWidget {
  final int value;
  final double width;
  final TextStyle style;

  const _SheetNumber(
    this.value, {
    super.key,
    required this.width,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final full = sheetScore(value);
    // Slab digits are a little over half as wide as they are tall.
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final shrink = (width - 6) / (full.length * size * 0.56);
    final readable = shrink >= 1 || size * shrink >= 11;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          readable ? full : compactScore(value),
          semanticsLabel: full,
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
      ),
    );
  }
}

/// Holds [child] at the left edge while the sheet scrolls sideways.
class _Pinned extends StatelessWidget {
  final ScrollController controller;
  final Widget child;

  const _Pinned({required this.controller, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, child) => Transform.translate(
      offset: Offset(controller.hasClients ? controller.offset : 0, 0),
      child: child,
    ),
    child: child,
  );
}

class _RuledLines extends CustomPainter {
  final double spacing;

  const _RuledLines(this.spacing);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = sheetInk.withValues(alpha: 0.16);
    for (var y = 0.5; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_RuledLines old) => old.spacing != spacing;
}
