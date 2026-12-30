import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/components/studio_mark.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// The studio's joker. Tapping it turns it over to who made the app.
class TeamCreditsDialog extends StatefulWidget {
  const TeamCreditsDialog({super.key});

  @override
  State<TeamCreditsDialog> createState() => _TeamCreditsDialogState();
}

class _TeamCreditsDialogState extends State<TeamCreditsDialog> {
  static const _cardSize = Size(290, 420);

  final _packageInfo = PackageInfo.fromPlatform();
  bool _showsJoker = true;

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<LanguageService>().translate;
    return Dialog.fullscreen(
      backgroundColor: sheetInk,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const TableBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                // Landscape has room for both sides, and none to waste above.
                final wide =
                    box.maxWidth > box.maxHeight && box.maxWidth >= 560;
                return wide ? _wideLayout(tr) : _tallLayout(tr);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tallLayout(String Function(String) tr) => Column(
    children: [
      SheetTopBar(title: tr('credits_title')),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: _card(
            TurningCard(
              faceUp: _showsJoker,
              front: _side(_joker(), onTap: _turn),
              back: _side(_maker(tr), onTap: _turn),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: sheetInk,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            // Larger text must not take the room of the card itself.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: Text(
                tr('credits_turn'),
                textAlign: TextAlign.center,
                style: sheetText(
                  17,
                  weight: FontWeight.w600,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _wideLayout(String Function(String) tr) => Stack(
    children: [
      Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(72, 12, 72, 16),
          child: Row(
            children: [
              Expanded(child: _card(_side(_joker()))),
              const SizedBox(width: 20),
              Expanded(child: _card(_side(_maker(tr)))),
            ],
          ),
        ),
      ),
      const Positioned(left: 12, top: 8, child: SheetBackButton()),
    ],
  );

  void _turn() => setState(() => _showsJoker = !_showsJoker);

  /// Slides in from below, like a card dealt onto the table.
  Widget _dealt(Widget child) => TweenAnimationBuilder<double>(
    tween: Tween(
      begin: MediaQuery.disableAnimationsOf(context) ? 0 : 1,
      end: 0,
    ),
    duration: const Duration(milliseconds: 550),
    curve: const Cubic(0.2, 0.8, 0.2, 1),
    child: child,
    builder: (context, away, child) => Transform.translate(
      offset: Offset(0, MediaQuery.sizeOf(context).height * away),
      child: Transform.rotate(angle: 0.35 * away, child: child),
    ),
  );

  /// The card is drawn at one size and scaled as a whole, like a picture.
  Widget _card(Widget side) => LayoutBuilder(
    builder: (context, box) {
      final scale = math.min(
        1.5,
        math.min(
          box.maxWidth / _cardSize.width,
          box.maxHeight / _cardSize.height,
        ),
      );
      return Center(
        child: _dealt(
          SizedBox.fromSize(
            size: _cardSize * math.max(0, scale),
            child: FittedBox(
              child: MediaQuery.withNoTextScaling(
                child: SizedBox.fromSize(size: _cardSize, child: side),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _side(Widget child, {VoidCallback? onTap}) {
    final radius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x8C000F19),
            offset: Offset(0, 12),
            blurRadius: 28,
          ),
        ],
      ),
      child: Material(
        color: sheetPaper,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: sheetInk.withValues(alpha: 0.1),
          highlightColor: sheetInk.withValues(alpha: 0.05),
          child: child,
        ),
      ),
    );
  }

  Widget _joker() {
    Widget corner() => ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final letter in 'JOKER'.split(''))
            Text(letter, style: sheetText(21, color: sheetRed, height: 0.95)),
        ],
      ),
    );
    return Stack(
      key: const ValueKey('credits-joker'),
      children: [
        Positioned(left: 15, top: 16, child: corner()),
        Positioned(
          right: 15,
          bottom: 16,
          child: RotatedBox(quarterTurns: 2, child: corner()),
        ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CustomPaint(
                size: Size(206, 150),
                painter: JokerHatPainter(
                  left: sheetRed,
                  middle: sheetYellow,
                  right: sheetInk,
                ),
              ),
              const SizedBox(height: 30),
              // Printed on the card in the same ink as everything else.
              Image.asset(
                StudioMark.asset,
                width: 196,
                color: sheetInk,
                semanticLabel: 'Nightfall Studio',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _maker(String Function(String) tr) => Padding(
    key: const ValueKey('credits-maker'),
    padding: const EdgeInsets.fromLTRB(18, 38, 18, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final suit in [0, 1, 3, 2])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: CustomPaint(
                  size: const Size.square(24),
                  painter: SuitPainter(
                    suit,
                    suit == 0 || suit == 3 ? sheetRed : sheetInk,
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                tr('project_lead'),
                style: sheetText(
                  18,
                  weight: FontWeight.w600,
                  color: sheetMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text('Vedad Keskin', style: sheetText(34, height: 1.1)),
            ],
          ),
        ),
        const Divider(height: 1.5, thickness: 1.5, color: sheetInk),
        const SizedBox(height: 2),
        const Divider(height: 1.5, thickness: 1.5, color: sheetInk),
        const SizedBox(height: 18),
        Text(
          tr('credits_thanks'),
          textAlign: TextAlign.center,
          style: sheetText(19, weight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        FutureBuilder<PackageInfo>(
          future: _packageInfo,
          builder: (context, snapshot) => Text(
            snapshot.hasData
                ? '${tr('credits_version')} ${snapshot.data!.version}'
                : '',
            key: const ValueKey('app-version'),
            textAlign: TextAlign.center,
            style: sheetText(17, weight: FontWeight.w500, color: sheetMuted),
          ),
        ),
      ],
    ),
  );
}
