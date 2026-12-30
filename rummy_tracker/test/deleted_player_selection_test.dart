import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_one_selection.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Own file: LocalWrites is a static queue, so it needs a fresh isolate.
void main() {
  // Closed-testing finding: a deleted player stayed selected, so the counter
  // said 2 and a game could start with one real player.
  testWidgets('Deleted players are dropped from the saved selection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'rummy_players': jsonEncode([
        {'id': 'mia', 'name': 'Mia', 'wins': 3},
      ]),
      'rummy_selected_ids': ['mia', 'deleted'],
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageService()),
          ChangeNotifierProvider(create: (_) => BackgroundService()),
        ],
        child: const MaterialApp(home: PhaseOneScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pick at least 2 players'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('start-game')));
    await tester.pumpAndSettle();
    expect(find.byType(PhaseTwoTrackingScreen), findsNothing);

    await tester.runAsync(() => LocalWrites.flush());
    expect(await PlayerService().loadSelectedPlayerIds(), {'mia'});
  });
}
