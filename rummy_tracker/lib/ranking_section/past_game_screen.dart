import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/game_flow/tracking/score_sheet.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// The score sheet of a finished game, to read only.
class PastGameScreen extends StatelessWidget {
  const PastGameScreen({super.key, required this.game});

  final PlayedGame game;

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
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  children: [
                    SheetTopBar(title: language.shortDate(game.finishedAt)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: ScoreSheet(
                          players: game.players,
                          totals: game.totals,
                          ranks: game.ranks,
                          rounds: game.rounds,
                          placeLabel: language.place,
                          roundLabel: language.translate('sheet_round_word'),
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
