import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/player_cards.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/game_flow/tracking/tracking_dialogs.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// Every player is a card; a tap turns it face up and deals them in.
class PhaseOneScreen extends StatefulWidget {
  const PhaseOneScreen({super.key});

  @override
  State<PhaseOneScreen> createState() => _PhaseOneScreenState();
}

class _PhaseOneScreenState extends State<PhaseOneScreen> {
  final PlayerService _playerService = PlayerService();
  List<Player> _allPlayers = [];
  final Set<String> _selectedPlayerIds = {};

  @override
  void initState() {
    super.initState();
    _loadPlayers();
  }

  Future<void> _loadPlayers() async {
    final players = await _playerService.loadPlayers();
    final storedIds = await _playerService.loadSelectedPlayerIds();
    if (!mounted) return;
    // Players deleted since the last game must not count as selected.
    final savedIds = storedIds.intersection({for (final p in players) p.id});

    setState(() {
      _allPlayers = players;
      _selectedPlayerIds.clear();
      if (savedIds.isEmpty && players.length >= 2) {
        // Default to first two if nothing saved
        _selectedPlayerIds.addAll(players.take(2).map((p) => p.id));
        _saveSelection();
      } else {
        _selectedPlayerIds.addAll(savedIds);
        if (savedIds.length != storedIds.length) _saveSelection();
      }
    });
  }

  Future<void> _saveSelection() async {
    await _playerService.saveSelectedPlayerIds(_selectedPlayerIds);
  }

  void _togglePlayer(String id) {
    setState(() {
      if (!_selectedPlayerIds.remove(id)) _selectedPlayerIds.add(id);
    });
    _saveSelection();
  }

  /// A new player is dealt in straight away.
  Future<void> _addPlayer() async {
    final player = await showAddPlayerSheet(
      context,
      playerService: _playerService,
      activeIds: {for (final p in _allPlayers) p.id},
    );
    if (player == null || !mounted) return;
    setState(() {
      _allPlayers = [..._allPlayers, player];
      _selectedPlayerIds.add(player.id);
    });
    _saveSelection();
  }

  Future<void> _startGame() async {
    final players = _allPlayers
        .where((p) => _selectedPlayerIds.contains(p.id))
        .toList();
    if (players.length < 2) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => PhaseTwoTrackingScreen(selectedPlayers: players),
      ),
    );
    // Players can also be created during the game.
    if (mounted) _loadPlayers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sheetInk,
      // The new player sheet handles the keyboard; the cards stay put.
      resizeToAvoidBottomInset: false,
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
                // Short, wide screens keep the button beside the title.
                final wide = box.maxHeight < 520 && box.maxWidth >= 600;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Column(
                      children: [
                        SheetTopBar(
                          title: context.watch<LanguageService>().translate(
                            'select_players',
                          ),
                          action: wide ? _startButton(height: 48) : null,
                        ),
                        Expanded(child: _cards()),
                        if (!wide)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                            child: SizedBox(
                              width: double.infinity,
                              child: _startButton(),
                            ),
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

  Widget _startButton({double height = 58}) {
    final tr = context.watch<LanguageService>().translate;
    final count = _selectedPlayerIds.length;
    final ready = count >= 2;
    return ElevatedButton(
      key: const ValueKey('start-game'),
      onPressed: ready ? _startGame : null,
      // Until then the button says what is missing, so it stays readable.
      style: sheetButton(background: sheetRed, height: height).copyWith(
        backgroundColor: WidgetStatePropertyAll(ready ? sheetRed : sheetInk),
        foregroundColor: WidgetStatePropertyAll(
          ready ? Colors.white : cardBackText,
        ),
      ),
      child: Text(
        ready
            ? tr('select_start').replaceAll('{n}', '$count')
            : tr('select_min'),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _cards() {
    final language = context.watch<LanguageService>();
    return PlayerCardGrid(
      cardHeight: (scaler) => 100 + scaler.scale(72),
      itemCount: _allPlayers.isEmpty ? 0 : _allPlayers.length + 1,
      itemBuilder: (context, index) {
        if (index == _allPlayers.length) {
          return NewPlayerCard(
            key: const ValueKey('new-player'),
            label: language.translate('select_new_player'),
            onTap: _addPlayer,
          );
        }
        final player = _allPlayers[index];
        final dealtIn = _selectedPlayerIds.contains(player.id);
        final wins = language.winCount(player.wins);
        Widget side(bool faceUp) => PlayerCardSide(
          name: player.name,
          wins: wins,
          suit: playerSuit(index),
          faceUp: faceUp,
          onTap: () => _togglePlayer(player.id),
        );
        // Face up for someone who plays, face down for someone who does not.
        return MergeSemantics(
          key: ValueKey('player-${player.id}'),
          child: Semantics(
            button: true,
            selected: dealtIn,
            label: '${player.name}, $wins',
            child: TurningCard(
              faceUp: dealtIn,
              front: side(true),
              back: side(false),
            ),
          ),
        );
      },
    );
  }
}
