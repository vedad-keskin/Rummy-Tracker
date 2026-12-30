import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The cloths of classic card tables. [id] is what is saved; 1, 3, 4 and 5 were
/// pictures once, and their tables kept the color.
enum CardTable {
  green(1, Color(0xFF1C7446)),
  teal(4, Color(0xFF0C5F70)),
  royal(6, Color(0xFF2260B4)),
  midnight(3, Color(0xFF335089)),
  purple(7, Color(0xFF61408F)),
  burgundy(5, Color(0xFF912A44)),
  red(8, Color(0xFFAE2C2C)),
  brown(9, Color(0xFF75492F)),
  olive(10, Color(0xFF5F6A2C)),
  charcoal(11, Color(0xFF4E5259));

  const CardTable(this.id, this.color);

  final int id;

  /// The cloth under the lamp; it gets darker towards the edges.
  final Color color;

  String get nameKey => 'table_$name';

  RadialGradient get light => RadialGradient(
    center: const Alignment(0, -0.25),
    radius: 1.35,
    colors: [color, Color.lerp(color, Colors.black, 0.42)!],
  );
}

class BackgroundService extends ChangeNotifier {
  static const _tableKey = 'app_background';
  static const _everyGameKey = 'app_new_table_every_game';

  CardTable _table = CardTable.red;
  bool _everyGame = false;
  bool _tableChanged = false;
  bool _everyGameChanged = false;
  bool _disposed = false;

  /// Done once the saved choice is known.
  late final Future<void> loaded;

  BackgroundService() {
    loaded = _load();
  }

  CardTable get table => _table;

  /// Whether each new game is played on another table.
  bool get everyGame => _everyGame;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    final id = prefs.get(_tableKey);
    for (final table in CardTable.values) {
      if (table.id == id && !_tableChanged) _table = table;
    }
    if (!_everyGameChanged) _everyGame = prefs.get(_everyGameKey) == true;
    notifyListeners();
  }

  Future<void> choose(CardTable table) async {
    _table = table;
    _tableChanged = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_tableKey, table.id);
  }

  Future<void> setEveryGame(bool value) async {
    _everyGame = value;
    _everyGameChanged = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_everyGameKey, value);
  }

  /// Call when a new game begins; continuing a saved one keeps its table.
  Future<void> newGame() async {
    if (!_everyGame) return;
    final others = CardTable.values.where((table) => table != _table).toList();
    await choose(others[math.Random().nextInt(others.length)]);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
