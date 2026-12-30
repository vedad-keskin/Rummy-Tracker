import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/game_flow/tracking/tracking_dialogs.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// The roster as cards. A tap turns a card over; its back can change the name
/// or delete the player.
class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends State<PlayersScreen> {
  final PlayerService _playerService = PlayerService();
  final GameStateService _gameStateService = GameStateService();
  final ScrollController _scroll = ScrollController();
  List<Player> _players = [];

  /// The one card that lies on its face.
  String? _turnedId;

  @override
  void initState() {
    super.initState();
    _loadPlayers();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadPlayers() async {
    final players = await _playerService.loadPlayers();
    if (mounted) setState(() => _players = players);
  }

  void _turn(String? id) => setState(() => _turnedId = id);

  Future<void> _add() async {
    final player = await showAddPlayerSheet(
      context,
      playerService: _playerService,
      activeIds: {for (final p in _players) p.id},
    );
    if (player == null || !mounted) return;
    setState(() {
      _players = [..._players, player];
      _turnedId = null;
    });
    // New players come last; bring the card into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _rename(Player player) async {
    final name = await showPaperSheet<String>(
      context,
      builder: (_) => _RenameSheet(
        player: player,
        taken: {
          for (final p in _players)
            if (p.id != player.id) p.name.toLowerCase(),
        },
      ),
    );
    if (name == null || !mounted) return;
    final players = name == player.name
        ? _players
        : await _playerService.updatePlayer(_players, player.id, name);
    if (!mounted) return;
    setState(() {
      _players = players;
      _turnedId = null;
    });
  }

  Future<void> _delete(Player player) async {
    final language = context.read<LanguageService>();
    String fill(String key) => language
        .translate(key)
        .replaceAll('{name}', player.name)
        .replaceAll('{wins}', language.winCount(player.wins));

    if (_players.length <= 1) {
      await showPaperSheet<void>(
        context,
        builder: (sheetContext) => PaperSheet(
          title: fill('players_keep_title'),
          message: fill('players_keep_message'),
          children: [
            ElevatedButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              style: sheetButton(background: sheetInk),
              child: Text(fill('sheet_done')),
            ),
          ],
        ),
      );
      return;
    }
    final game = await _gameStateService.loadOpenGame();
    // A second tap while loading must not ask twice.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final playing = game?.players.any((p) => p.id == player.id) ?? false;
    final endsGame = playing && game!.players.length <= 2;
    final confirmed = await confirmTrackingAction(
      context,
      title: fill('players_delete_title'),
      message: [
        if (playing)
          fill(endsGame ? 'players_delete_ends' : 'players_delete_playing'),
        fill(
          player.wins == 0 ? 'players_delete_message' : 'players_delete_wins',
        ),
      ].join(' '),
      confirmLabel: fill('players_delete'),
      cancelLabel: fill('players_keep'),
    );
    if (!confirmed || !mounted) return;
    final players = await _playerService.removePlayer(_players, player.id);
    if (endsGame) await _gameStateService.clearGameState();
    if (!mounted) return;
    setState(() {
      _players = players;
      _turnedId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    return Scaffold(
      backgroundColor: sheetInk,
      // The sheets handle the keyboard; the cards stay put.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          const Positioned.fill(child: TableBackground()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  children: [
                    SheetTopBar(
                      title: language.translate('players'),
                      action: IconButton(
                        key: const ValueKey('add-player'),
                        onPressed: _add,
                        tooltip: language.translate('sheet_add_player'),
                        icon: const Icon(Icons.add_rounded, size: 26),
                        style: sheetRoundButton(),
                      ),
                    ),
                    Expanded(
                      child: PlayerCardGrid(
                        controller: _scroll,
                        cardHeight: (scaler) => 180 + scaler.scale(26),
                        itemCount: _players.isEmpty ? 0 : _players.length + 1,
                        itemBuilder: (context, index) =>
                            index == _players.length
                            ? NewPlayerCard(
                                key: const ValueKey('new-player'),
                                label: language.translate('select_new_player'),
                                onTap: _add,
                              )
                            : _card(language, index),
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

  Widget _card(LanguageService language, int index) {
    final player = _players[index];
    final wins = language.winCount(player.wins);
    return TurningCard(
      key: ValueKey('player-${player.id}'),
      faceUp: _turnedId != player.id,
      front: MergeSemantics(
        child: Semantics(
          button: true,
          label: '${player.name}, $wins',
          hint: language.translate('players_card_hint'),
          child: PlayerCardSide(
            name: player.name,
            wins: wins,
            suit: playerSuit(index),
            faceUp: true,
            suitSize: 76,
            onTap: () => _turn(player.id),
          ),
        ),
      ),
      back: _CardActions(
        name: player.name,
        onRename: () => _rename(player),
        onDelete: () => _delete(player),
        onTurnBack: () => _turn(null),
      ),
    );
  }
}

class _CardActions extends StatelessWidget {
  const _CardActions({
    required this.name,
    required this.onRename,
    required this.onDelete,
    required this.onTurnBack,
  });

  final String name;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onTurnBack;

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<LanguageService>().translate;
    Widget label(String key) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(tr(key), maxLines: 1, softWrap: false),
    );
    ButtonStyle filled(Color background, Color foreground) => sheetButton(
      background: background,
      foreground: foreground,
      height: 48,
      fontSize: 17,
      padding: const EdgeInsets.symmetric(horizontal: 6),
    );
    return CardStock(
      faceUp: false,
      onTap: onTurnBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sheetText(20, color: sheetPaper, height: 1.1),
              ),
            ),
          ),
          const SizedBox(height: 2),
          ElevatedButton(
            key: const ValueKey('card-rename'),
            onPressed: onRename,
            style: filled(sheetPaper, sheetInk),
            child: label('players_rename'),
          ),
          const SizedBox(height: 6),
          ElevatedButton(
            key: const ValueKey('card-delete'),
            onPressed: onDelete,
            style: filled(sheetRed, Colors.white),
            child: label('sheet_delete'),
          ),
          TextButton(
            key: const ValueKey('card-turn-back'),
            onPressed: onTurnBack,
            style: TextButton.styleFrom(
              foregroundColor: sheetPaper,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: sheetText(16, weight: FontWeight.w600),
            ),
            child: label('players_turn_back'),
          ),
        ],
      ),
    );
  }
}

/// Pops with the new name once it is not empty and not taken.
class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.player, required this.taken});

  final Player player;
  final Set<String> taken;

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _name = TextEditingController(text: widget.player.name)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.player.name.length,
    );
  final _focus = FocusNode();
  bool _taken = false;

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty && !widget.taken.contains(name.toLowerCase())) {
      Navigator.of(context).pop(name);
      return;
    }
    setState(() => _taken = name.isNotEmpty);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<LanguageService>().translate;
    return PaperSheet(
      title: tr('players_rename'),
      children: [
        PaperNameField(
          controller: _name,
          focusNode: _focus,
          autofocus: true,
          taken: _taken,
          onChanged: () {
            if (_taken) setState(() => _taken = false);
          },
          onSubmitted: _submit,
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _submit,
          style: sheetButton(background: sheetInk),
          child: Text(tr('players_save_name')),
        ),
        const SizedBox(height: 4),
        PaperTextButton(
          label: tr('sheet_cancel'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
