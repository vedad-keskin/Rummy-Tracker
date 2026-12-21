import 'dart:async';
import 'package:flutter/material.dart';
import 'package:rummy_tracker/background.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/game_flow/score_validation.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';

class PhaseTwoTrackingScreen extends StatefulWidget {
  final List<Player> selectedPlayers;
  final GameState? savedState;

  const PhaseTwoTrackingScreen({
    super.key,
    required this.selectedPlayers,
    this.savedState,
  });

  @override
  State<PhaseTwoTrackingScreen> createState() => _PhaseTwoTrackingScreenState();
}

class _PhaseTwoTrackingScreenState extends State<PhaseTwoTrackingScreen>
    with TickerProviderStateMixin {
  final List<Map<String, int>> _rounds = [];
  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();
  final ScrollController _roundsVerticalController = ScrollController();
  final Map<String, TextEditingController> _scoreControllers = {};
  int _currentPlayerIndex = 0;
  bool _isInputExpanded = false;
  int? _highlightedPreset;
  Map<String, int>? _currentRound;
  final GameStateService _gameStateService = GameStateService();
  bool _isSyncingScroll = false;
  final List<String> _roundEntryPlayerIds = [];
  bool _isFinishing = false;
  late List<Player> _activePlayers; // Mutable list of players still in the game
  Timer? _longPressTimer;
  final PlayerService _playerService = PlayerService();

  @override
  void initState() {
    super.initState();

    // Initialize mutable players list
    _activePlayers = List.from(widget.selectedPlayers);

    // Load saved state if available
    if (widget.savedState != null) {
      final savedState = widget.savedState!;
      // Saved indices refer to session order, which can differ from roster order.
      final playersById = {
        for (final player in _activePlayers) player.id: player,
      };
      _activePlayers = [
        for (final id in savedState.selectedPlayerIds)
          if (playersById.containsKey(id)) playersById[id]!,
      ];
      _rounds.addAll(savedState.rounds);
      _currentRound = savedState.currentRound;
      final savedIndex = savedState.currentPlayerIndex;
      final currentId =
          savedIndex >= 0 && savedIndex < savedState.selectedPlayerIds.length
          ? savedState.selectedPlayerIds[savedIndex]
          : null;
      final restoredIndex = _activePlayers.indexWhere((p) => p.id == currentId);
      _currentPlayerIndex = restoredIndex < 0 ? 0 : restoredIndex;
      _isInputExpanded = savedState.isInputExpanded;
      if (_isInputExpanded) {
        // Old saves have no sequence: reconstruct it from completed rounds.
        final entryIds = savedState.roundEntryPlayerIds.isNotEmpty
            ? savedState.roundEntryPlayerIds
            : _playerIndicesByScore(
                _getTotals(includeCurrentRound: false),
              ).map((i) => _activePlayers[i].id);
        _roundEntryPlayerIds.addAll({
          ...entryIds.where(playersById.containsKey),
          ..._activePlayers.map((p) => p.id),
        });
      }

      // Initialize controllers with saved scores or defaults
      for (var player in _activePlayers) {
        final savedScore = savedState.scoreControllers[player.id] ?? '0';
        final controller = TextEditingController(text: savedScore);
        _scoreControllers[player.id] = controller;
        controller.addListener(() {
          _updateCurrentRound();
        });
      }
    } else {
      // Initialize fresh controllers
      for (var player in _activePlayers) {
        final controller = TextEditingController(text: '0');
        _scoreControllers[player.id] = controller;
        controller.addListener(() {
          _updateCurrentRound();
        });
      }
    }

    // Set up scroll synchronization
    _verticalController.addListener(_syncPlayersToRounds);
    _roundsVerticalController.addListener(_syncRoundsToPlayers);

    // Save initial state
    if (_isInputExpanded) _updateCurrentRound();
    _saveGameState();
  }

  void _syncPlayersToRounds() {
    if (!_isSyncingScroll && _roundsVerticalController.hasClients) {
      _isSyncingScroll = true;
      _roundsVerticalController.jumpTo(_verticalController.offset);
      _isSyncingScroll = false;
    }
  }

  void _syncRoundsToPlayers() {
    if (!_isSyncingScroll && _verticalController.hasClients) {
      _isSyncingScroll = true;
      _verticalController.jumpTo(_roundsVerticalController.offset);
      _isSyncingScroll = false;
    }
  }

  void _updateCurrentRound() {
    if (!_isInputExpanded) return;

    final Map<String, int> roundScores = {};
    bool hasAnyScore = false;
    final bool wasNull = _currentRound == null;

    for (var player in _activePlayers) {
      final text = _scoreControllers[player.id]!.text;
      if (_scoreError(player.id, text) != null) continue;
      final value = parseScore(text)!;
      roundScores[player.id] = value;
      if (value != 0) {
        hasAnyScore = true;
      }
    }

    // Only create/update current round if at least one score is entered
    if (hasAnyScore) {
      setState(() {
        _currentRound = roundScores;
      });

      // Scroll to right when first score is entered (round column appears)
      if (wasNull) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (_horizontalController.hasClients) {
            _horizontalController.animateTo(
              _horizontalController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } else {
      setState(() {
        _currentRound = null;
      });
    }

    // Save state whenever round is updated
    _saveGameState();
  }

  void _saveGameState() {
    final scoreControllersMap = <String, String>{};
    for (var entry in _scoreControllers.entries) {
      scoreControllersMap[entry.key] = entry.value.text;
    }

    final gameState = GameState(
      selectedPlayerIds: _activePlayers.map((p) => p.id).toList(),
      rounds: _rounds,
      currentRound: _currentRound,
      currentPlayerIndex: _currentPlayerIndex,
      isInputExpanded: _isInputExpanded,
      scoreControllers: scoreControllersMap,
      roundEntryPlayerIds: _roundEntryPlayerIds,
    );

    _gameStateService.saveGameState(gameState);
  }

  bool _isOnLastPlayer() {
    return _roundEntryPlayerIds.isNotEmpty &&
        _activePlayers[_currentPlayerIndex].id == _roundEntryPlayerIds.last;
  }

  String? _scoreError(String id, String text, {int? replacingRound}) =>
      scoreError(text, [
        for (var i = 0; i < _rounds.length; i++)
          if (i != replacingRound) _rounds[i][id] ?? 0,
        if (replacingRound != null && _currentRound != null)
          _currentRound![id] ?? 0,
      ]);

  bool _validateRound() {
    for (var i = 0; i < _activePlayers.length; i++) {
      final id = _activePlayers[i].id;
      if (_scoreError(id, _scoreControllers[id]!.text) != null) {
        setState(() => _currentPlayerIndex = i);
        _saveGameState();
        return false;
      }
    }
    return true;
  }

  Map<String, int> _getTotals({bool includeCurrentRound = true}) {
    final Map<String, int> totals = {};
    for (var player in _activePlayers) {
      totals[player.id] = 0;
    }
    // Add completed rounds
    for (var round in _rounds) {
      round.forEach((playerId, score) {
        // Only include scores for active players
        if (totals.containsKey(playerId)) {
          totals[playerId] = (totals[playerId] ?? 0) + score;
        }
      });
    }
    // Add current round being built (if exists)
    if (includeCurrentRound && _currentRound != null) {
      _currentRound!.forEach((playerId, score) {
        if (totals.containsKey(playerId)) {
          totals[playerId] = (totals[playerId] ?? 0) + score;
        }
      });
    }
    return totals;
  }

  List<int> _playerIndicesByScore(Map<String, int> totals) {
    final newOrder = List.generate(_activePlayers.length, (i) => i);
    newOrder.sort((a, b) {
      final scoreA = totals[_activePlayers[a].id] ?? 0;
      final scoreB = totals[_activePlayers[b].id] ?? 0;
      final comparison = scoreA.compareTo(scoreB);
      return comparison != 0 ? comparison : a.compareTo(b);
    });
    return newOrder;
  }

  void _applyPreset(int value) {
    final currentPlayer = _activePlayers[_currentPlayerIndex];
    setState(() {
      _scoreControllers[currentPlayer.id]!.text = value.toString();
      _highlightedPreset = value;
    });
    // Clear highlight after a short delay
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() {
          _highlightedPreset = null;
        });
      }
    });
  }

  void _addPoint() {
    if (!_validateRound()) return;
    final entryPosition = _roundEntryPlayerIds.indexOf(
      _activePlayers[_currentPlayerIndex].id,
    );

    if (entryPosition >= 0 && entryPosition < _roundEntryPlayerIds.length - 1) {
      setState(() {
        _currentPlayerIndex = _activePlayers.indexWhere(
          (p) => p.id == _roundEntryPlayerIds[entryPosition + 1],
        );
      });
      _saveGameState();

      // Scroll to show the new current player at top
      const double rowHeight = 72.0;
      const double rowMargin = 8.0;
      final displayPosition = _playerIndicesByScore(
        _getTotals(),
      ).indexOf(_currentPlayerIndex);
      final double scrollTarget = displayPosition * (rowHeight + rowMargin);

      Future.delayed(const Duration(milliseconds: 50), () {
        if (_verticalController.hasClients) {
          _verticalController.animateTo(
            scrollTarget.clamp(0, _verticalController.position.maxScrollExtent),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
        if (_roundsVerticalController.hasClients) {
          _roundsVerticalController.animateTo(
            scrollTarget.clamp(
              0,
              _roundsVerticalController.position.maxScrollExtent,
            ),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  void _finishRound() {
    if (!_validateRound()) return;
    final Map<String, int> roundScores = {};

    for (var player in _activePlayers) {
      final value = parseScore(_scoreControllers[player.id]!.text)!;
      roundScores[player.id] = value;
    }

    setState(() {
      _rounds.add(roundScores);
      _isInputExpanded = false;
      _currentRound = null;
      _roundEntryPlayerIds.clear();
      // Reset all scores to 0
      for (var player in _activePlayers) {
        _scoreControllers[player.id]!.text = '0';
      }
    });

    // Save state after round is finished
    _saveGameState();

    // Scroll to top to see the reordering
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_verticalController.hasClients) {
        _verticalController.animateTo(
          0,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
        );
      }
      if (_roundsVerticalController.hasClients) {
        _roundsVerticalController.animateTo(
          0,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _expandInput() {
    final order = _playerIndicesByScore(_getTotals());
    setState(() {
      _roundEntryPlayerIds.addAll(order.map((i) => _activePlayers[i].id));
      _isInputExpanded = true;
      _currentPlayerIndex = order.first;
    });
    _saveGameState();

    // Scroll horizontally to the right to show the new round column
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_horizontalController.hasClients) {
        _horizontalController.animateTo(
          _horizontalController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showRemovePlayerDialog(Player player, int playerIndex) {
    final languageService = context.read<LanguageService>();

    // Don't allow removal if only 2 players remain
    if (_activePlayers.length <= 2) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.warning_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  languageService.translate('minimum_players_required'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'serif',
                    fontWeight: FontWeight.w100,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
          elevation: 10,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1B263B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Text(
          languageService.translate('remove_player'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            fontFamily: 'serif',
          ),
        ),
        content: Text(
          '${languageService.translate('remove')} ${player.name.toUpperCase()} ${languageService.translate('remove_player_confirm')}',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 14,
            fontFamily: 'serif',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              languageService.translate('cancel'),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              languageService.translate('remove'),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) {
        _removePlayer(player, playerIndex);
      }
    });
  }

  void _removePlayer(Player player, int playerIndex) {
    final languageService = context.read<LanguageService>();
    final currentId = _activePlayers[_currentPlayerIndex].id;
    final entryPosition = _roundEntryPlayerIds.indexOf(player.id);

    setState(() {
      // Remove from active players list
      _activePlayers.removeAt(playerIndex);

      // Dispose and remove the score controller
      _scoreControllers[player.id]?.dispose();
      _scoreControllers.remove(player.id);

      // Remove from current round if exists
      _currentRound?.remove(player.id);

      _roundEntryPlayerIds.remove(player.id);
      final nextId = currentId != player.id
          ? currentId
          : _roundEntryPlayerIds.isNotEmpty
          ? _roundEntryPlayerIds[entryPosition.clamp(
              0,
              _roundEntryPlayerIds.length - 1,
            )]
          : _activePlayers.first.id;
      _currentPlayerIndex = _activePlayers.indexWhere((p) => p.id == nextId);
    });

    // Save updated game state
    _saveGameState();

    // Show confirmation snackbar
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.person_remove_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${player.name} ${languageService.translate('player_removed')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'serif',
                  fontWeight: FontWeight.w100,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        elevation: 10,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addPlayerToSession(Player player) {
    setState(() {
      _activePlayers.add(player);

      // Create score controller for new player
      final controller = TextEditingController(text: '0');
      _scoreControllers[player.id] = controller;
      controller.addListener(() {
        _updateCurrentRound();
      });

      // Backfill 0 scores for all existing rounds
      for (var round in _rounds) {
        round[player.id] = 0;
      }

      // Add to current round if one is in progress
      if (_currentRound != null) {
        _currentRound![player.id] = 0;
      }

      if (_isInputExpanded) _roundEntryPlayerIds.add(player.id);
    });

    // Save updated game state
    _saveGameState();

    // Show confirmation snackbar
    final languageService = context.read<LanguageService>();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.person_add_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${player.name} ${languageService.translate('player_added')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'serif',
                  fontWeight: FontWeight.w100,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF30E8BF).withValues(alpha: 0.8),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        elevation: 10,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showAddPlayerDialog() async {
    final languageService = context.read<LanguageService>();
    final allPlayers = await _playerService.loadPlayers();
    final activeIds = _activePlayers.map((p) => p.id).toSet();
    final availablePlayers = allPlayers
        .where((p) => !activeIds.contains(p.id))
        .toList();
    final newPlayerController = TextEditingController();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 500),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B263B),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title
                    Text(
                      languageService.translate('add_player'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        fontFamily: 'serif',
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Existing Players Section
                    if (availablePlayers.isNotEmpty) ...[
                      Text(
                        languageService.translate('select_existing_player'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                          fontFamily: 'serif',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: availablePlayers.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final player = availablePlayers[index];
                            return GestureDetector(
                              onTap: () {
                                Navigator.of(dialogContext).pop();
                                _addPlayerToSession(player);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF30E8BF,
                                        ).withValues(alpha: 0.15),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(
                                            0xFF30E8BF,
                                          ).withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.person_rounded,
                                          color: Color(0xFF30E8BF),
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        player.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'serif',
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${player.wins} ${languageService.translate('wins')}',
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.4,
                                        ),
                                        fontSize: 12,
                                        fontFamily: 'serif',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.add_circle_outline_rounded,
                                      color: const Color(
                                        0xFF30E8BF,
                                      ).withValues(alpha: 0.7),
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),

                      // OR Divider
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              languageService.translate('or_divider'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.3),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          languageService.translate('no_available_players'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.3),
                            fontSize: 13,
                            fontFamily: 'serif',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // New Player Section
                    Text(
                      languageService.translate('create_new'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                        fontFamily: 'serif',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: newPlayerController,
                              style: const TextStyle(
                                color: Colors.white,
                                fontFamily: 'serif',
                                fontSize: 16,
                              ),
                              decoration: InputDecoration(
                                hintText: languageService.translate(
                                  'enter_name',
                                ),
                                hintStyle: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  letterSpacing: 1,
                                ),
                                border: InputBorder.none,
                              ),
                              onSubmitted: (_) async {
                                final name = newPlayerController.text.trim();
                                if (name.isEmpty) return;

                                // Check for duplicates across all players
                                final currentAll = await _playerService
                                    .loadPlayers();
                                final isDuplicate = currentAll.any(
                                  (p) =>
                                      p.name.toLowerCase() ==
                                      name.toLowerCase(),
                                );

                                if (isDuplicate) {
                                  // Player exists globally - find and add them
                                  final existing = currentAll.firstWhere(
                                    (p) =>
                                        p.name.toLowerCase() ==
                                        name.toLowerCase(),
                                  );
                                  if (activeIds.contains(existing.id)) return;
                                  Navigator.of(dialogContext).pop();
                                  _addPlayerToSession(existing);
                                } else {
                                  // Create new player
                                  final updated = await _playerService
                                      .addPlayer(currentAll, name);
                                  final newPlayer = updated.last;
                                  Navigator.of(dialogContext).pop();
                                  _addPlayerToSession(newPlayer);
                                }
                              },
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              final name = newPlayerController.text.trim();
                              if (name.isEmpty) return;

                              final currentAll = await _playerService
                                  .loadPlayers();
                              final isDuplicate = currentAll.any(
                                (p) =>
                                    p.name.toLowerCase() == name.toLowerCase(),
                              );

                              if (isDuplicate) {
                                final existing = currentAll.firstWhere(
                                  (p) =>
                                      p.name.toLowerCase() ==
                                      name.toLowerCase(),
                                );
                                if (activeIds.contains(existing.id)) return;
                                Navigator.of(dialogContext).pop();
                                _addPlayerToSession(existing);
                              } else {
                                final updated = await _playerService.addPlayer(
                                  currentAll,
                                  name,
                                );
                                final newPlayer = updated.last;
                                Navigator.of(dialogContext).pop();
                                _addPlayerToSession(newPlayer);
                              }
                            },
                            icon: const Icon(
                              Icons.add_rounded,
                              color: Color(0xFF30E8BF),
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(
                                0xFF30E8BF,
                              ).withValues(alpha: 0.15),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    // Cancel button
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(
                        languageService.translate('cancel'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEditScoreDialog(int roundIndex, int playerIndex) {
    final languageService = context.read<LanguageService>();
    final player = _activePlayers[playerIndex];
    final currentScore = _rounds[roundIndex][player.id] ?? 0;
    final editController = TextEditingController(text: currentScore.toString());
    int? highlightedEditPreset;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Widget buildEditPresetButton(
              int value, {
              String? label,
              bool isSpecial = false,
            }) {
              final displayLabel = label ?? (value >= 0 ? '+$value' : '$value');
              final isHighlighted = highlightedEditPreset == value;
              return GestureDetector(
                onTap: () {
                  setDialogState(() {
                    editController.text = value.toString();
                    highlightedEditPreset = value;
                  });
                  Future.delayed(const Duration(milliseconds: 200), () {
                    if (dialogContext.mounted) {
                      setDialogState(() {
                        highlightedEditPreset = null;
                      });
                    }
                  });
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isHighlighted
                        ? const Color(0xFF30E8BF).withValues(alpha: 0.3)
                        : (isSpecial
                              ? const Color(0xFF30E8BF).withValues(alpha: 0.15)
                              : Colors.white.withValues(alpha: 0.05)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isHighlighted
                          ? const Color(0xFF30E8BF)
                          : (isSpecial
                                ? const Color(0xFF30E8BF).withValues(alpha: 0.3)
                                : Colors.white.withValues(alpha: 0.1)),
                      width: isHighlighted ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      displayLabel,
                      style: TextStyle(
                        color: isHighlighted || isSpecial
                            ? const Color(0xFF30E8BF)
                            : Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              );
            }

            return Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B263B),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Text(
                        languageService.translate('edit_score'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                          fontFamily: 'serif',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${player.name.toUpperCase()} — R${roundIndex + 1}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF30E8BF),
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                          fontFamily: 'serif',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Preset Buttons Row 1
                      Row(
                        children: [
                          Expanded(child: buildEditPresetButton(0)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(-40, label: '-40'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(-140, label: '-140'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(
                              -500,
                              label: languageService.translate('rummy'),
                              isSpecial: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Row 2
                      Row(
                        children: [
                          Expanded(
                            child: buildEditPresetButton(5, label: '+5'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(10, label: '+10'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(15, label: '+15'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(20, label: '+20'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Row 3
                      Row(
                        children: [
                          Expanded(
                            child: buildEditPresetButton(30, label: '+30'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(50, label: '+50'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(100, label: '+100'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: buildEditPresetButton(200, label: '+200'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Score Input Field
                      Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(
                              0xFF30E8BF,
                            ).withValues(alpha: 0.3),
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: TextField(
                            controller: editController,
                            onChanged: (_) => setDialogState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              signed: true,
                            ),
                            textAlign: TextAlign.center,
                            autofocus: true,
                            style: const TextStyle(
                              color: Color(0xFF30E8BF),
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                            ),
                            decoration: InputDecoration(
                              errorText:
                                  _scoreError(
                                        player.id,
                                        editController.text,
                                        replacingRound: roundIndex,
                                      ) ==
                                      null
                                  ? null
                                  : languageService.translate(
                                      _scoreError(
                                        player.id,
                                        editController.text,
                                        replacingRound: roundIndex,
                                      )!,
                                    ),
                              errorMaxLines: 3,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              isDense: true,
                            ),
                            onTap: () {
                              editController.selection = TextSelection(
                                baseOffset: 0,
                                extentOffset: editController.text.length,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Action buttons
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              child: Text(
                                languageService.translate('cancel'),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                if (_scoreError(
                                      player.id,
                                      editController.text,
                                      replacingRound: roundIndex,
                                    ) !=
                                    null) {
                                  setDialogState(() {});
                                  return;
                                }
                                final newScore = parseScore(
                                  editController.text,
                                )!;
                                Navigator.of(dialogContext).pop();

                                setState(() {
                                  _rounds[roundIndex][player.id] = newScore;
                                });

                                _saveGameState();

                                final messenger = ScaffoldMessenger.of(
                                  this.context,
                                );
                                messenger.hideCurrentSnackBar();
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Row(
                                      children: [
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            languageService.translate(
                                              'score_updated',
                                            ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontFamily: 'serif',
                                              fontWeight: FontWeight.w100,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: const Color(
                                      0xFF30E8BF,
                                    ).withValues(alpha: 0.8),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    margin: const EdgeInsets.all(16),
                                    elevation: 10,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF30E8BF),
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              child: Text(
                                languageService.translate('save'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _cancelRound() {
    setState(() {
      _isInputExpanded = false;
      _currentRound = null;
      _roundEntryPlayerIds.clear();
      // Reset all scores to 0
      for (var player in _activePlayers) {
        _scoreControllers[player.id]!.text = '0';
      }
      _currentPlayerIndex = _playerIndicesByScore(_getTotals()).first;
    });
    _saveGameState();
  }

  Future<bool> _onWillPop() async {
    final languageService = context.read<LanguageService>();

    // Check if there are any rounds or a round in progress
    if (_rounds.isNotEmpty || _currentRound != null || _isInputExpanded) {
      final shouldPop = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1B263B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
          ),
          title: Text(
            languageService.translate('exit_game'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              fontFamily: 'serif',
            ),
          ),
          content: Text(
            languageService.translate('exit_game_warning'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 14,
              fontFamily: 'serif',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                languageService.translate('cancel'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                // Clear game state when user confirms exit
                _gameStateService.clearGameState();
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF30E8BF),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                languageService.translate('exit'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      );
      return shouldPop ?? false;
    }
    return true;
  }

  Future<void> _declareWinner() async {
    if (_isFinishing || _rounds.isEmpty || _isInputExpanded) return;
    _isFinishing = true;
    final languageService = context.read<LanguageService>();
    final totals = _getTotals();
    final rankings = [
      for (final i in _playerIndicesByScore(totals))
        MapEntry(_activePlayers[i], totals[_activePlayers[i].id]!),
    ];
    final winnerIds = {
      for (final entry in rankings)
        if (scoreRank(totals.values, entry.value) == 1) entry.key.id,
    };
    bool awardRequested = false;
    bool saving = false;
    bool saveFailed = false;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => PopScope(
          canPop: !awardRequested,
          child: AlertDialog(
            backgroundColor: const Color(0xFF1B263B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            title: Text(
              languageService.translate('finish_game'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                fontFamily: 'serif',
              ),
            ),
            content: Text(
              languageService.translate(
                saveFailed ? 'finish_save_failed' : 'finish_game_confirm',
              ),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 14,
                fontFamily: 'serif',
              ),
            ),
            actions: [
              TextButton(
                onPressed: awardRequested
                    ? null
                    : () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  languageService.translate('cancel'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (saving) return;
                        updateDialog(() => saving = true);
                        try {
                          if (!awardRequested) {
                            awardRequested = true;
                            await _playerService.incrementWins(winnerIds);
                          }
                          // A retry reuses the failed award snapshot, never increments again.
                          await LocalWrites.flush();
                          await _gameStateService.clearGameState();
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(true);
                          }
                        } catch (error) {
                          debugPrint('Could not finish game: $error');
                          if (dialogContext.mounted) {
                            updateDialog(() {
                              saving = false;
                              saveFailed = true;
                            });
                          }
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD700),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        languageService.translate(
                          saveFailed ? 'retry' : 'finish',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    _isFinishing = false;
    if (confirmed == true && mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PhaseThreeWinScreen(
            rankings: rankings,
            rounds: [..._rounds, ?_currentRound],
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _verticalController.removeListener(_syncPlayersToRounds);
    _roundsVerticalController.removeListener(_syncRoundsToPlayers);
    _verticalController.dispose();
    _horizontalController.dispose();
    _roundsVerticalController.dispose();
    for (var controller in _scoreControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _buildHeaderCell(
    String text, {
    bool isLeft = false,
    bool isRight = false,
  }) {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.horizontal(
          left: isLeft ? const Radius.circular(20) : Radius.zero,
          right: isRight ? const Radius.circular(20) : Radius.zero,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.3),
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
            fontFamily: 'serif',
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerRowCell(
    Player player,
    int total, {
    double height = 72.0,
    bool isHighlighted = false,
    bool isWinner = false,
    int? rank,
    VoidCallback? onRemove,
  }) {
    final isNegative = total < 0;

    // Rank colors: gold, silver, bronze for top 3
    Color? getRankColor(int r) {
      switch (r) {
        case 1:
          return const Color(0xFFFFD700); // Gold
        case 2:
          return const Color(0xFFC0C0C0); // Silver
        case 3:
          return const Color(0xFFCD7F32); // Bronze
        default:
          return Colors.white.withValues(alpha: 0.5);
      }
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      height: height,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isWinner
            ? const Color(0xFFFFD700).withValues(alpha: 0.2)
            : (isHighlighted
                  ? const Color(0xFF30E8BF).withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.03)),
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
        border: Border.all(
          color: isWinner
              ? const Color(0xFFFFD700).withValues(alpha: 0.8)
              : (isHighlighted
                    ? const Color(0xFF30E8BF).withValues(alpha: 0.6)
                    : Colors.white.withValues(alpha: 0.05)),
          width: (isWinner || isHighlighted) ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top row: Name + Delete button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  player.name.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isWinner
                        ? const Color(0xFFFFD700)
                        : (isHighlighted ? Colors.white : Colors.white),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'serif',
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              if (onRemove != null) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: onRemove,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 12,
                      color: Colors.red.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ],
          ),
          // Bottom row: Rank + Points
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Rank badge
              if (rank != null)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: getRankColor(rank)!.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: getRankColor(rank)!.withValues(alpha: 0.5),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        rank == 1
                            ? '1ST'
                            : rank == 2
                            ? '2ND'
                            : rank == 3
                            ? '3RD'
                            : '${rank}TH',
                        style: TextStyle(
                          color: getRankColor(rank),
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'monospace',
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(),
              // Points
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isWinner
                      ? const Color(0xFFFFD700).withValues(alpha: 0.3)
                      : (isNegative
                            ? const Color(0xFF30E8BF).withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.1)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$total p',
                  style: TextStyle(
                    color: isWinner
                        ? const Color(0xFFFFD700)
                        : (isNegative ? const Color(0xFF30E8BF) : Colors.white),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetButton(
    int value, {
    String? label,
    bool isSpecial = false,
  }) {
    final displayLabel = label ?? (value >= 0 ? '+$value' : '$value');
    final isHighlighted = _highlightedPreset == value;
    return GestureDetector(
      key: ValueKey('preset-$value'),
      onTap: () => _applyPreset(value),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isHighlighted
              ? const Color(0xFF30E8BF).withValues(alpha: 0.3)
              : (isSpecial
                    ? const Color(0xFF30E8BF).withValues(alpha: 0.15)
                    : Colors.white.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isHighlighted
                ? const Color(0xFF30E8BF)
                : (isSpecial
                      ? const Color(0xFF30E8BF).withValues(alpha: 0.3)
                      : Colors.white.withValues(alpha: 0.1)),
            width: isHighlighted ? 2 : 1,
          ),
        ),
        child: Center(
          child: Text(
            displayLabel,
            style: TextStyle(
              color: isHighlighted || isSpecial
                  ? const Color(0xFF30E8BF)
                  : Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyRounds(LanguageService language) {
    if (_isInputExpanded) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxHeight < 220 || constraints.maxWidth < 180;
        final title = Text(
          language.translate('no_rounds'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: compact ? 13 : 16,
            fontWeight: FontWeight.w600,
            fontFamily: 'serif',
          ),
        );
        const icon = Icon(
          Icons.edit_note_rounded,
          color: Color(0xFF30E8BF),
          size: 26,
        );

        return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(12, compact ? 0 : 8, 12, 16),
            child: Container(
              key: const ValueKey('empty-rounds'),
              constraints: const BoxConstraints(maxWidth: 224),
              padding: EdgeInsets.all(compact ? 8 : 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF30E8BF).withValues(alpha: 0.08),
                    Colors.white.withValues(alpha: 0.03),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF30E8BF).withValues(alpha: 0.16),
                ),
              ),
              child: compact
                  ? Row(
                      children: [
                        icon,
                        const SizedBox(width: 8),
                        Expanded(child: title),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(
                              0xFF30E8BF,
                            ).withValues(alpha: 0.10),
                          ),
                          child: icon,
                        ),
                        const SizedBox(height: 12),
                        title,
                        const SizedBox(height: 8),
                        Text(
                          language.translate('no_rounds_hint'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final languageService = context.watch<LanguageService>();
    final totals = _getTotals();
    final sortedPlayerIndices = _playerIndicesByScore(totals);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          // Clear game state when explicitly exiting via back gesture
          _gameStateService.clearGameState();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        body: Stack(
          children: [
            // Background
            Positioned.fill(
              child: Image.asset(
                context.watch<BackgroundService>().assetPath,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.6),
                      Colors.black.withValues(alpha: 0.9),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () async {
                            final shouldPop = await _onWillPop();
                            if (shouldPop && context.mounted) {
                              // Clear game state when explicitly exiting
                              _gameStateService.clearGameState();
                              Navigator.pop(context);
                            }
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.1,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                languageService.translate('points_tracker'),
                                maxLines: 1,
                                softWrap: false,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                  fontFamily: 'serif',
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _showAddPlayerDialog,
                          icon: const Icon(
                            Icons.person_add_rounded,
                            color: Colors.white,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Master Grid (Inverted: Players as Rows, Rounds as Columns)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const double nameWidth = 140.0;
                        const double roundWidth = 70.0;
                        const double headerHeight = 60.0;
                        const double rowHeight = 72.0;
                        final double sidePadding = 12.0;

                        final int playerCount = _activePlayers.length;
                        final int roundCount =
                            _rounds.length + (_currentRound != null ? 1 : 0);
                        final double scrollableWidth = roundCount * roundWidth;

                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: sidePadding,
                          ),
                          child: Row(
                            children: [
                              // 1. Fixed Left: Player Names with Totals
                              SizedBox(
                                width: nameWidth,
                                child: Column(
                                  children: [
                                    _buildHeaderCell(
                                      languageService.translate('players'),
                                      isLeft: true,
                                    ),
                                    const SizedBox(height: 16),
                                    Expanded(
                                      child: ListView.builder(
                                        controller: _verticalController,
                                        itemCount: playerCount,
                                        padding: const EdgeInsets.only(
                                          bottom: 400,
                                        ),
                                        itemBuilder: (context, i) {
                                          // Always use sorted order (players stay sorted by points)
                                          final playerIndex =
                                              sortedPlayerIndices[i];
                                          final player =
                                              _activePlayers[playerIndex];
                                          final total = totals[player.id] ?? 0;
                                          final isHighlighted =
                                              _isInputExpanded &&
                                              playerIndex ==
                                                  _currentPlayerIndex;
                                          final position = scoreRank(
                                            totals.values,
                                            total,
                                          );
                                          final isWinner =
                                              !_isInputExpanded &&
                                              _rounds.isNotEmpty &&
                                              position == 1;
                                          // Show rank when rounds exist or current round has scores
                                          final hasScores =
                                              _rounds.isNotEmpty ||
                                              _currentRound != null;
                                          final rank = hasScores
                                              ? position
                                              : null;
                                          return GestureDetector(
                                            key: ValueKey(
                                              'player-${player.id}',
                                            ),
                                            onTap: () {
                                              if (_isInputExpanded) {
                                                setState(() {
                                                  _currentPlayerIndex =
                                                      playerIndex;
                                                });
                                                _saveGameState();
                                              }
                                            },
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 400,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              child: _buildPlayerRowCell(
                                                player,
                                                total,
                                                height: rowHeight,
                                                isHighlighted: isHighlighted,
                                                isWinner: isWinner,
                                                rank: rank,
                                                onRemove: () =>
                                                    _showRemovePlayerDialog(
                                                      player,
                                                      playerIndex,
                                                    ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 2. Scrollable Middle: Round Scores (horizontal scroll only)
                              Expanded(
                                child: SingleChildScrollView(
                                  controller: _horizontalController,
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: scrollableWidth.clamp(
                                      constraints.maxWidth -
                                          nameWidth -
                                          (sidePadding * 2),
                                      2000,
                                    ),
                                    child: Column(
                                      children: [
                                        // Rounds Header Row
                                        SizedBox(
                                          height: headerHeight,
                                          child: Row(
                                            children: List.generate(
                                              roundCount,
                                              (index) {
                                                final isCurrentRound =
                                                    index == _rounds.length &&
                                                    _currentRound != null;
                                                return SizedBox(
                                                  width: roundWidth,
                                                  child: Center(
                                                    child: Text(
                                                      'R${index + 1}',
                                                      style: TextStyle(
                                                        color: isCurrentRound
                                                            ? const Color(
                                                                0xFF30E8BF,
                                                              )
                                                            : Colors.white
                                                                  .withValues(
                                                                    alpha: 0.3,
                                                                  ),
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        // Scores Body
                                        Expanded(
                                          child:
                                              (_rounds.isEmpty &&
                                                  _currentRound == null)
                                              ? _buildEmptyRounds(
                                                  languageService,
                                                )
                                              : ListView.builder(
                                                  controller:
                                                      _roundsVerticalController,
                                                  itemCount: playerCount,
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 400,
                                                      ),
                                                  itemBuilder: (context, pIndex) {
                                                    // Always use sorted order (players stay sorted by points)
                                                    final playerIndex =
                                                        sortedPlayerIndices[pIndex];
                                                    return AnimatedContainer(
                                                      key: ValueKey(
                                                        'scores-${_activePlayers[playerIndex].id}',
                                                      ),
                                                      duration: const Duration(
                                                        milliseconds: 400,
                                                      ),
                                                      curve:
                                                          Curves.easeOutCubic,
                                                      height: rowHeight,
                                                      margin:
                                                          const EdgeInsets.only(
                                                            bottom: 8,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.03,
                                                            ),
                                                        border: Border(
                                                          top: BorderSide(
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha: 0.05,
                                                                ),
                                                          ),
                                                          bottom: BorderSide(
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha: 0.05,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                      child: Row(
                                                        children: List.generate(roundCount, (
                                                          rIndex,
                                                        ) {
                                                          final player =
                                                              _activePlayers[playerIndex];
                                                          final score =
                                                              rIndex <
                                                                  _rounds.length
                                                              ? (_rounds[rIndex][player
                                                                        .id] ??
                                                                    0)
                                                              : (_currentRound?[player
                                                                        .id] ??
                                                                    0);
                                                          final isCurrentRound =
                                                              rIndex ==
                                                                  _rounds
                                                                      .length &&
                                                              _currentRound !=
                                                                  null;
                                                          final isCompletedRound =
                                                              rIndex <
                                                              _rounds.length;
                                                          return GestureDetector(
                                                            onLongPressStart:
                                                                isCompletedRound
                                                                ? (_) {
                                                                    _longPressTimer
                                                                        ?.cancel();
                                                                    _longPressTimer = Timer(
                                                                      const Duration(
                                                                        seconds:
                                                                            1,
                                                                      ),
                                                                      () {
                                                                        if (mounted) {
                                                                          _showEditScoreDialog(
                                                                            rIndex,
                                                                            playerIndex,
                                                                          );
                                                                        }
                                                                      },
                                                                    );
                                                                  }
                                                                : null,
                                                            onLongPressEnd:
                                                                isCompletedRound
                                                                ? (_) {
                                                                    _longPressTimer
                                                                        ?.cancel();
                                                                  }
                                                                : null,
                                                            onLongPressCancel:
                                                                isCompletedRound
                                                                ? () {
                                                                    _longPressTimer
                                                                        ?.cancel();
                                                                  }
                                                                : null,
                                                            child: SizedBox(
                                                              width: roundWidth,
                                                              child: Container(
                                                                decoration:
                                                                    isCurrentRound
                                                                    ? BoxDecoration(
                                                                        color:
                                                                            const Color(
                                                                              0xFF30E8BF,
                                                                            ).withValues(
                                                                              alpha: 0.1,
                                                                            ),
                                                                        border: Border.all(
                                                                          color:
                                                                              const Color(
                                                                                0xFF30E8BF,
                                                                              ).withValues(
                                                                                alpha: 0.3,
                                                                              ),
                                                                          width:
                                                                              1,
                                                                        ),
                                                                      )
                                                                    : null,
                                                                child: Center(
                                                                  child: Text(
                                                                    score == 0
                                                                        ? '0'
                                                                        : (score > 0
                                                                              ? '+$score'
                                                                              : '$score'),
                                                                    style: TextStyle(
                                                                      color:
                                                                          score <
                                                                              0
                                                                          ? const Color(
                                                                              0xFF30E8BF,
                                                                            )
                                                                          : Colors.white.withValues(
                                                                              alpha: 0.7,
                                                                            ),
                                                                      fontSize:
                                                                          15,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                      fontFamily:
                                                                          'monospace',
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        }),
                                                      ),
                                                    );
                                                  },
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
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Score Input Section
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _isInputExpanded
                  ? Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B263B).withValues(alpha: 0.95),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: const Color(
                              0xFF30E8BF,
                            ).withValues(alpha: 0.3),
                            width: 1,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Player name and cancel button row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Current player name
                                Expanded(
                                  child: Text(
                                    _activePlayers[_currentPlayerIndex].name
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFF30E8BF),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1,
                                      fontFamily: 'serif',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Cancel button
                                GestureDetector(
                                  key: const ValueKey('cancel-round'),
                                  onTap: _cancelRound,
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Preset Buttons - Row 1
                            Row(
                              children: [
                                Expanded(child: _buildPresetButton(0)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(-40, label: '-40'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(
                                    -140,
                                    label: '-140',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(
                                    -500,
                                    label: languageService.translate('rummy'),
                                    isSpecial: true,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Preset Buttons - Row 2
                            Row(
                              children: [
                                Expanded(
                                  child: _buildPresetButton(5, label: '+5'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(10, label: '+10'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(15, label: '+15'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(20, label: '+20'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Preset Buttons - Row 3
                            Row(
                              children: [
                                Expanded(
                                  child: _buildPresetButton(30, label: '+30'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(50, label: '+50'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(100, label: '+100'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildPresetButton(200, label: '+200'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            // Input Field and Action Button
                            Row(
                              children: [
                                // Score Input Field
                                Expanded(
                                  flex: 2,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 56,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.05,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: const Color(
                                          0xFF30E8BF,
                                        ).withValues(alpha: 0.3),
                                        width: 2,
                                      ),
                                    ),
                                    child: Center(
                                      child: TextField(
                                        controller:
                                            _scoreControllers[_activePlayers[_currentPlayerIndex]
                                                .id],
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              signed: true,
                                            ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFF30E8BF),
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                          fontFamily: 'monospace',
                                        ),
                                        decoration: InputDecoration(
                                          errorText:
                                              _scoreError(
                                                    _activePlayers[_currentPlayerIndex]
                                                        .id,
                                                    _scoreControllers[_activePlayers[_currentPlayerIndex]
                                                            .id]!
                                                        .text,
                                                  ) ==
                                                  null
                                              ? null
                                              : languageService.translate(
                                                  _scoreError(
                                                    _activePlayers[_currentPlayerIndex]
                                                        .id,
                                                    _scoreControllers[_activePlayers[_currentPlayerIndex]
                                                            .id]!
                                                        .text,
                                                  )!,
                                                ),
                                          errorMaxLines: 3,
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.zero,
                                          isDense: true,
                                          hintText: '0',
                                          hintStyle: TextStyle(
                                            color: Colors.white24,
                                            fontSize: 24,
                                          ),
                                        ),
                                        onTap: () {
                                          final controller =
                                              _scoreControllers[_activePlayers[_currentPlayerIndex]
                                                  .id]!;
                                          // Select all text when tapped
                                          controller.selection = TextSelection(
                                            baseOffset: 0,
                                            extentOffset:
                                                controller.text.length,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // ADD POINT or COMPLETE ROUND Button
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton(
                                    onPressed: _isOnLastPlayer()
                                        ? _finishRound
                                        : _addPoint,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _isOnLastPlayer()
                                          ? const Color(0xFFFFD700) // Gold
                                          : const Color(0xFF30E8BF),
                                      foregroundColor: _isOnLastPlayer()
                                          ? Colors.black
                                          : Colors.black,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      elevation: 8,
                                      shadowColor: _isOnLastPlayer()
                                          ? const Color(
                                              0xFFFFD700,
                                            ).withValues(alpha: 0.5)
                                          : const Color(
                                              0xFF30E8BF,
                                            ).withValues(alpha: 0.5),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          _isOnLastPlayer()
                                              ? Icons.check_circle_rounded
                                              : Icons.add_rounded,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _isOnLastPlayer()
                                              ? languageService.translate(
                                                  'complete',
                                                )
                                              : languageService.translate(
                                                  'add_point',
                                                ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 2,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _expandInput,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF30E8BF),
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  elevation: 8,
                                  shadowColor: const Color(
                                    0xFF30E8BF,
                                  ).withValues(alpha: 0.5),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.add_rounded, size: 24),
                                    const SizedBox(width: 3),
                                    Text(
                                      languageService.translate('add_round'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_rounds.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _declareWinner,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFD700),
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 20,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    elevation: 8,
                                    shadowColor: const Color(
                                      0xFFFFD700,
                                    ).withValues(alpha: 0.5),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.emoji_events_rounded,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        languageService.translate('finish'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
