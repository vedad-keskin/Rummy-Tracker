import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';

/// Frame and quiet text on the navy side of a card.
const cardBackLine = Color(0xFF7F8AA3);
const cardBackText = Color(0xFFC5CBD8);

/// Heart, spade, diamond, club: the colors alternate. A player has the same
/// suit on every page.
int playerSuit(int index) => const [0, 1, 3, 2][index % 4];

/// Cards in as many columns as fit. Text on them grows up to 1.3 times;
/// [cardHeight] gets the scaler that is used.
class PlayerCardGrid extends StatelessWidget {
  const PlayerCardGrid({
    super.key,
    required this.cardHeight,
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
  });

  final double Function(TextScaler scaler) cardHeight;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: GridView.builder(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 210,
          mainAxisExtent: cardHeight(scaler),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      ),
    );
  }
}

/// Turns over between its two sides, or swaps them with reduced motion.
class TurningCard extends StatelessWidget {
  const TurningCard({
    super.key,
    required this.faceUp,
    required this.front,
    required this.back,
  });

  final bool faceUp;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: faceUp ? 1 : 0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320),
    curve: Curves.easeInOut,
    builder: (context, turn, _) =>
        CardTurn(turn: turn, front: front, back: back),
  );
}

/// A card part of the way over, from its back at 0 to its front at 1.
class CardTurn extends StatelessWidget {
  const CardTurn({
    super.key,
    required this.turn,
    required this.front,
    required this.back,
  });

  final double turn;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    // The side that shows swaps while the card is edge-on.
    final showsFront = turn >= 0.5;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY((showsFront ? turn - 1 : turn) * math.pi),
      child: showsFront ? front : back,
    );
  }
}

/// Card stock: cream when [faceUp], navy with a printed frame otherwise.
class CardStock extends StatelessWidget {
  const CardStock({
    super.key,
    required this.faceUp,
    required this.onTap,
    required this.child,
  });

  final bool faceUp;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [
        BoxShadow(
          color: Color(0x80000F19),
          offset: Offset(0, 6),
          blurRadius: 14,
        ),
      ],
    ),
    child: Material(
      color: faceUp ? sheetPaper : sheetInk,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(5),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: faceUp ? Colors.transparent : cardBackLine,
              width: 1.5,
            ),
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// A player's wins, suit and name on card stock.
class PlayerCardSide extends StatelessWidget {
  const PlayerCardSide({
    super.key,
    required this.name,
    required this.wins,
    required this.suit,
    required this.faceUp,
    required this.onTap,
    this.suitSize = 56,
  });

  final String name;
  final String wins;
  final int suit;
  final bool faceUp;
  final VoidCallback onTap;
  final double suitSize;

  @override
  Widget build(BuildContext context) {
    final suitColor = !faceUp
        ? cardBackLine
        : suit == 0 || suit == 3
        ? sheetRed
        : sheetInk;
    return CardStock(
      faceUp: faceUp,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Column(
          children: [
            Text(
              wins,
              maxLines: 1,
              style: sheetText(
                16,
                weight: FontWeight.w600,
                color: faceUp ? sheetMuted : cardBackText,
                height: 1.15,
              ),
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CustomPaint(
                    size: Size.square(suitSize),
                    painter: SuitPainter(suit, suitColor),
                  ),
                ),
              ),
            ),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: sheetText(
                22,
                color: faceUp ? sheetInk : sheetPaper,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An empty place at the table.
class NewPlayerCard extends StatelessWidget {
  const NewPlayerCard({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: Material(
        color: sheetInk,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: const _DashedBorderPainter(),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_rounded, color: sheetPaper, size: 32),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: sheetText(
                      19,
                      weight: FontWeight.w600,
                      color: sheetPaper,
                      height: 1.15,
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

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final border = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(11),
        ),
      );
    final paint = Paint()
      ..color = sheetPaper
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in border.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 12) {
        canvas.drawPath(metric.extractPath(start, start + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
