import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/game_moments.dart';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/score_chart.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// The totals chart and the key moments of a finished game.
class GameAnalytics extends StatelessWidget {
  const GameAnalytics({
    super.key,
    required this.players,
    required this.rounds,
    this.joins = const {},
  });

  /// Best first.
  final List<Player> players;
  final List<Map<String, int>> rounds;
  final Map<String, LateJoin> joins;

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    final tr = language.translate;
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
    final best = bestRound(ids, rounds, joins);
    final worst = worstRound(ids, rounds, joins);
    final lead = tookTheLead(ids, rounds, joins);
    final totals = [
      for (final id in ids)
        rounds.fold(
          joins[id]?.points ?? 0,
          (sum, round) => sum + (round[id] ?? 0),
        ),
    ];
    final margin = totals
        .where((total) => total > totals.first)
        .map((total) => total - totals.first)
        .firstOrNull;
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScoreChart(players: players, rounds: rounds, joins: joins),
          const SizedBox(height: 10),
          if (best != null) round('win_best', best),
          if (worst != null) round('win_worst', worst),
          if (lead != null)
            moment(
              'win_lead',
              tr('sheet_round').replaceAll('{n}', '${lead.round}'),
              language.joinNames([for (final id in lead.ids) names[id]!]),
            ),
          if (margin != null) moment('win_margin', '$margin'),
        ],
      ),
    );
  }
}

/// Turns a card or sheet over to its analytics and back.
class AnalyticsButton extends StatelessWidget {
  const AnalyticsButton({
    super.key,
    required this.showing,
    required this.backLabel,
    required this.backIcon,
    required this.onPressed,
  });

  /// Whether the analytics are up; the button then leads back.
  final bool showing;
  final String backLabel;
  final IconData backIcon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
    key: const ValueKey('analytics'),
    onPressed: onPressed,
    icon: Icon(showing ? backIcon : Icons.show_chart_rounded, size: 22),
    label: Text(
      context.watch<LanguageService>().translate(
        showing ? backLabel : 'win_analytics',
      ),
    ),
    style: sheetButton(
      background: sheetYellow,
      foreground: sheetInk,
      height: 48,
      fontSize: 18,
      padding: const EdgeInsets.symmetric(horizontal: 22),
    ).copyWith(shape: const WidgetStatePropertyAll(StadiumBorder())),
  );
}
