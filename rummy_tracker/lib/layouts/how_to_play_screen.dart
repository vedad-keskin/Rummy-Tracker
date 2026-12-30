import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/components/card_spin_route.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/game_flow/tracking/score_sheet.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// A game from start to finish in picture steps: swipe, or use the buttons.
/// The pictures are made of the app's own cards and score sheet.
class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key});

  static const _steps = [
    ('pick', _PickPicture()),
    ('write', _SheetPicture(typing: true)),
    ('win', _WinPicture()),
    ('lead', _SheetPicture()),
    ('fix', _SheetPicture(fixing: true)),
    ('players', _PlayersPicture()),
    ('finish', _FinishPicture()),
    ('pause', _PausePicture()),
  ];

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  static const _steps = HowToPlayScreen._steps;
  final _pages = PageController();
  int _step = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int step) {
    if (step == _steps.length) {
      Navigator.pop(context);
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(step);
    } else {
      _pages.animateToPage(
        step,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    }
  }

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
              builder: (context, box) {
                final wide = box.maxWidth >= 560 && box.maxHeight < 600;
                final count = Semantics(
                  liveRegion: true,
                  child: Text(
                    language
                        .translate('help_count')
                        .replaceAll('{n}', '${_step + 1}')
                        .replaceAll('{total}', '${_steps.length}'),
                    textAlign: TextAlign.center,
                    style: sheetText(
                      17,
                      weight: FontWeight.w600,
                      color: sheetMuted,
                    ),
                  ),
                );
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 900 : 560),
                    child: Column(
                      children: [
                        SheetTopBar(title: language.translate('rules_title')),
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: sheetPaper,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x73001A26),
                                  blurRadius: 24,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                Expanded(
                                  child: PageView.builder(
                                    controller: _pages,
                                    onPageChanged: (step) =>
                                        setState(() => _step = step),
                                    itemCount: _steps.length,
                                    itemBuilder: (context, index) {
                                      final (key, picture) = _steps[index];
                                      return _Step(
                                        key: ValueKey('help-$key'),
                                        title: language.translate('help_$key'),
                                        text: language.translate(
                                          'help_${key}_text',
                                        ),
                                        picture: picture,
                                        wide: wide,
                                      );
                                    },
                                  ),
                                ),
                                if (!wide)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      6,
                                      16,
                                      14,
                                    ),
                                    child: count,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        _buttons(language, wide ? count : null),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// On short screens the step [count] lies between the buttons.
  Widget _buttons(LanguageService language, Widget? count) {
    final height = count == null ? 58.0 : 48.0;
    final last = _step == _steps.length - 1;
    Widget label(String key) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(language.translate(key)));
    return Padding(
      padding: EdgeInsets.fromLTRB(12, count == null ? 14 : 8, 12, 10),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: ElevatedButton(
              key: const ValueKey('help-back'),
              onPressed: _step == 0 ? null : () => _go(_step - 1),
              style:
                  sheetButton(
                    background: sheetInk,
                    height: height,
                    fontSize: 19,
                  ).copyWith(
                    // Stays readable on every background.
                    backgroundColor: const WidgetStatePropertyAll(sheetInk),
                    foregroundColor: WidgetStatePropertyAll(
                      Colors.white.withValues(alpha: _step == 0 ? 0.4 : 1),
                    ),
                  ),
              child: label('sheet_back'),
            ),
          ),
          if (count == null)
            const SizedBox(width: 10)
          else
            Container(
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sheetPaper,
                borderRadius: BorderRadius.circular(10),
              ),
              child: count,
            ),
          Expanded(
            flex: count == null ? 4 : 3,
            child: ElevatedButton(
              key: const ValueKey('help-next'),
              onPressed: () => _go(_step + 1),
              style: sheetButton(
                background: sheetYellow,
                foreground: sheetInk,
                height: height,
                fontSize: 21,
              ),
              child: label(last ? 'help_done' : 'sheet_next'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A title, a large picture and a few words; the picture is on the left when
/// [wide]. Only very large text has to scroll.
class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.title,
    required this.text,
    required this.picture,
    required this.wide,
  });

  final String title;
  final String text;
  final Widget picture;
  final bool wide;

  Widget _scene(double height) {
    // This sheet goes on below the picture.
    final cutOff = picture is _PlayersPicture;
    return ExcludeSemantics(
      child: IgnorePointer(
        // A drawing: its lettering does not follow the text size.
        child: MediaQuery.withNoTextScaling(
          child: Container(
            height: height,
            padding: EdgeInsets.fromLTRB(16, 16, 16, cutOff ? 0 : 16),
            alignment: cutOff ? Alignment.bottomCenter : Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: const RadialGradient(
                radius: 1.1,
                colors: [Color(0xFF12616B), Color(0xFF083843)],
              ),
            ),
            child: FittedBox(child: picture),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final align = wide ? TextAlign.start : TextAlign.center;
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        textAlign: align,
        style: sheetText(wide ? 27 : 31, height: 1.1),
      ),
    );
    final words = Text(
      text,
      textAlign: align,
      style: sheetText(wide ? 18 : 20, weight: FontWeight.w500, height: 1.4),
    );
    return LayoutBuilder(
      builder: (context, box) {
        Widget column(EdgeInsets padding, List<Widget> children) =>
            SingleChildScrollView(
              primary: false,
              padding: padding,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: box.maxHeight - padding.vertical,
                ),
                child: Column(
                  // Title and picture keep their place from step to step.
                  mainAxisAlignment: wide
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            );
        if (!wide) {
          final top = (box.maxHeight * 0.05).clamp(16.0, 40.0);
          return column(EdgeInsets.fromLTRB(14, top, 14, 8), [
            heading,
            const SizedBox(height: 18),
            _scene((box.maxHeight * 0.52).clamp(190, 460)),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: words,
            ),
          ]);
        }
        return Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 0, 10),
                child: _scene(box.maxHeight - 20),
              ),
            ),
            Expanded(
              child: column(const EdgeInsets.fromLTRB(20, 12, 18, 12), [
                heading,
                const SizedBox(height: 8),
                words,
              ]),
            ),
          ],
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Pictures

/// Shows where to tap.
class _Finger extends StatelessWidget {
  const _Finger();

  @override
  Widget build(BuildContext context) => const Icon(
    Icons.touch_app_rounded,
    size: 58,
    color: Colors.white,
    shadows: [
      Shadow(color: Color(0xE6000F19), blurRadius: 3),
      Shadow(color: Color(0xB3000F19), blurRadius: 10, offset: Offset(0, 3)),
    ],
  );
}

/// Two cards are in the game, the third is about to be turned over.
class _PickPicture extends StatelessWidget {
  const _PickPicture();

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    Widget card(int index, String name, int wins, {bool faceUp = true}) =>
        SizedBox(
          width: 116,
          height: 164,
          child: PlayerCardSide(
            name: name,
            wins: language.winCount(wins),
            suit: playerSuit(index),
            faceUp: faceUp,
            onTap: () {},
          ),
        );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          spacing: 12,
          children: [
            card(0, 'Said', 2),
            card(1, 'Iman', 1),
            card(2, 'Vedo', 0, faceUp: false),
          ],
        ),
        const Positioned(right: -10, bottom: 38, child: _Finger()),
      ],
    );
  }
}

/// The sheet after three rounds, or while one is written or corrected.
class _SheetPicture extends StatelessWidget {
  const _SheetPicture({this.typing = false, this.fixing = false});

  final bool typing;
  final bool fixing;

  static final _players = [
    Player(id: 's', name: 'Said'),
    Player(id: 'i', name: 'Iman'),
    Player(id: 'v', name: 'Vedo'),
  ];
  static const _rounds = [
    {'s': 35, 'i': -40, 'v': 12},
    {'s': 18, 'i': 24, 'v': -140},
    {'s': -40, 'i': 15, 'v': 47},
  ];

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    // Said and Iman have their points of the third round, Vedo is next.
    final counted = [
      ..._rounds.take(2),
      if (typing) const {'s': -40, 'i': 15} else _rounds[2],
    ];
    final totals = {
      for (final player in _players)
        player.id: counted.fold(0, (sum, r) => sum + (r[player.id] ?? 0)),
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: 312,
          height: 242,
          child: ScoreSheet(
            players: _players,
            totals: totals,
            ranks: {
              for (final MapEntry(key: id, value: total) in totals.entries)
                id: scoreRank(totals.values, total),
            },
            rounds: typing ? _rounds.sublist(0, 2) : _rounds,
            draft: typing ? const {'s': '-40', 'i': '15', 'v': ''} : null,
            activeRound: typing
                ? 2
                : fixing
                ? 1
                : null,
            activePlayerId: typing
                ? 'i'
                : fixing
                ? 's'
                : null,
            activeText: typing ? '15' : '18',
            placeLabel: language.place,
            roundLabel: '',
          ),
        ),
        if (fixing) const Positioned(left: 92, top: 162, child: _Finger()),
      ],
    );
  }
}

/// The three keys for whoever wins the round.
class _WinPicture extends StatelessWidget {
  const _WinPicture();

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    return Row(
      spacing: 10,
      children: [
        for (final (label, score) in const [
          ('sheet_win', -40),
          ('sheet_hand', -140),
          ('sheet_rummy', -500),
        ])
          Container(
            width: 104,
            height: 96,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: sheetRed,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x80000F19),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    language.translate(label),
                    style: sheetText(21, color: Colors.white, height: 1.2),
                  ),
                  Text(
                    sheetScore(score),
                    style: sheetText(32, color: Colors.white, height: 1.1),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The top of the tracking page, with the players button ringed.
class _PlayersPicture extends StatelessWidget {
  const _PlayersPicture();

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, {bool ringed = false}) => Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: sheetInk,
        border: ringed ? Border.all(color: sheetYellow, width: 4) : null,
      ),
      child: Icon(icon, color: Colors.white, size: 26),
    );
    return SizedBox(
      width: 312,
      height: 250,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Only the head of the sheet; the rest is below the picture.
          const Positioned(
            top: 66,
            left: 0,
            right: 0,
            height: 184,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: 242,
                child: _SheetPicture(),
              ),
            ),
          ),
          Row(
            children: [
              button(Icons.close_rounded),
              Expanded(
                child: Text(
                  context
                      .watch<LanguageService>()
                      .translate('sheet_round')
                      .replaceAll('{n}', '4'),
                  textAlign: TextAlign.center,
                  style: sheetText(28, color: Colors.white),
                ),
              ),
              button(Icons.person_add_alt_1_rounded, ringed: true),
            ],
          ),
          const Positioned(right: -12, top: 30, child: _Finger()),
        ],
      ),
    );
  }
}

const _cardSize = Size(136, 190);

/// [front] on two cards that stick out behind it.
class _Fan extends StatelessWidget {
  const _Fan({required this.behind, required this.front});

  final Widget behind;
  final Widget front;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 290,
    height: 206,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final side in [-1, 1])
          Transform.translate(
            offset: Offset(62.0 * side, 8),
            child: Transform.rotate(
              angle: 0.17 * side,
              child: Transform.scale(scale: 0.88, child: behind),
            ),
          ),
        front,
      ],
    ),
  );
}

class _Paper extends StatelessWidget {
  const _Paper({this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    width: _cardSize.width,
    height: _cardSize.height,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: sheetPaper,
      borderRadius: BorderRadius.circular(10),
      boxShadow: const [
        BoxShadow(
          color: Color(0x80000F19),
          blurRadius: 14,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );
}

/// Corner mark, a large suit and a few words, as on the cards in the app.
class _CardFace extends StatelessWidget {
  const _CardFace({
    required this.mark,
    required this.suit,
    required this.label,
  });

  final String mark;
  final int suit;
  final String label;

  @override
  Widget build(BuildContext context) => _Paper(
    child: Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Row(
            spacing: 4,
            children: [
              Text(mark, style: sheetText(20, color: sheetRed, height: 1)),
              CustomPaint(
                size: const Size.square(14),
                painter: SuitPainter(suit, sheetRed),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: CustomPaint(
              size: const Size.square(74),
              painter: SuitPainter(suit, sheetRed),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: sheetText(22, height: 1.1),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The winner's card on top of the pack.
class _FinishPicture extends StatelessWidget {
  const _FinishPicture();

  @override
  Widget build(BuildContext context) => _Fan(
    behind: const CardBack(size: _cardSize),
    front: _CardFace(
      mark: '1',
      suit: playerSuit(2),
      label: context
          .watch<LanguageService>()
          .translate('win_one')
          .replaceAll('{names}', 'Vedo'),
    ),
  );
}

/// The middle card of the menu while a game is saved.
class _PausePicture extends StatelessWidget {
  const _PausePicture();

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      _Fan(
        behind: const _Paper(),
        front: _CardFace(
          mark: 'A',
          suit: 0,
          label: context
              .watch<LanguageService>()
              .translate('menu_continue')
              .replaceAll('{n}', '4'),
        ),
      ),
      const Positioned(right: 58, bottom: 44, child: _Finger()),
    ],
  );
}
