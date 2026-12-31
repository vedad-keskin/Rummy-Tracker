import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/score_format.dart';
import 'package:rummy_tracker/game_flow/score_rank.dart';
import 'package:rummy_tracker/game_flow/score_validation.dart';
import 'package:rummy_tracker/game_flow/tracking/score_pad.dart';
import 'package:rummy_tracker/game_flow/tracking/score_sheet.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/game_flow/tracking/tracking_dialogs.dart';
import 'package:rummy_tracker/offline_db/game_history_service.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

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

class _PhaseTwoTrackingScreenState extends State<PhaseTwoTrackingScreen> {
  final List<Map<String, int>> _rounds = [];

  /// Players who came into the running game, by id.
  final Map<String, LateJoin> _joins = {};

  /// Text entered for each player in the current round, as saved. Empty until
  /// the player has been scored, which counts as 0.
  final Map<String, String> _scores = {};
  final List<String> _roundEntryPlayerIds = [];
  final GameStateService _gameStateService = GameStateService();
  final PlayerService _playerService = PlayerService();
  final _historyService = GameHistoryService();
  final FocusNode _entryFocus = FocusNode(debugLabel: 'score entry');
  late List<Player> _activePlayers; // Players still in the game, session order
  Map<String, int>? _currentRound;
  int _currentPlayerIndex = 0;
  bool _isInputExpanded = false;
  bool _isFinishing = false;

  /// The next digit starts a new number rather than extending the shown one.
  bool _fresh = true;

  /// Show the score error even for an unfinished entry, after a blocked advance.
  bool _showError = false;

  /// The past score being corrected, with the text typed so far. Not saved
  /// until confirmed.
  ({int round, String id, String text})? _fix;

  String get _currentId => _activePlayers[_currentPlayerIndex].id;

  @override
  void initState() {
    super.initState();
    _activePlayers = List.from(widget.selectedPlayers);
    final savedState = widget.savedState;
    if (savedState != null) {
      // Saved indices refer to session order, which can differ from roster order.
      final playersById = {
        for (final player in _activePlayers) player.id: player,
      };
      _activePlayers = [
        for (final id in savedState.selectedPlayerIds)
          if (playersById.containsKey(id)) playersById[id]!,
      ];
      _rounds.addAll(playedRounds(savedState.rounds, savedState.joins));
      _joins.addAll({
        for (final MapEntry(:key, :value) in savedState.joins.entries)
          if (playersById.containsKey(key)) key: value,
      });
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
      for (final player in _activePlayers) {
        _scores[player.id] = savedState.scoreControllers[player.id] ?? '';
      }
      if (_isInputExpanded) _currentRound = _computeCurrentRound();
    } else {
      for (final player in _activePlayers) {
        _scores[player.id] = '';
      }
    }
    _saveGameState();
  }

  @override
  void dispose() {
    _entryFocus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Game state

  void _saveGameState() {
    _gameStateService.saveGameState(
      GameState(
        selectedPlayerIds: _activePlayers.map((p) => p.id).toList(),
        rounds: _rounds,
        currentRound: _currentRound,
        currentPlayerIndex: _currentPlayerIndex,
        isInputExpanded: _isInputExpanded,
        scoreControllers: Map.of(_scores),
        roundEntryPlayerIds: _roundEntryPlayerIds,
        joins: _joins,
      ),
    );
  }

  /// Text of a player's entry this round; an untouched one counts as 0.
  String _entryText(String id) {
    final text = _scores[id] ?? '';
    return text.isEmpty ? '0' : text;
  }

  /// The round being entered, or null until someone has a non-zero score.
  Map<String, int>? _computeCurrentRound() {
    final round = <String, int>{};
    var hasAnyScore = false;
    for (final player in _activePlayers) {
      final text = _entryText(player.id);
      if (_scoreError(player.id, text) != null) continue;
      final value = parseScore(text)!;
      round[player.id] = value;
      if (value != 0) hasAnyScore = true;
    }
    return hasAnyScore ? round : null;
  }

  String? _scoreError(String id, String text, {int? replacingRound}) =>
      scoreError(text, [
        _joins[id]?.points ?? 0,
        for (var i = 0; i < _rounds.length; i++)
          if (i != replacingRound) _rounds[i][id] ?? 0,
        if (replacingRound != null) _currentRound?[id] ?? 0,
      ]);

  Map<String, int> _getTotals({bool includeCurrentRound = true}) {
    final totals = {
      for (final player in _activePlayers)
        player.id: _joins[player.id]?.points ?? 0,
    };
    final fix = _fix;
    for (final round in [
      for (var i = 0; i < _rounds.length; i++)
        if (fix != null && fix.round == i && _fixError == null)
          {..._rounds[i], fix.id: parseScore(fix.text)!}
        else
          _rounds[i],
      if (includeCurrentRound && _currentRound != null) _currentRound!,
    ]) {
      round.forEach((playerId, score) {
        if (totals.containsKey(playerId)) {
          totals[playerId] = totals[playerId]! + score;
        }
      });
    }
    return totals;
  }

  List<int> _playerIndicesByScore(Map<String, int> totals) {
    final order = List.generate(_activePlayers.length, (i) => i);
    order.sort((a, b) {
      final comparison = (totals[_activePlayers[a].id] ?? 0).compareTo(
        totals[_activePlayers[b].id] ?? 0,
      );
      return comparison != 0 ? comparison : a.compareTo(b);
    });
    return order;
  }

  bool _isOnLastPlayer() =>
      _roundEntryPlayerIds.isNotEmpty &&
      _currentId == _roundEntryPlayerIds.last;

  // ---------------------------------------------------------------------------
  // Score entry

  /// Text the keypad is editing: a past score being fixed, or this round's.
  String get _padText => _fix?.text ?? _entryText(_currentId);

  String? get _fixError {
    final fix = _fix!;
    return _scoreError(fix.id, fix.text, replacingRound: fix.round);
  }

  void _setScore(String text, {bool fresh = false}) {
    final fix = _fix;
    setState(() {
      _fresh = fresh;
      _showError = false;
      if (fix != null) {
        _fix = (round: fix.round, id: fix.id, text: text);
      } else {
        _scores[_currentId] = text;
        _currentRound = _computeCurrentRound();
      }
    });
    if (fix == null) _saveGameState();
  }

  void _onPadKey(String key) =>
      _setScore(applyPadKey(_padText, key, fresh: _fresh));

  void _applyWin(int value) {
    if (value == rummyScore) HapticFeedback.heavyImpact();
    _setScore('$value', fresh: true);
  }

  void _onCell(int round, String id) {
    if (round < _rounds.length) {
      if (_fix?.round == round && _fix?.id == id) return;
      setState(() {
        _fix = (round: round, id: id, text: '${_rounds[round][id] ?? 0}');
        _fresh = true;
        _showError = false;
      });
      _entryFocus.requestFocus();
    } else {
      if (_fix != null) _closeFix();
      _selectPlayer(id);
    }
  }

  void _closeFix() => setState(() {
    _fix = null;
    _fresh = true;
    _showError = false;
  });

  void _saveFix() {
    final fix = _fix!;
    if (_fixError != null) {
      setState(() => _showError = true);
      return;
    }
    _rounds[fix.round][fix.id] = parseScore(fix.text)!;
    _closeFix();
    _saveGameState();
  }

  void _selectPlayer(String id) {
    if (!_isInputExpanded) return;
    final index = _activePlayers.indexWhere((p) => p.id == id);
    if (index < 0 || index == _currentPlayerIndex) return;
    setState(() {
      _currentPlayerIndex = index;
      _fresh = true;
      _showError = false;
    });
    _saveGameState();
  }

  bool _validateRound() {
    for (var i = 0; i < _activePlayers.length; i++) {
      final id = _activePlayers[i].id;
      if (_scoreError(id, _entryText(id)) != null) {
        setState(() {
          _currentPlayerIndex = i;
          _showError = true;
          _fresh = false;
        });
        _saveGameState();
        return false;
      }
    }
    return true;
  }

  void _next() {
    if (_fix != null) {
      _saveFix();
      return;
    }
    if (!_validateRound()) return;
    // Moving past an untouched player writes their 0 down.
    _scores[_currentId] = _entryText(_currentId);
    if (_isOnLastPlayer()) {
      _finishRound();
      return;
    }
    final position = _roundEntryPlayerIds.indexOf(_currentId);
    if (position >= 0 && position < _roundEntryPlayerIds.length - 1) {
      _selectPlayer(_roundEntryPlayerIds[position + 1]);
    }
  }

  void _previous() {
    final position = _roundEntryPlayerIds.indexOf(_currentId);
    if (position > 0) _selectPlayer(_roundEntryPlayerIds[position - 1]);
  }

  void _finishRound() {
    final roundScores = {
      for (final player in _activePlayers)
        player.id: parseScore(_entryText(player.id))!,
    };
    HapticFeedback.mediumImpact();
    setState(() {
      _rounds.add(roundScores);
      _isInputExpanded = false;
      _currentRound = null;
      _roundEntryPlayerIds.clear();
      for (final player in _activePlayers) {
        _scores[player.id] = '';
      }
    });
    _saveGameState();
  }

  /// Starts a round. Players are scored left to right, as on the sheet.
  void _expandInput() {
    setState(() {
      _roundEntryPlayerIds
        ..clear()
        ..addAll(_activePlayers.map((p) => p.id));
      _isInputExpanded = true;
      _currentPlayerIndex = 0;
      _fresh = true;
      _showError = false;
    });
    _entryFocus.requestFocus();
    _saveGameState();
  }

  void _cancelRound() {
    setState(() {
      _isInputExpanded = false;
      _currentRound = null;
      _roundEntryPlayerIds.clear();
      for (final player in _activePlayers) {
        _scores[player.id] = '';
      }
      _currentPlayerIndex = 0;
    });
    _saveGameState();
  }

  /// Digits, minus, backspace and Enter from a hardware keyboard.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!(_isInputExpanded || _fix != null) || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final character = event.character;
    if (character != null && RegExp(r'^[0-9]$').hasMatch(character)) {
      _onPadKey(character);
    } else if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _onPadKey('sign');
    } else if (key == LogicalKeyboardKey.backspace) {
      _onPadKey('back');
    } else if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      _next();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------------------------------------------------------------------------
  // Players

  void _showPlayers() => showPlayersSheet(
    context,
    players: _activePlayers,
    onAdd: _addPlayer,
    onRemove: _confirmRemovePlayer,
  );

  Future<void> _confirmRemovePlayer(Player player) async {
    final language = context.read<LanguageService>();
    final confirmed = await confirmTrackingAction(
      context,
      title: _fill('sheet_remove_title', {'name': player.name}),
      message: language.translate('sheet_remove_message'),
      confirmLabel: language.translate('sheet_remove'),
      cancelLabel: language.translate('sheet_cancel'),
    );
    if (confirmed &&
        mounted &&
        _activePlayers.length > 2 &&
        _activePlayers.contains(player)) {
      _removePlayer(player);
    }
  }

  void _removePlayer(Player player) {
    final currentId = _currentId;
    final entryPosition = _roundEntryPlayerIds.indexOf(player.id);

    setState(() {
      if (_fix?.id == player.id) _fix = null;
      _activePlayers.remove(player);
      _scores.remove(player.id);
      _joins.remove(player.id);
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
      if (currentId == player.id) _fresh = true;
    });
    _saveGameState();
  }

  Future<void> _addPlayer() async {
    // What a joiner's points compare to: the totals before this round.
    final totals = _getTotals(includeCurrentRound: false).values;
    final low = totals.reduce(math.min);
    final high = totals.reduce(math.max);
    int? points;
    final player = await showAddPlayerSheet(
      context,
      playerService: _playerService,
      activeIds: _activePlayers.map((p) => p.id).toSet(),
      beforeAdd: (name) async {
        points = await showStartingPointsSheet(
          context,
          title: _fill('sheet_start_title', {'name': name}),
          message: low == high
              ? null
              : _fill('sheet_start_message', {
                  'low': sheetScore(low),
                  'high': sheetScore(high),
                }),
        );
        return points != null;
      },
    );
    if (player == null || !mounted) return;
    if (_activePlayers.any((p) => p.id == player.id)) return;
    setState(() {
      _activePlayers.add(player);
      _scores[player.id] = '';
      _joins[player.id] = (points: points ?? 0, after: _rounds.length);
      // They played none of the earlier rounds, including any scores left
      // from before they were removed.
      for (final round in _rounds) {
        round.remove(player.id);
      }
      _currentRound?[player.id] = 0;
      if (_isInputExpanded) _roundEntryPlayerIds.add(player.id);
    });
    _saveGameState();
  }

  // ---------------------------------------------------------------------------
  // Leaving

  /// Close button and system back: leaves whatever is open, innermost first.
  Future<void> _back() async {
    final language = context.read<LanguageService>();
    if (_fix != null) {
      _closeFix();
      return;
    }
    if (_isInputExpanded) {
      final typed = _scores.values.any((text) => text.isNotEmpty);
      final discard =
          !typed ||
          await confirmTrackingAction(
            context,
            title: _fill('sheet_discard_title', {'n': '${_rounds.length + 1}'}),
            message: language.translate('sheet_discard_message'),
            confirmLabel: language.translate('sheet_discard'),
            cancelLabel: language.translate('sheet_keep_writing'),
          );
      if (discard && mounted && _isInputExpanded) _cancelRound();
      return;
    }
    final leave =
        _rounds.isEmpty ||
        await confirmTrackingAction(
          context,
          title: language.translate('sheet_exit_title'),
          message: language.translate('sheet_exit_message'),
          confirmLabel: language.translate('sheet_exit'),
          cancelLabel: language.translate('sheet_keep_playing'),
        );
    if (!leave || !mounted) return;
    _gameStateService.clearGameState();
    Navigator.of(context).pop();
  }

  Future<void> _declareWinner() async {
    if (_isFinishing || _rounds.isEmpty || _isInputExpanded || _fix != null) {
      return;
    }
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
    final winners = [
      for (final entry in rankings)
        if (winnerIds.contains(entry.key.id)) entry.key.name,
    ];
    final result = _fill(
      winners.length == 1 ? 'sheet_finish_one' : 'sheet_finish_shared',
      {
        'names': languageService.joinNames(winners),
        'score': sheetScore(rankings.first.value),
      },
    );
    final game = PlayedGame(
      finishedAt: DateTime.now(),
      players: [for (final entry in rankings) entry.key],
      rounds: [..._rounds, ?_currentRound],
      joins: Map.of(_joins),
    );
    bool awardRequested = false;
    bool saving = false;
    bool saveFailed = false;

    final confirmed = await showPaperSheet<bool>(
      context,
      dismissible: false,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) => PopScope(
          canPop: !awardRequested,
          child: PaperSheet(
            key: const ValueKey('finish-sheet'),
            title: languageService.translate('sheet_finish_title'),
            message: saveFailed
                ? languageService.translate('finish_save_failed')
                : result,
            children: [
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (saving) return;
                        updateSheet(() => saving = true);
                        try {
                          if (!awardRequested) {
                            awardRequested = true;
                            // Both are queued at once, so a retry has both.
                            await Future.wait([
                              _playerService.incrementWins(winnerIds),
                              _historyService.addGame(game),
                            ]);
                          }
                          // A retry reuses the failed award snapshot, never increments again.
                          await LocalWrites.flush();
                          await _gameStateService.clearGameState();
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop(true);
                          }
                        } catch (error) {
                          debugPrint('Could not finish game: $error');
                          if (sheetContext.mounted) {
                            updateSheet(() {
                              saving = false;
                              saveFailed = true;
                            });
                          }
                        }
                      },
                style: sheetButton(background: sheetRed),
                child: saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        languageService.translate(
                          saveFailed ? 'sheet_retry' : 'sheet_finish_game',
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              PaperTextButton(
                label: languageService.translate('sheet_keep_playing'),
                onPressed: awardRequested
                    ? null
                    : () => Navigator.of(sheetContext).pop(false),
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
            joins: game.joins,
          ),
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Layout

  /// Translation of [key] with each `{name}` slot filled in.
  String _fill(String key, Map<String, String> values) {
    var text = context.read<LanguageService>().translate(key);
    values.forEach((slot, value) => text = text.replaceAll('{$slot}', value));
    return text;
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LanguageService>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: sheetInk,
        // The sheets handle the keyboard; the score sheet behind stays put.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            const Positioned.fill(child: TableBackground()),
            LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxHeight < 520 && constraints.maxWidth >= 600
                  ? _landscape(constraints)
                  : _portrait(constraints),
            ),
          ],
        ),
      ),
    );
  }

  bool get _padOpen => _isInputExpanded || _fix != null;

  /// Title, sheet, then the keypad or the round buttons.
  Widget _portrait(BoxConstraints constraints) {
    final keyHeight = (constraints.maxHeight * 0.057).clamp(38.0, 52.0);
    Widget page(double width, Widget child) => Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    );
    return Column(
      children: [
        SafeArea(bottom: false, child: page(900, _topBar())),
        Expanded(
          child: SafeArea(
            top: false,
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _sheet(),
                ),
              ),
            ),
          ),
        ),
        if (_padOpen) ...[
          const SizedBox(height: 12),
          ColoredBox(
            color: sheetInk,
            child: SafeArea(top: false, child: page(560, _pad(keyHeight))),
          ),
        ] else
          SafeArea(top: false, child: page(900, _actions())),
      ],
    );
  }

  /// Short, wide screens: the sheet takes the full height on the left, with
  /// the title and the keypad or buttons beside it.
  Widget _landscape(BoxConstraints constraints) {
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
              child: _sheet(),
            ),
          ),
          SizedBox(
            width: (constraints.maxWidth * 0.5).clamp(330.0, 380.0),
            child: Column(
              children: [
                _topBar(),
                Expanded(
                  child: _padOpen
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(6, 0, 12, 12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: ColoredBox(
                              color: sheetInk,
                              child: SingleChildScrollView(
                                child: _pad(
                                  _landscapeKey(constraints.maxHeight),
                                  winsBeside: true,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Align(
                          alignment: Alignment.bottomCenter,
                          child: _actions(),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Four rows of keys share the height the title and player line leave.
  double _landscapeKey(double height) =>
      ((height - MediaQuery.paddingOf(context).vertical - 166) / 4).clamp(
        34.0,
        52.0,
      );

  Widget _topBar() {
    final style = IconButton.styleFrom(
      backgroundColor: sheetInk,
      foregroundColor: Colors.white,
      minimumSize: const Size.square(44),
    );
    final language = context.read<LanguageService>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('close'),
            onPressed: _back,
            tooltip: language.translate(_padOpen ? 'sheet_back' : 'sheet_exit'),
            icon: const Icon(Icons.close_rounded),
            style: style,
          ),
          Expanded(
            child: Text(
              _fill('sheet_round', {
                'n': '${(_fix?.round ?? _rounds.length) + 1}',
              }),
              key: const ValueKey('round-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: sheetText(28, color: Colors.white, height: 1.1).copyWith(
                shadows: const [Shadow(color: Colors.black87, blurRadius: 8)],
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('players'),
            onPressed: _showPlayers,
            tooltip: language.translate('sheet_players'),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            style: style,
          ),
        ],
      ),
    );
  }

  Widget _sheet() {
    final totals = _getTotals();
    final fix = _fix;
    final next = {'n': '${_rounds.length + 1}'};
    final starts = startingPoints(_joins);
    return ScoreSheet(
      players: List.of(_activePlayers),
      totals: totals,
      ranks: _rounds.isEmpty && _currentRound == null && starts.isEmpty
          ? const {}
          : {
              for (final p in _activePlayers)
                p.id: scoreRank(totals.values, totals[p.id]!),
            },
      rounds: _rounds,
      draft: _isInputExpanded ? Map.of(_scores) : null,
      activeRound: fix?.round ?? (_isInputExpanded ? _rounds.length : null),
      activePlayerId: fix?.id ?? (_isInputExpanded ? _currentId : null),
      activeText: fix?.text ?? (_isInputExpanded ? _scores[_currentId]! : ''),
      onCell: _onCell,
      writeLabel: _fill('sheet_tap', next),
      onWrite: _padOpen ? null : _expandInput,
      placeLabel: context.read<LanguageService>().place,
      roundLabel: context.read<LanguageService>().translate('sheet_round_word'),
      starts: starts,
      startLabel: context.read<LanguageService>().translate('sheet_start'),
    );
  }

  Widget _pad(double keyHeight, {bool winsBeside = false}) {
    final language = context.read<LanguageService>();
    final totals = _getTotals();
    final fix = _fix;
    final id = fix?.id ?? _currentId;
    final errorKey = fix == null ? _scoreError(id, _padText) : _fixError;
    // A lone minus is only an error once someone tries to move on.
    final showError = errorKey != null && (_showError || _padText != '-');
    final position = _roundEntryPlayerIds.indexOf(id);
    final hasNext =
        fix == null &&
        position >= 0 &&
        position < _roundEntryPlayerIds.length - 1;
    String nameOf(String id) =>
        _activePlayers.firstWhere((p) => p.id == id).name;

    final pad = Focus(
      focusNode: _entryFocus,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: ScorePad(
        playerName: nameOf(id),
        summary: fix != null
            ? _fill('sheet_was', {
                'score': sheetScore(_rounds[fix.round][id] ?? 0),
              })
            : _fill('sheet_total', {
                'before': sheetScore(totals[id]! - (_currentRound?[id] ?? 0)),
                'after': errorKey == null ? sheetScore(totals[id]!) : '?',
              }),
        error: showError ? language.translate(errorKey) : null,
        onKey: _onPadKey,
        onWin: _applyWin,
        translate: language.translate,
        backLabel: language.translate(
          fix == null ? 'sheet_back' : 'sheet_cancel',
        ),
        onBack: fix != null
            ? _closeFix
            : position > 0
            ? _previous
            : null,
        nextLabel: language.translate(
          fix != null
              ? 'sheet_save'
              : hasNext
              ? 'sheet_next'
              : 'sheet_save_round',
        ),
        nextName: hasNext ? nameOf(_roundEntryPlayerIds[position + 1]) : null,
        onNext: _next,
        keyHeight: keyHeight,
        winsBeside: winsBeside,
      ),
    );
    // Key labels already shrink to fit; larger text here would only push the
    // sheet off small screens.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: pad);
  }

  Widget _actions() {
    final language = context.read<LanguageService>();
    Widget label(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: ElevatedButton(
              key: const ValueKey('write-round'),
              onPressed: _expandInput,
              style: sheetButton(
                background: sheetRed,
                height: 58,
                fontSize: 21,
              ),
              child: label(
                _fill('sheet_write', {'n': '${_rounds.length + 1}'}),
              ),
            ),
          ),
          if (_rounds.isNotEmpty) ...[
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                key: const ValueKey('finish'),
                onPressed: _declareWinner,
                style: sheetButton(
                  background: sheetInk,
                  height: 58,
                  fontSize: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: label(language.translate('sheet_finish')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
