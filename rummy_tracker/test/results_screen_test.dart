import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/score_chart.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Own file: LocalWrites is a static queue, so it needs a fresh isolate.
void main() {
  testWidgets('Results chart, extra standings and play again fit and work', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final players = [
      for (var i = 0; i < 6; i++) Player(id: '$i', name: 'Player number $i'),
    ];
    // The selection screen only keeps players that are still in the roster.
    SharedPreferences.setMockInitialValues({
      'rummy_players': jsonEncode([for (final p in players) p.toJson()]),
    });
    final rounds = [
      {for (var i = 0; i < 6; i++) '$i': i * 15 - 20},
      {for (var i = 0; i < 6; i++) '$i': i * 10},
    ];
    final rankings = [
      for (final p in players)
        MapEntry(p, rounds.fold(0, (sum, r) => sum + r[p.id]!)),
    ];
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageService()),
          ChangeNotifierProvider(create: (_) => BackgroundService()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.25)),
            child: child!,
          ),
          home: PhaseThreeWinScreen(rankings: rankings, rounds: rounds),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Player number 0 wins'), findsOneWidget);
    expect(find.text('with −20 points'), findsOneWidget);
    for (var i = 1; i < 6; i++) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('result-$i')),
          matching: find.text(['2nd', '3rd', '4th', '5th', '6th'][i - 1]),
        ),
        findsOneWidget,
      );
    }
    // Rows show only the total, no second number.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('result-5')),
        matching: find.byType(Text),
      ),
      findsNWidgets(3),
    );
    expect(tester.takeException(), isNull);

    // The button turns the card over to the analytics and back.
    final analytics = find.byKey(const ValueKey('analytics'));
    final back = find.byKey(const ValueKey('win-analytics'));
    expect(back, findsNothing);
    Future<void> turn() async {
      await tester.ensureVisible(analytics);
      await tester.pumpAndSettle();
      await tester.tap(analytics);
      await tester.pumpAndSettle();
    }

    await turn();
    expect(back, findsOneWidget);
    expect(find.text('Totals by round'), findsOneWidget);
    expect(find.text('Round 2'), findsOneWidget);
    Finder moment(String key, String text) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.text(text),
    );
    expect(moment('win_best', 'Player number 0, round 1'), findsOneWidget);
    expect(moment('win_best', '−20'), findsOneWidget);
    expect(moment('win_worst', '55'), findsOneWidget);
    expect(moment('win_lead', 'Round 1'), findsOneWidget);
    expect(moment('win_margin', '25'), findsOneWidget);
    // Touching the chart reads an earlier round.
    final chart = find.byType(ScoreChart);
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(chart) + const Offset(42, 90));
    await tester.pumpAndSettle();
    expect(find.text('Round 0'), findsOneWidget);
    await turn();
    expect(back, findsNothing);
    expect(find.text('Player number 0 wins'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('play-again')));
    // Navigation waits for the selection write to land.
    await tester.runAsync(() => LocalWrites.flush());
    await tester.pumpAndSettle();
    expect(find.byType(PhaseThreeWinScreen), findsNothing);
    expect(await PlayerService().loadSelectedPlayerIds(), {
      for (final p in players) p.id,
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
