import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rummy_tracker/background.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/layouts/how_to_play_screen.dart';
import 'package:rummy_tracker/layouts/menu_intro.dart';
import 'package:rummy_tracker/layouts/table_picker_screen.dart';
import 'package:rummy_tracker/players_section/players_screen.dart';
import 'package:rummy_tracker/ranking_section/ranking_screen.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/components/card_spin_route.dart';
import 'package:rummy_tracker/components/team_credits_dialog.dart';
import 'package:rummy_tracker/components/language_switch.dart';
import 'package:rummy_tracker/components/how_to_play_button.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/components/studio_mark.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/game_flow/phase_one_selection.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key, this.intro = kAlwaysCompleteAnimation});

  /// Runs once when the app starts; see [IntroLogo] and [IntroDeal].
  final Animation<double> intro;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  final GameStateService _gameStateService = GameStateService();
  final PlayerService _playerService = PlayerService();

  /// The round a saved game continues with, or null without one.
  int? _savedRound;

  /// Where each card lies, and the card that is away as an open page.
  final _places = {for (final card in _Card.values) card: GlobalKey()};
  _Card? _away;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs again each time the menu comes back to the front.
    if (ModalRoute.isCurrentOf(context) ?? true) _refreshSavedRound();
  }

  Future<void> _refreshSavedRound() async {
    final game = await _loadSavedGame();
    final round = game == null ? null : game.state.rounds.length + 1;
    if (mounted && round != _savedRound) setState(() => _savedRound = round);
  }

  /// The unfinished game, if at least two of its players still exist.
  Future<({GameState state, List<Player> players})?> _loadSavedGame() async {
    final state = await _gameStateService.loadGameState();
    if (state == null || !state.hasGameInProgress) return null;
    final players = (await _playerService.loadPlayers())
        .where((player) => state.selectedPlayerIds.contains(player.id))
        .toList();
    return players.length < 2 ? null : (state: state, players: players);
  }

  Future<void> _play() async {
    final game = await _loadSavedGame();
    // A second tap while loading must not open the game twice.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _open(
      _Card.play,
      game == null
          ? const PhaseOneScreen()
          : PhaseTwoTrackingScreen(
              selectedPlayers: game.players,
              savedState: game.state,
            ),
    );
  }

  /// The tapped card spins around and becomes [page]; see [CardSpinRoute].
  Future<void> _open(_Card card, Widget page) async {
    if (_away != null) return;
    final route = CardSpinRoute<void>(
      page: page,
      origin: _places[card]!,
      tilt: card.tilt,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      card: (context, width) => _menuCard(context, card, width / card.width),
      cover: card == _Card.play
          ? null
          : (
              origin: _places[_Card.play]!,
              card: (context, width) =>
                  _menuCard(context, _Card.play, width / _Card.play.width),
            ),
    );
    // The hand shows a gap while the card is away.
    setState(() => _away = card);
    void putBack() {
      if (mounted && _away == card) setState(() => _away = null);
    }

    unawaited(Navigator.push(context, route));
    // In the very frame the spin ends, or the card would blink.
    route.animation?.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) putBack();
    });
    await route.completed;
    putBack();
  }

  void _showEasterEgg() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.read<LanguageService>().translate('about_app'),
      barrierColor: Colors.black87,
      transitionDuration: Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 150 : 220,
      ),
      pageBuilder: (context, anim1, anim2) => const TeamCreditsDialog(),
      transitionBuilder: (context, anim1, anim2, child) {
        return FadeTransition(opacity: anim1, child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: launchColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: IntroFade.table(
              intro: widget.intro,
              child: const TableBackground(),
            ),
          ),
          SafeArea(
            child: AnimatedBuilder(
              animation: widget.intro,
              builder: (context, child) => AbsorbPointer(
                absorbing: !widget.intro.isCompleted,
                child: child,
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide =
                      box.maxWidth > box.maxHeight && box.maxWidth > 560;
                  return SingleChildScrollView(
                    // Only tiny windows are shorter than this and scroll.
                    child: SizedBox(
                      height: math.max(box.maxHeight, wide ? 250 : 400),
                      child: wide ? _wideLayout(box.maxWidth) : _tallLayout(),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tallLayout() => Column(
    children: [
      _topBar(),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = _fanScale(box.maxWidth, box.maxHeight * 0.62);
            final logo = math.min(
              box.maxHeight - _fanSize.height * scale - 24,
              math.min(box.maxWidth * 0.73, 420.0),
            );
            return Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [_logo(math.max(0, logo)), _cards(scale)],
            );
          },
        ),
      ),
      _footer(),
    ],
  );

  /// Landscape: the logo and controls stand beside the cards.
  Widget _wideLayout(double width) => Row(
    children: [
      SizedBox(
        width: width * 0.44,
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Center(
                  child: _logo(math.min(box.biggest.shortestSide, 420)),
                ),
              ),
            ),
            _footer(),
          ],
        ),
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: _cards(_fanScale(box.maxWidth - 16, box.maxHeight - 24)),
          ),
        ),
      ),
    ],
  );

  Widget _topBar() => IntroFade.controls(
    intro: widget.intro,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: HowToPlayButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const HowToPlayScreen(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const LanguageSwitch(),
        ],
      ),
    ),
  );

  Widget _logo(double size) => IntroLogo(
    intro: widget.intro,
    child: Image.asset(
      menuLogo,
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Rummy Tracker',
    ),
  );

  static const _fanSize = Size(390, 272);

  static double _fanScale(double width, double height) => math.max(
    0,
    math.min(1.6, math.min(width / _fanSize.width, height / _fanSize.height)),
  );

  /// The hand of cards: Players and Ranking behind, Play in front.
  Widget _cards(double scale) {
    Widget place(_Card card, {double? left, double? right, double top = 0}) =>
        Positioned(
          left: left == null ? null : left * scale,
          right: right == null ? null : right * scale,
          top: top * scale,
          child: IntroDeal(
            intro: widget.intro,
            turn: card.index,
            side: card.tilt.sign.toInt(),
            child: Transform.rotate(
              key: _places[card],
              angle: card.tilt,
              child: Opacity(
                opacity: _away == card ? 0 : 1,
                child: IntroTurn(
                  intro: widget.intro,
                  turn: card.index,
                  front: _menuCard(context, card, scale),
                  back: CardBack(size: card.size * scale),
                ),
              ),
            ),
          ),
        );
    return SizedBox.fromSize(
      size: _fanSize * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          place(_Card.players, left: 6, top: 34),
          place(_Card.ranking, right: 6, top: 34),
          place(_Card.play, left: 104),
        ],
      ),
    );
  }

  Widget _menuCard(BuildContext context, _Card card, double scale) {
    final tr = context.watch<LanguageService>().translate;
    final round = _savedRound;
    return _MenuCard(
      key: ValueKey('menu-${card.name}'),
      card: card,
      scale: scale,
      label: switch (card) {
        _Card.players => tr('players'),
        _Card.ranking => tr('ranking'),
        _Card.play when round != null => tr(
          'menu_continue',
        ).replaceAll('{n}', '$round'),
        _Card.play => tr('menu_play'),
      },
      onTap: switch (card) {
        _Card.players => () => _open(card, const PlayersScreen()),
        _Card.ranking => () => _open(card, const RankingScreen()),
        _Card.play => _play,
      },
    );
  }

  Widget _footer() {
    final backgrounds = context.watch<BackgroundService>();
    final tr = context.watch<LanguageService>().translate;
    return IntroFade.controls(
      intro: widget.intro,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              key: const ValueKey('change-background'),
              tooltip: '${tr('table_title')}: ${tr(backgrounds.table.nameKey)}',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const TablePickerScreen(),
                ),
              ),
              icon: const Icon(Icons.palette_outlined, size: 22),
              style: sheetRoundButton(),
            ),
            // Studio branding / credits trigger
            GestureDetector(
              key: const ValueKey('app-credits'),
              behavior: HitTestBehavior.opaque,
              onLongPress: _showEasterEgg,
              child: Semantics(
                label: 'Nightfall Studio',
                child: const SizedBox(
                  width: 104,
                  height: 48,
                  child: Center(child: StudioMark()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Card {
  players('K', 2, CrossAxisAlignment.start, Size(158, 222), -7),
  ranking('Q', 3, CrossAxisAlignment.end, Size(158, 222), 7),
  play('A', 0, CrossAxisAlignment.center, Size(182, 264), 0);

  const _Card(this.rank, this.suit, this.alignment, this.size, this.degrees);

  final String rank;
  final int suit;
  final CrossAxisAlignment alignment;
  final Size size;
  final double degrees;

  double get width => size.width;
  double get tilt => degrees * math.pi / 180;
}

/// A playing card that opens a page. The two cards behind keep their content
/// along the outer edge, clear of the card in front.
class _MenuCard extends StatelessWidget {
  const _MenuCard({
    super.key,
    required this.card,
    required this.scale,
    required this.label,
    required this.onTap,
  });

  final _Card card;
  final double scale;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final _Card(:rank, :suit, :alignment) = card;
    final front = alignment == CrossAxisAlignment.center;
    final color = suit == 0 || suit == 3 ? sheetRed : sheetInk;
    final side = alignment == CrossAxisAlignment.start
        ? Alignment.centerLeft
        : alignment == CrossAxisAlignment.end
        ? Alignment.centerRight
        : Alignment.center;
    final radius = BorderRadius.circular(12 * scale);
    Widget symbol(double size) => CustomPaint(
      size: Size.square(size * scale),
      painter: SuitPainter(suit, color),
    );

    return MergeSemantics(
      child: Semantics(
        button: true,
        label: label.replaceAll('\n', ' '),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: const Color(0x80000F19),
                offset: Offset(0, 8 * scale),
                blurRadius: 18 * scale,
              ),
            ],
          ),
          child: Material(
            color: sheetPaper,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              splashColor: color.withValues(alpha: 0.16),
              highlightColor: color.withValues(alpha: 0.08),
              child: ExcludeSemantics(
                child: Container(
                  width: card.size.width * scale,
                  height: card.size.height * scale,
                  padding: EdgeInsets.fromLTRB(12, 10, 12, 14) * scale,
                  child: Column(
                    crossAxisAlignment: alignment,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            rank,
                            textScaler: TextScaler.noScaling,
                            style: sheetText(
                              24 * scale,
                              color: color,
                              height: 1,
                            ),
                          ),
                          SizedBox(width: 4 * scale),
                          symbol(16),
                        ],
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: side,
                          child: symbol(front ? 96 : 44),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          // The tilt moves a side label towards the front card.
                          maxWidth: (front ? 158 : 68) * scale,
                          maxHeight: 120 * scale,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: side,
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: sheetText(
                              (front ? 26 : 18) * math.max(1, scale),
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
