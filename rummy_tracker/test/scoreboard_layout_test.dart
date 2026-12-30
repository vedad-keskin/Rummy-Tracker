import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_three_win.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/tracking/score_pad.dart';
import 'package:rummy_tracker/game_flow/tracking/score_sheet.dart';
import 'package:rummy_tracker/offline_db/game_state_service.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _players = [
  Player(id: 'ana', name: 'QA_Ana'),
  Player(id: 'ben', name: 'QA_Ben'),
  Player(id: 'mia', name: 'Alexandria Montgomery'),
];

Future<void> _open(
  WidgetTester tester, {
  required Size size,
  required List<Map<String, int>> rounds,
  double textScale = 1,
  List<Player>? players,
}) {
  final roster = players ?? _players;
  return _show(
    tester,
    size: size,
    textScale: textScale,
    home: PhaseTwoTrackingScreen(
      selectedPlayers: roster,
      savedState: GameState(
        selectedPlayerIds: [for (final p in roster) p.id],
        rounds: rounds,
      ),
    ),
  );
}

Future<void> _show(
  WidgetTester tester, {
  required Size size,
  required Widget home,
  double textScale = 1,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  addTearDown(tester.view.reset);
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
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

/// Every score on screen is laid out on one line and wide enough for all of
/// its digits: nothing wraps (`214748` / `3647`) or runs past its box.
void _expectScoresFit(WidgetTester tester, String reason) {
  final score = RegExp(r'^[+\-−]?\d+(\.\d[KMBT])?$');
  var checked = 0;
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText();
    if (!score.hasMatch(text)) continue;
    checked++;
    final needed = paragraph.getMaxIntrinsicWidth(double.infinity);
    expect(
      paragraph.size.width,
      greaterThanOrEqualTo(needed - 0.5),
      reason: '$text is cut off: $reason',
    );
    final lines = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    expect(
      lines.map((box) => box.top).toSet(),
      hasLength(1),
      reason: '$text wraps: $reason',
    );
  }
  expect(checked, greaterThan(0), reason: reason);
}

void main() {
  // A key or cell that is off screen or covered must fail, not just warn.
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  // The closed-testing finding: valid boundary scores wrapped and overlapped.
  final boundaryRounds = [
    {'ana': 2147483647, 'ben': 0, 'mia': -2147483648},
    {'ana': 1, 'ben': -40, 'mia': -2147483648},
  ];

  for (final size in const [
    Size(320, 568),
    Size(360, 800),
    Size(384, 832),
    Size(760, 360),
    Size(1024, 768),
  ]) {
    for (final scale in const [1.0, 1.3]) {
      final reason = '$size at text scale $scale';
      testWidgets('Boundary scores stay on one line at $reason', (
        tester,
      ) async {
        await _open(
          tester,
          size: size,
          rounds: boundaryRounds,
          textScale: scale,
        );
        _expectScoresFit(tester, 'sheet, $reason');
        // Every score stays inside its own column.
        final sheet = tester.getRect(find.byType(ScoreSheet));
        for (final p in _players) {
          final column = tester.getRect(find.byKey(ValueKey('cell-0-${p.id}')));
          expect(sheet.left, lessThanOrEqualTo(column.left), reason: reason);
          expect(sheet.right, greaterThanOrEqualTo(column.right - 0.5));
          for (final box in [
            find.byKey(ValueKey('total-${p.id}')),
            find.descendant(
              of: find.byKey(ValueKey('cell-0-${p.id}')),
              matching: find.byType(FittedBox),
            ),
          ]) {
            final rect = tester.getRect(box);
            expect(rect.left, greaterThanOrEqualTo(column.left - 0.5));
            expect(rect.right, lessThanOrEqualTo(column.right + 0.5));
          }
        }

        await tester.tap(find.byKey(const ValueKey('write-round')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cell-2-mia')));
        await tester.pumpAndSettle();
        for (final key in ['sign', '2', '1', '4', '7', '4', '8', '3']) {
          await tester.tap(find.byKey(ValueKey('key-$key')));
          await tester.pumpAndSettle();
        }
        _expectScoresFit(tester, 'entry, $reason');
        // The cell being written stays in view, clear of the keypad.
        final active = tester.getRect(
          find.byKey(const ValueKey('score-display')),
        );
        final visible = tester.getRect(find.byType(ScoreSheet));
        expect(visible.contains(active.topLeft), isTrue, reason: reason);
        expect(visible.contains(active.bottomRight), isTrue, reason: reason);
        expect(
          visible.overlaps(tester.getRect(find.byType(ScorePad))),
          isFalse,
          reason: reason,
        );
        expect(tester.takeException(), isNull, reason: reason);
        await _close(tester);
      });
    }
  }

  for (final (size, scale) in const [
    (Size(320, 700), 1.3),
    (Size(384, 832), 1.0),
  ]) {
    testWidgets('Boundary totals stay on one line on the results at $size', (
      tester,
    ) async {
      final players = [..._players, Player(id: 'leo', name: 'Leonardo')];
      final totals = [-4294967296, -2147483763, 2147483647, 4294967294];
      await _show(
        tester,
        size: size,
        textScale: scale,
        home: PhaseThreeWinScreen(
          rankings: [
            for (var i = 0; i < 4; i++) MapEntry(players[i], totals[i]),
          ],
          rounds: [
            {for (var i = 0; i < 4; i++) players[i].id: totals[i] ~/ 2},
            {
              for (var i = 0; i < 4; i++)
                players[i].id: totals[i] - totals[i] ~/ 2,
            },
          ],
        ),
      );
      _expectScoresFit(tester, 'results, $size');
      expect(tester.takeException(), isNull);
      await _close(tester);
    });
  }

  testWidgets('Forty rounds stay reachable, latest first in view', (
    tester,
  ) async {
    await _open(
      tester,
      size: const Size(360, 800),
      rounds: [
        for (var i = 0; i < 40; i++) {'ana': -40, 'ben': i, 'mia': 5},
      ],
    );
    expect(
      find.byKey(const ValueKey('round-40')).hitTestable(),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('write-line')).hitTestable(), findsOne);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cell-0-ana')).hitTestable(),
      findsOneWidget,
    );
    // Starting a round brings its line back into view above the keypad.
    await tester.tap(find.byKey(const ValueKey('write-round')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cell-40-ana')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('A new round comes fully into view in landscape', (tester) async {
    await _open(
      tester,
      size: const Size(640, 360),
      rounds: [
        for (var i = 0; i < 12; i++) {'ana': -40, 'ben': i, 'mia': 5},
      ],
    );
    // Far enough up that the end of the list is not laid out.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('round-12')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('write-round')));
    await tester.pumpAndSettle();
    final sheet = tester.getRect(find.byType(CustomScrollView));
    final cell = tester.getRect(find.byKey(const ValueKey('cell-12-ana')));
    expect(cell.top, greaterThanOrEqualTo(sheet.top - 0.5));
    expect(cell.bottom, lessThanOrEqualTo(sheet.bottom + 0.5));
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('Twelve players scroll sideways and follow the entry', (
    tester,
  ) async {
    final players = [
      for (var i = 0; i < 12; i++) Player(id: '$i', name: 'Player $i'),
    ];
    await _open(
      tester,
      size: const Size(360, 800),
      players: players,
      rounds: [
        {for (var i = 0; i < 12; i++) '$i': i * 10},
      ],
    );
    // The write line is centred on the visible sheet, also when scrolled.
    for (final offset in [0.0, -100.0]) {
      await tester.drag(find.byType(ScoreSheet), Offset(offset, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('Tap to write round 2')).dx,
        moreOrLessEquals(180, epsilon: 1),
      );
    }
    await tester.tap(find.byKey(const ValueKey('write-round')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      expect(
        find.byKey(ValueKey('cell-1-$i')).hitTestable(),
        findsOneWidget,
        reason: 'player $i',
      );
      expect(
        tester.getRect(find.byKey(ValueKey('cell-1-$i'))).right,
        lessThanOrEqualTo(348.5),
      );
      // The round number stays pinned at the left edge.
      expect(
        tester.getRect(find.byKey(const ValueKey('round-2'))).left,
        lessThan(42),
      );
      if (i < 11) await tester.tap(find.byKey(const ValueKey('pad-next')));
      await tester.pumpAndSettle();
    }
    // Removing someone narrows the scrolled sheet: the round numbers stay at
    // its left edge and the cell being written stays in view.
    for (final removed in ['3', '4']) {
      await tester.tap(find.byKey(const ValueKey('players')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('remove-$removed')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byKey(const ValueKey('round-2'))).dx,
        moreOrLessEquals(27, epsilon: 1),
        reason: 'after removing $removed',
      );
      expect(
        find.byKey(const ValueKey('cell-1-11')).hitTestable(),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('A very wide window lays out without errors', (tester) async {
    await _open(
      tester,
      size: const Size(2400, 1200),
      rounds: [
        {'ana': -40, 'ben': 25, 'mia': -500},
      ],
    );
    await tester.tap(find.byKey(const ValueKey('write-round')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-display')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });
}
