import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/game_flow/game_analytics.dart';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/tracking/score_sheet.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// The score sheet of a finished game, to read only, with its analytics on
/// the other side; wide screens show both at once.
class PastGameScreen extends StatefulWidget {
  const PastGameScreen({super.key, required this.game});

  final PlayedGame game;

  @override
  State<PastGameScreen> createState() => _PastGameScreenState();
}

class _PastGameScreenState extends State<PastGameScreen> {
  bool _analytics = false;

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    final game = widget.game;
    final sheet = ScoreSheet(
      players: game.players,
      totals: game.totals,
      ranks: game.ranks,
      rounds: game.rounds,
      placeLabel: language.place,
      roundLabel: language.translate('sheet_round_word'),
      starts: startingPoints(game.joins),
      startLabel: language.translate('sheet_start'),
    );
    final analytics = Container(
      key: const ValueKey('past-analytics'),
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
      clipBehavior: Clip.antiAlias,
      child: GameAnalytics(
        players: game.players,
        rounds: game.rounds,
        joins: game.joins,
      ),
    );
    return Scaffold(
      backgroundColor: sheetInk,
      body: Stack(
        children: [
          const Positioned.fill(child: TableBackground()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  children: [
                    SheetTopBar(title: language.shortDate(game.finishedAt)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: LayoutBuilder(
                          builder: (context, box) => box.maxWidth >= 600
                              ? Row(
                                  children: [
                                    Expanded(child: sheet),
                                    const SizedBox(width: 12),
                                    Expanded(child: analytics),
                                  ],
                                )
                              : Column(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: TurningCard(
                                          faceUp: !_analytics,
                                          front: sheet,
                                          back: analytics,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    AnalyticsButton(
                                      showing: _analytics,
                                      backLabel: 'past_game_sheet',
                                      backIcon: Icons.table_rows_rounded,
                                      onPressed: () => setState(
                                        () => _analytics = !_analytics,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
