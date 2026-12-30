import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/components/card_spin_route.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/game_flow/game_moments.dart';
import 'package:rummy_tracker/game_flow/phase_one_selection.dart';
import 'package:rummy_tracker/game_flow/score_chart.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// The winner on a playing card, with the story of the game on its back.
class PhaseThreeWinScreen extends StatefulWidget {
  /// Players with final totals, best (lowest) first.
  final List<MapEntry<Player, int>> rankings;

  /// Per-round scores, used for the analytics.
  final List<Map<String, int>> rounds;

  const PhaseThreeWinScreen({
    super.key,
    required this.rankings,
    this.rounds = const [],
  });

  @override
  State<PhaseThreeWinScreen> createState() => _PhaseThreeWinScreenState();
}

class _PhaseThreeWinScreenState extends State<PhaseThreeWinScreen>
    with SingleTickerProviderStateMixin {
  /// The card is dealt face down and then turned over.
  late final AnimationController _deal = AnimationController(
    duration: const Duration(milliseconds: 750),
    vsync: this,
  );
  late final _slide = CurvedAnimation(
    parent: _deal,
    curve: const Interval(0, 0.7, curve: Curves.easeOutCubic),
  );

  late final List<int> _ranks = [
    for (final entry in widget.rankings)
      scoreRank([for (final e in widget.rankings) e.value], entry.value),
  ];
  late final int _winnerCount = _ranks.where((rank) => rank == 1).length;

  /// Roster places, for the suits the players have on the other pages.
  Map<String, int> _places = const {};
  bool _revealed = false;
  bool _analytics = false;

  /// Until the first look, the card has its printed back.
  bool _analyticsSeen = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _deal.addStatusListener((status) {
      if (status.isCompleted) setState(() => _revealed = true);
    });
    PlayerService().loadPlayers().then((players) {
      if (!mounted) return;
      setState(
        () => _places = {
          for (final (index, player) in players.indexed) player.id: index,
        },
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_deal.isCompleted || _deal.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _deal.value = 1;
      _revealed = true;
    } else {
      _deal.forward();
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    _deal.dispose();
    super.dispose();
  }

  Future<void> _leave({required bool playAgain}) async {
    if (_leaving) return;
    _leaving = true;
    final navigator = Navigator.of(context);
    if (playAgain) {
      // Pre-select this game's players; the selection screen reads it on open.
      try {
        await PlayerService().saveSelectedPlayerIds({
          for (final entry in widget.rankings) entry.key.id,
        });
      } catch (error) {
        debugPrint('Could not pre-select players: $error');
      }
      if (!mounted) return;
    }
    navigator.pushAndRemoveUntil(
      _fadeRoute(const MainMenuScreen(), name: '/menu'),
      (route) => false,
    );
    if (playAgain) navigator.push(_fadeRoute(const PhaseOneScreen()));
  }

  static Route<void> _fadeRoute(Widget page, {String? name}) =>
      PageRouteBuilder(
        settings: RouteSettings(name: name),
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionDuration: const Duration(milliseconds: 600),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              ),
              child: child,
            ),
      );

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    return Scaffold(
      backgroundColor: sheetInk,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              context.watch<BackgroundService>().assetPath,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) =>
                  box.maxWidth >= 560 && box.maxHeight < 600
                  ? _landscape(language, box)
                  : _portrait(language, box),
            ),
          ),
        ],
      ),
    );
  }

  Widget _portrait(LanguageService language, BoxConstraints box) => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, area) {
            final others = widget.rankings.length - _winnerCount;
            // As tall as the page allows without scrolling, within reason.
            final height = (area.maxHeight - 90 - 54 * others).clamp(
              380.0,
              470.0,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: area.maxHeight - 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _card(
                      language,
                      Size(math.min(340, area.maxWidth - 24), height),
                    ),
                    const SizedBox(height: 14),
                    _afterReveal([
                      if (widget.rounds.isNotEmpty) ...[
                        _analyticsButton(language),
                        const SizedBox(height: 14),
                      ],
                      _others(language),
                    ]),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: _actions(language),
      ),
    ],
  );

  /// The card beside everything else.
  Widget _landscape(LanguageService language, BoxConstraints box) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: LayoutBuilder(
                builder: (context, area) => Center(
                  child: _card(
                    language,
                    Size(
                      math.min(420, area.maxWidth),
                      math.min(440, area.maxHeight),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: _afterReveal([
                        _others(language),
                        if (widget.rounds.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _analyticsButton(language),
                        ],
                      ]),
                    ),
                  ),
                ),
                _actions(language),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _afterReveal(List<Widget> children) => AnimatedOpacity(
    opacity: _revealed ? 1 : 0,
    duration: const Duration(milliseconds: 400),
    child: Column(children: children),
  );

  // ---------------------------------------------------------------------------
  // Card

  Widget _card(LanguageService language, Size size) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    Widget paper(String key, Widget child) => Container(
      key: ValueKey(key),
      decoration: BoxDecoration(
        color: sheetPaper,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x8C000F19),
            offset: Offset(0, 14),
            blurRadius: 34,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    return AnimatedBuilder(
      animation: _slide,
      builder: (context, card) => Transform.translate(
        offset: Offset(0, 90 * (1 - _slide.value)),
        child: Transform.rotate(
          angle: -0.14 * (1 - _slide.value),
          child: Opacity(opacity: _slide.value, child: card),
        ),
      ),
      child: SizedBox.fromSize(
        size: size,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: TurningCard(
            faceUp: _revealed && !_analytics,
            front: paper('win-front', _front(language, size, scaler)),
            back: _analyticsSeen
                ? paper('win-analytics', _back(language))
                : CardBack(size: size),
          ),
        ),
      ),
    );
  }

  Widget _front(LanguageService language, Size size, TextScaler scaler) {
    final winners = [
      for (final entry in widget.rankings.take(_winnerCount)) entry.key,
    ];
    final suits = [
      for (final (index, player) in winners.indexed)
        playerSuit(_places[player.id] ?? index),
    ];
    Color color(int suit) => suit == 0 || suit == 3 ? sheetRed : sheetInk;
    final corner = ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('1', style: sheetText(36, color: color(suits.first), height: 1)),
          const SizedBox(height: 2),
          CustomPaint(
            size: const Size.square(24),
            painter: SuitPainter(suits.first, color(suits.first)),
          ),
        ],
      ),
    );
    final shared = winners.length > 1;
    final headline = language
        .translate(shared ? 'win_shared' : 'win_one')
        .replaceAll(
          '{names}',
          language.joinNames([for (final winner in winners) winner.name]),
        );
    final score = language
        .translate(shared ? 'win_score_shared' : 'win_score')
        .replaceAll('{score}', sheetScore(widget.rankings.first.value));
    final width = size.width - 40;
    // Small enough for the longest word, so names never break in the middle.
    final longest = headline
        .split(' ')
        .map((word) => word.characters.length)
        .reduce(math.max);
    final fontSize = math.min(
      shared ? 32.0 : 46.0,
      width / (longest * 0.66) / scaler.scale(1),
    );
    return Stack(
      children: [
        Positioned(top: 14, left: 16, child: corner),
        Positioned(
          right: 16,
          bottom: 14,
          child: RotatedBox(quarterTurns: 2, child: corner),
        ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 34),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        spacing: 12,
                        children: [
                          for (final suit in suits)
                            CustomPaint(
                              size: Size.square(shared ? 92 : 136),
                              painter: SuitPainter(suit, color(suit)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: width,
                      child: Semantics(
                        header: true,
                        child: Text(
                          headline,
                          key: const ValueKey('win-headline'),
                          textAlign: TextAlign.center,
                          style: sheetText(fontSize, height: 1.1),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  // Clear of the corner.
                  padding: const EdgeInsets.symmetric(horizontal: 34),
                  child: Text(
                    score,
                    textAlign: TextAlign.center,
                    style: sheetText(19, weight: FontWeight.w500, height: 1.2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _back(LanguageService language) {
    final tr = language.translate;
    final players = [for (final entry in widget.rankings) entry.key];
    final names = {for (final player in players) player.id: player.name};
    final ids = names.keys.toList();
    Widget moment(String key, String value, [String? who]) => MergeSemantics(
      child: Container(
        key: ValueKey(key),
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: sheetInk.withValues(alpha: 0.18)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(key),
                    style: sheetText(
                      14,
                      weight: FontWeight.w600,
                      color: sheetMuted,
                      height: 1.2,
                    ),
                  ),
                  if (who != null)
                    Text(
                      who,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sheetText(17, height: 1.15),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: sheetText(20, height: 1)),
              ),
            ),
          ],
        ),
      ),
    );
    Widget round(String key, RoundMoment best) => moment(
      key,
      sheetScore(best.score),
      [
        language.joinNames([for (final id in best.ids) names[id]!]),
        if (best.round != null) '${tr('sheet_round_word')} ${best.round}',
      ].join(', '),
    );
    final best = bestRound(ids, widget.rounds);
    final worst = worstRound(ids, widget.rounds);
    final lead = tookTheLead(ids, widget.rounds);
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScoreChart(players: players, rounds: widget.rounds),
          const SizedBox(height: 10),
          if (best != null) round('win_best', best),
          if (worst != null) round('win_worst', worst),
          if (lead != null)
            moment(
              'win_lead',
              tr('sheet_round').replaceAll('{n}', '${lead.round}'),
              language.joinNames([for (final id in lead.ids) names[id]!]),
            ),
          if (_winnerCount < widget.rankings.length)
            moment(
              'win_margin',
              '${widget.rankings[_winnerCount].value - widget.rankings.first.value}',
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Around the card

  Widget _analyticsButton(LanguageService language) => ElevatedButton.icon(
    key: const ValueKey('analytics'),
    onPressed: _revealed
        ? () => setState(() {
            _analytics = !_analytics;
            _analyticsSeen = true;
          })
        : null,
    icon: Icon(
      _analytics ? Icons.emoji_events_rounded : Icons.show_chart_rounded,
      size: 22,
    ),
    label: Text(language.translate(_analytics ? 'win_show' : 'win_analytics')),
    style: sheetButton(
      background: sheetYellow,
      foreground: sheetInk,
      height: 48,
      fontSize: 18,
      padding: const EdgeInsets.symmetric(horizontal: 22),
    ).copyWith(shape: const WidgetStatePropertyAll(StadiumBorder())),
  );

  /// Everyone who did not win.
  Widget _others(LanguageService language) {
    if (_winnerCount == widget.rankings.length) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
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
      child: Column(
        children: [
          for (var i = _winnerCount; i < widget.rankings.length; i++)
            MergeSemantics(
              child: Container(
                key: ValueKey('result-${widget.rankings[i].key.id}'),
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: i == _winnerCount
                      ? null
                      : Border(
                          top: BorderSide(
                            color: sheetInk.withValues(alpha: 0.18),
                          ),
                        ),
                ),
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 46),
                      child: Text(
                        language.place(_ranks[i]),
                        style: sheetText(17, weight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.rankings[i].key.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: sheetText(21, height: 1.1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Huge totals shrink instead of wrapping.
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          sheetScore(widget.rankings[i].value),
                          style: sheetText(23),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions(LanguageService language) {
    Widget label(String key) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(language.translate(key)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: ElevatedButton(
              key: const ValueKey('play-again'),
              onPressed: () => _leave(playAgain: true),
              style: sheetButton(background: sheetRed, height: 58),
              child: label('play_again'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              key: const ValueKey('home'),
              onPressed: () => _leave(playAgain: false),
              style: sheetButton(
                background: sheetInk,
                height: 58,
                fontSize: 19,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: label('return_home'),
            ),
          ),
        ],
      ),
    );
  }
}
