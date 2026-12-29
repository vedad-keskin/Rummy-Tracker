import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/rank_style.dart';
import 'package:rummy_tracker/game_flow/phase_one_selection.dart';
import 'package:rummy_tracker/game_flow/score_chart.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

class PhaseThreeWinScreen extends StatefulWidget {
  /// Players with final totals, best (lowest) first.
  final List<MapEntry<Player, int>> rankings;

  /// Per-round scores, used for the progression chart.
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
  late final AnimationController _intro = AnimationController(
    duration: const Duration(milliseconds: 2200),
    vsync: this,
  )..forward();

  Animation<double> _phase(double begin, double end, [Curve? curve]) =>
      CurvedAnimation(
        parent: _intro,
        curve: Interval(begin, end, curve: curve ?? Curves.easeOutCubic),
      );

  late final _glow = _phase(0, 0.6);
  late final _chartReveal = _phase(0.45, 0.95, Curves.easeInOutCubic);
  bool _leaving = false;

  @override
  void dispose() {
    _intro.dispose();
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
    final scores = [for (final entry in widget.rankings) entry.value];
    final ranks = [for (final score in scores) scoreRank(scores, score)];
    final winnerCount = ranks.where((rank) => rank == 1).length;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              context.watch<BackgroundService>().assetPath,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.7),
                    Colors.black.withValues(alpha: 0.9),
                  ],
                ),
              ),
            ),
          ),
          // Golden glow behind the podium.
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _glow,
              builder: (context, _) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.55),
                    radius: 0.9 * _glow.value,
                    colors: [
                      gold.withValues(alpha: 0.18 * _glow.value),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AnimatedEntry(
                          child: _Header(
                            label: language.translate(
                              winnerCount == 1 ? 'winner' : 'winners',
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _Podium(
                          entries: widget.rankings.take(3).toList(),
                          ranks: ranks.take(3).toList(),
                          intro: _intro,
                        ),
                        if (widget.rounds.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          AnimatedEntry(
                            delay: 700,
                            child: ScoreChart(
                              players: [
                                for (final entry in widget.rankings) entry.key,
                              ],
                              rounds: widget.rounds,
                              reveal: _chartReveal,
                            ),
                          ),
                        ],
                        for (var i = 3; i < widget.rankings.length; i++)
                          AnimatedEntry(
                            delay: 900 + (i - 3) * 80,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: _StandingRow(
                                player: widget.rankings[i].key,
                                score: widget.rankings[i].value,
                                rank: ranks[i],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                AnimatedEntry(
                  delay: 1000,
                  child: _ActionBar(
                    onPlayAgain: () => _leave(playAgain: true),
                    onHome: () => _leave(playAgain: false),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String label;

  const _Header({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(height: 1, width: 28, color: gold.withValues(alpha: 0.4)),
        const SizedBox(width: 12),
        const Icon(Icons.emoji_events_rounded, color: gold, size: 22),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: gold,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 5,
              fontFamily: 'serif',
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(height: 1, width: 28, color: gold.withValues(alpha: 0.4)),
      ],
    );
  }
}

/// Top three in podium order (2nd, 1st, 3rd); step height follows rank, so
/// tied players stand at the same height.
class _Podium extends StatelessWidget {
  final List<MapEntry<Player, int>> entries;
  final List<int> ranks;
  final Animation<double> intro;

  const _Podium({
    required this.entries,
    required this.ranks,
    required this.intro,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final order = [if (entries.length > 1) 1, 0, if (entries.length > 2) 2];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final i in order)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _PodiumSpot(
                player: entries[i].key,
                score: entries[i].value,
                rank: ranks[i],
                // Rise lowest step first, the winner last.
                rise: CurvedAnimation(
                  parent: intro,
                  curve: Interval(
                    0.05 + 0.12 * (2 - i),
                    0.4 + 0.12 * (2 - i),
                    curve: Curves.easeOutBack,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PodiumSpot extends StatelessWidget {
  final Player player;
  final int score;
  final int rank;
  final Animation<double> rise;

  const _PodiumSpot({
    required this.player,
    required this.score,
    required this.rank,
    required this.rise,
  });

  @override
  Widget build(BuildContext context) {
    final color = rankColor(rank);
    final isWinner = rank == 1;
    final stepHeight = switch (rank) {
      1 => 76.0,
      2 => 56.0,
      _ => 42.0,
    };

    return AnimatedBuilder(
      animation: rise,
      builder: (context, child) {
        final t = rise.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - t)),
            child: child,
          ),
        );
      },
      child: Column(
        key: ValueKey('result-${player.id}'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            player.name.toUpperCase(),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isWinner ? gold : Colors.white,
              fontSize: isWinner ? 16 : 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
              fontFamily: 'serif',
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          // Huge totals shrink to the podium's width instead of wrapping.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatScore(score),
              maxLines: 1,
              style: TextStyle(
                color: score < 0 ? teal : Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Scaled rather than resized, so the layout below never shifts.
          AnimatedBuilder(
            animation: rise,
            builder: (context, child) => Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(
                1,
                rise.value.clamp(0.0, 1.2),
                1,
              ),
              child: child,
            ),
            child: Container(
              height: stepHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.3),
                    color.withValues(alpha: 0.04),
                  ],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14),
                ),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              alignment: const Alignment(0, -0.4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  final Player player;
  final int score;
  final int rank;

  const _StandingRow({
    required this.player,
    required this.score,
    required this.rank,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('result-${player.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '#$rank',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              player.name.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
                fontFamily: 'serif',
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatScore(score),
                maxLines: 1,
                style: TextStyle(
                  color: score < 0 ? teal : Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  const _ActionBar({required this.onPlayAgain, required this.onHome});

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    Widget label(IconData icon, String key) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Text(
            language.translate(key),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 16);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onPlayAgain,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                padding: padding,
                shape: shape,
              ),
              child: label(Icons.replay_rounded, 'play_again'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              onPressed: onHome,
              style: ElevatedButton.styleFrom(
                backgroundColor: teal,
                foregroundColor: Colors.black,
                padding: padding,
                shape: shape,
                elevation: 8,
                shadowColor: teal.withValues(alpha: 0.5),
              ),
              child: label(Icons.home_rounded, 'return_home'),
            ),
          ),
        ],
      ),
    );
  }
}
