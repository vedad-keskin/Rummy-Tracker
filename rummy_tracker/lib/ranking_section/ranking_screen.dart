import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/game_flow/tracking/tracking_dialogs.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/ranking_section/past_game_screen.dart';
import 'package:rummy_tracker/ranking_section/ranking_stats.dart';

enum _Tab { wins, rate, records }

/// One line of a table: [value] is what counts, [detail] explains it.
typedef _Standing = ({
  Player player,
  int suit,
  int? rank,
  String value,
  String detail,
});

final _line = BorderSide(color: sheetInk.withValues(alpha: 0.18));

/// Podium and table of wins or win rate, records, and all finished games.
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  final PlayerService _playerService = PlayerService();
  final GameHistoryService _history = GameHistoryService();

  /// In roster order, which also gives everyone their suit.
  List<Player> _players = [];
  List<PlayedGame> _games = [];
  _Tab _tab = _Tab.wins;
  bool _tabChanged = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final players = await _playerService.loadPlayers();
    final games = await _history.loadGames();
    if (!mounted) return;
    setState(() {
      _players = players;
      _games = games;
    });
  }

  Future<void> _reset() async {
    final tr = context.read<LanguageService>().translate;
    final confirmed = await confirmTrackingAction(
      context,
      title: tr('ranking_reset_title'),
      message: tr(
        _games.isEmpty ? 'ranking_reset_wins' : 'ranking_reset_message',
      ),
      confirmLabel: tr('ranking_reset'),
      cancelLabel: tr('ranking_reset_keep'),
    );
    if (!confirmed) return;
    await Future.wait([
      _playerService.resetPlayersWins(_players),
      _history.clear(),
    ]);
    if (mounted) await _load();
  }

  /// Best first; players who are level keep their roster order.
  List<_Standing> _standings(LanguageService language) {
    final rates = winRates(_games);
    final byRate = _tab == _Tab.rate;
    // -1 puts players without a game last.
    double score(Player player) {
      if (!byRate) return player.wins.toDouble();
      final rate = rates[player.id];
      return rate == null ? -1 : rate.won / rate.played;
    }

    final order = [for (var i = 0; i < _players.length; i++) i]
      ..sort((a, b) {
        final difference = score(_players[b]).compareTo(score(_players[a]));
        return difference != 0 ? difference : a - b;
      });
    return [
      for (final i in order)
        if (_players[i] case final player)
          (
            player: player,
            suit: playerSuit(i),
            rank: score(player) < 0
                ? null
                : 1 + _players.where((p) => score(p) > score(player)).length,
            value: !byRate
                ? '${player.wins}'
                : rates[player.id] == null
                ? '–'
                : '${(score(player) * 100).round()}%',
            detail: !byRate
                ? language.winWord(player.wins)
                : language
                      .translate('ranking_won_of')
                      .replaceAll('{won}', '${rates[player.id]?.won ?? 0}')
                      .replaceAll(
                        '{played}',
                        '${rates[player.id]?.played ?? 0}',
                      ),
          ),
    ];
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
            bottom: false,
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 700;
                final bottom = 20 + MediaQuery.paddingOf(context).bottom;
                final table = SliverPadding(
                  padding: EdgeInsets.fromLTRB(12, 2, 12, wide ? bottom : 0),
                  sliver: SliverToBoxAdapter(child: _table(language)),
                );
                final past = _pastGames(language, bottom, wide: wide);
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
                    child: Column(
                      children: [
                        SheetTopBar(
                          title: language.translate('ranking'),
                          action: IconButton(
                            key: const ValueKey('reset-wins'),
                            onPressed: _reset,
                            tooltip: language.translate('ranking_reset'),
                            icon: const Icon(
                              Icons.restart_alt_rounded,
                              size: 26,
                            ),
                            style: sheetRoundButton(),
                          ),
                        ),
                        if (_players.isNotEmpty)
                          Expanded(
                            child: wide
                                ? Row(
                                    children: [
                                      Expanded(
                                        child: CustomScrollView(
                                          primary: false,
                                          slivers: [table],
                                        ),
                                      ),
                                      Expanded(
                                        child: CustomScrollView(
                                          primary: false,
                                          slivers: past,
                                        ),
                                      ),
                                    ],
                                  )
                                : CustomScrollView(slivers: [table, ...past]),
                          ),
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

  Widget _table(LanguageService language) {
    final standings = _tab == _Tab.records
        ? const <_Standing>[]
        : _standings(language);
    // Nobody is ahead of anyone before the first win.
    final started = _tab == _Tab.rate
        ? _games.isNotEmpty
        : _players.any((player) => player.wins > 0);
    final onPodium = standings.where((s) => s.rank != null).take(3).toList();
    return Column(
      // From the bottom up, so the shadow of the paper stays under the tabs.
      verticalDirection: VerticalDirection.up,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: _paper(
            const BorderRadius.vertical(bottom: Radius.circular(10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _tab == _Tab.records
                ? _records(language)
                : _tab == _Tab.rate && _games.isEmpty
                ? [_note(language.translate('ranking_rate_empty'))]
                : [
                    if (onPodium.isNotEmpty)
                      _Podium(
                        key: ValueKey(_tab),
                        standings: onPodium,
                        started: started,
                        // The first time the page is still spinning into view.
                        wait: !_tabChanged,
                        place: language.place,
                      ),
                    for (final standing in standings.skip(onPodium.length))
                      _row(language, standing, started: started),
                    if (!started) _note(language.translate('ranking_empty')),
                  ],
          ),
        ),
        Row(
          children: [
            for (final (index, tab) in _Tab.values.indexed) ...[
              if (index > 0) const SizedBox(width: 4),
              Expanded(child: _tabButton(language, tab)),
            ],
          ],
        ),
      ],
    );
  }

  static BoxDecoration _paper(BorderRadius radius) => BoxDecoration(
    color: sheetPaper,
    borderRadius: radius,
    boxShadow: const [
      BoxShadow(
        color: Color(0x73001A26),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
    ],
  );

  Widget _tabButton(LanguageService language, _Tab tab) {
    final selected = tab == _tab;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? sheetPaper : sheetInk,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('tab-${tab.name}'),
            onTap: () => setState(() {
              _tab = tab;
              _tabChanged = true;
            }),
            child: Container(
              height: 48,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  language.translate('ranking_tab_${tab.name}'),
                  style: sheetText(
                    18,
                    color: selected ? sheetInk : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      text,
      style: sheetText(
        17,
        weight: FontWeight.w500,
        color: sheetMuted,
        height: 1.35,
      ),
    ),
  );

  Widget _row(
    LanguageService language,
    _Standing standing, {
    required bool started,
  }) {
    final rank = started ? standing.rank : null;
    return MergeSemantics(
      child: Container(
        key: ValueKey('standing-${standing.player.id}'),
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: _line)),
        child: Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 46),
              child: Text(
                rank == null ? '–' : language.place(rank),
                style: sheetText(18, weight: FontWeight.w600),
              ),
            ),
            Expanded(
              child: Text(
                standing.player.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: sheetText(22, height: 1.1),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(standing.value, style: sheetText(27, height: 1)),
                if (_tab == _Tab.rate && standing.rank != null)
                  Text(
                    standing.detail,
                    style: sheetText(
                      14,
                      weight: FontWeight.w600,
                      color: sheetMuted,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Today's name, or the one from the game for a deleted player.
  String _name(String id) {
    for (final player in _players) {
      if (player.id == id) return player.name;
    }
    for (final game in _games) {
      for (final player in game.players) {
        if (player.id == id) return player.name;
      }
    }
    return '';
  }

  List<Widget> _records(LanguageService language) {
    final tr = language.translate;
    if (_games.isEmpty) return [_note(tr('ranking_records_empty'))];
    Widget record(
      String key,
      String value, [
      Iterable<String>? holders,
    ]) => MergeSemantics(
      child: Container(
        key: ValueKey(key),
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(border: Border(bottom: _line)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(key),
                    style: sheetText(17, weight: FontWeight.w500, height: 1.2),
                  ),
                  if (holders != null)
                    Text(
                      language.joinNames([for (final id in holders) _name(id)]),
                      style: sheetText(20, height: 1.2),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(value, style: sheetText(27, height: 1)),
          ],
        ),
      ),
    );
    final lowest = lowestTotal(_games)!;
    final streak = longestStreak(_games)!;
    final rummies = mostRummies(_games);
    return [
      record('record_lowest', sheetScore(lowest.value), lowest.holders),
      record('record_streak', '${streak.value}', streak.holders),
      record('record_rummies', '${rummies?.value ?? 0}', rummies?.holders),
      record('record_rounds', '${longestGame(_games)}'),
    ];
  }

  List<Widget> _pastGames(
    LanguageService language,
    double bottom, {
    required bool wide,
  }) => [
    SliverPadding(
      // Beside the table, both papers start at the same height.
      padding: EdgeInsets.fromLTRB(16, wide ? 9 : 18, 16, 10),
      sliver: SliverToBoxAdapter(
        child: Semantics(
          header: true,
          child: Text(
            language.translate('past_games'),
            style: sheetText(22, color: Colors.white).copyWith(
              // The heading lies on the background artwork.
              shadows: const [Shadow(color: Color(0xE6000F19), blurRadius: 8)],
            ),
          ),
        ),
      ),
    ),
    SliverPadding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottom),
      sliver: DecoratedSliver(
        decoration: _paper(BorderRadius.circular(10)),
        sliver: _games.isEmpty
            ? SliverToBoxAdapter(
                child: _note(language.translate('past_games_empty')),
              )
            : SliverList.builder(
                itemCount: _games.length,
                itemBuilder: (context, index) => _pastGame(language, index),
              ),
      ),
    ),
  ];

  Widget _pastGame(LanguageService language, int index) {
    final game = _games[index];
    final winners = [
      for (final player in game.players)
        if (game.wonBy(player.id)) _name(player.id),
    ];
    final total = game.totals[game.players.first.id]!;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('past-game-$index'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PastGameScreen(game: game),
              ),
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              decoration: BoxDecoration(
                border: index == 0 ? null : Border(top: _line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          language.shortDate(game.finishedAt),
                          style: sheetText(
                            15,
                            weight: FontWeight.w600,
                            color: sheetMuted,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          language
                              .translate('past_game_won')
                              .replaceAll(
                                '{names}',
                                language.joinNames(winners),
                              ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: sheetText(20, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        sheetScore(total),
                        style: sheetText(
                          21,
                          color: total < 0 ? sheetRedInk : sheetInk,
                        ),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: sheetInk),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first three, second and third beside the winner. Steps follow the
/// place, so players who are level stand equally high.
class _Podium extends StatelessWidget {
  const _Podium({
    super.key,
    required this.standings,
    required this.started,
    required this.wait,
    required this.place,
  });

  final List<_Standing> standings;
  final bool started;
  final bool wait;
  final String Function(int rank) place;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final order = [if (standings.length > 1) 1, 0, if (standings.length > 2) 2];
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: sheetInk, width: 2)),
        ),
        // The steps rise from behind the line.
        child: ClipRect(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 18, 10, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final index in order)
                  Flexible(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 170),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _step(context, standings[index], scaler.scale(1)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(BuildContext context, _Standing standing, double scale) {
    final (height, color) = switch (started ? standing.rank! : 0) {
      1 => (150.0, sheetYellow),
      2 => (112.0, const Color(0xFFC3CCD6)),
      0 => (84.0, const Color(0xFFC3CCD6)),
      _ => (84.0, const Color(0xFFE3A76B)),
    };
    final red = standing.suit == 0 || standing.suit == 3;
    final step = Container(
      width: double.infinity,
      height: height * scale,
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(standing.value, style: sheetText(38, height: 1)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              standing.detail,
              style: sheetText(16, weight: FontWeight.w600, height: 1.2),
            ),
          ),
        ],
      ),
    );
    final column = MergeSemantics(
      child: Semantics(
        label: started ? place(standing.rank!) : null,
        child: Column(
          key: ValueKey('podium-${standing.player.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size.square(22),
              painter: SuitPainter(standing.suit, red ? sheetRed : sheetInk),
            ),
            const SizedBox(height: 4),
            Text(
              standing.player.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: sheetText(20, height: 1.1),
            ),
            const SizedBox(height: 6),
            step,
          ],
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return column;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: Duration(milliseconds: wait ? 1000 : 450),
      curve: Interval(wait ? 0.55 : 0, 1, curve: Curves.easeOutCubic),
      builder: (context, sunk, child) => Transform.translate(
        offset: Offset(0, sunk * height * scale),
        child: child,
      ),
      child: column,
    );
  }
}
