import 'dart:convert';
import 'package:rummy_tracker/game_flow/late_join.dart';
import 'local_writes.dart';
import 'player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GameState {
  final List<String> selectedPlayerIds;
  final List<Map<String, int>> rounds;
  final Map<String, int>? currentRound;
  final int currentPlayerIndex;
  final bool isInputExpanded;
  final Map<String, String> scoreControllers; // playerId -> score text
  final List<String> roundEntryPlayerIds;

  /// Players who came into the running game, by id.
  final Map<String, LateJoin> joins;

  GameState({
    required this.selectedPlayerIds,
    required this.rounds,
    this.currentRound,
    this.currentPlayerIndex = 0,
    this.isInputExpanded = false,
    this.scoreControllers = const {},
    this.roundEntryPlayerIds = const [],
    this.joins = const {},
  });

  Map<String, dynamic> toJson() => {
    'selectedPlayerIds': selectedPlayerIds,
    'rounds': rounds.map((round) => round).toList(),
    'currentRound': currentRound,
    'currentPlayerIndex': currentPlayerIndex,
    'isInputExpanded': isInputExpanded,
    'scoreControllers': scoreControllers,
    'roundEntryPlayerIds': roundEntryPlayerIds,
    'joins': lateJoinsToJson(joins),
  };

  factory GameState.fromJson(Map<String, dynamic> json) {
    return GameState(
      selectedPlayerIds: List<String>.from(json['selectedPlayerIds'] ?? []),
      rounds:
          (json['rounds'] as List<dynamic>?)
              ?.map((round) => Map<String, int>.from(round))
              .toList() ??
          [],
      currentRound: json['currentRound'] != null
          ? Map<String, int>.from(json['currentRound'])
          : null,
      currentPlayerIndex: json['currentPlayerIndex'] ?? 0,
      isInputExpanded: json['isInputExpanded'] ?? false,
      scoreControllers: json['scoreControllers'] != null
          ? Map<String, String>.from(json['scoreControllers'])
          : {},
      roundEntryPlayerIds: List<String>.from(json['roundEntryPlayerIds'] ?? []),
      joins: lateJoinsFromJson(json['joins']),
    );
  }

  bool get hasGameInProgress =>
      rounds.isNotEmpty ||
      currentRound != null ||
      isInputExpanded ||
      startingPoints(joins).isNotEmpty;
}

class GameStateService {
  static const String _storageKey = 'rummy_game_state';

  Future<void> saveGameState(GameState state) {
    final encoded = jsonEncode(state.toJson());
    return LocalWrites.run(_storageKey, () async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.setString(_storageKey, encoded);
    });
  }

  Future<GameState?> loadGameState() async {
    final prefs = await SharedPreferences.getInstance();
    final String? stateJson = prefs.getString(_storageKey);

    if (stateJson == null) {
      return null;
    }

    try {
      final Map<String, dynamic> decoded = jsonDecode(stateJson);
      return GameState.fromJson(decoded);
    } catch (e) {
      return null;
    }
  }

  /// The unfinished game, if at least two of its players still exist.
  Future<({GameState state, List<Player> players})?> loadOpenGame() async {
    final state = await loadGameState();
    if (state == null || !state.hasGameInProgress) return null;
    final players = (await PlayerService().loadPlayers())
        .where((player) => state.selectedPlayerIds.contains(player.id))
        .toList();
    return players.length < 2 ? null : (state: state, players: players);
  }

  Future<void> clearGameState() => LocalWrites.run(_storageKey, () async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.remove(_storageKey);
  });

  Future<bool> hasGameInProgress() async {
    final state = await loadGameState();
    return state?.hasGameInProgress ?? false;
  }
}
