import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_one_selection.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder card(String id) => find.byKey(ValueKey('player-$id'));
final start = find.byKey(const ValueKey('start-game'));

/// The card shows its paper side.
bool faceUp(WidgetTester tester, String id) =>
    tester
        .widget<Material>(
          find.descendant(of: card(id), matching: find.byType(Material)),
        )
        .color ==
    sheetPaper;

Future<void> openSelection(WidgetTester tester) async {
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
}

Future<List<String>?> savedSelection() async =>
    (await SharedPreferences.getInstance()).getStringList('rummy_selected_ids');

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'rummy_players': jsonEncode([
        {'id': 'mia', 'name': 'Mia', 'wins': 3},
        {'id': 'leo', 'name': 'Leo', 'wins': 1},
        {'id': 'long', 'name': 'Alexandria Montgomery', 'wins': 12},
        for (var i = 4; i <= 10; i++)
          {'id': '$i', 'name': 'Player $i', 'wins': 0},
      ]),
      'rummy_selected_ids': ['mia', 'leo'],
    });
  });

  // One test for everything that saves: LocalWrites is a static queue.
  testWidgets('Cards turn over, new players join and the game starts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.reset);
    await openSelection(tester);
    expect(find.text('Start with 2 players'), findsOneWidget);
    expect(find.text('3 wins'), findsOneWidget);
    expect(find.text('1 win'), findsOneWidget);
    expect(faceUp(tester, 'mia'), isTrue);
    expect(faceUp(tester, 'long'), isFalse);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(card('mia')),
      isSemantics(
        label: 'Mia, 3 wins',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();

    // One player is not enough, and the button says so.
    await tester.tap(card('mia'));
    await tester.pumpAndSettle();
    expect(faceUp(tester, 'mia'), isFalse);
    expect(await savedSelection(), ['leo']);
    expect(find.text('Pick at least 2 players'), findsOneWidget);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.byType(PhaseTwoTrackingScreen), findsNothing);
    await tester.tap(card('mia'));
    await tester.pumpAndSettle();
    expect(faceUp(tester, 'mia'), isTrue);

    // A taken name is refused; a new one is dealt in at once.
    await tester.tap(find.byKey(const ValueKey('new-player')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mia');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Player already exists!'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Zoe');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Zoe'), findsOneWidget);
    expect(find.text('Start with 3 players'), findsOneWidget);
    expect(await savedSelection(), hasLength(3));

    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PhaseTwoTrackingScreen>(find.byType(PhaseTwoTrackingScreen))
          .selectedPlayers
          .map((player) => player.name),
      ['Mia', 'Leo', 'Zoe'],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cards fit every screen and reduced motion turns at once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    for (final (size, textScale, language) in [
      (const Size(320, 568), 1.0, 'en'),
      (const Size(320, 568), 2.0, 'bs'),
      (const Size(640, 360), 1.0, 'bs'),
      (const Size(844, 390), 2.0, 'en'),
      (const Size(360, 800), 2.0, 'bs'),
      (const Size(768, 1024), 1.0, 'en'),
    ]) {
      final reason = '$size, text $textScale, $language';
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await (await SharedPreferences.getInstance()).setString(
        'app_language',
        language,
      );
      await openSelection(tester);
      expect(tester.takeException(), isNull, reason: reason);
      expect(start.hitTestable(), findsOneWidget, reason: reason);
      expect(
        tester.getRect(start).bottom,
        lessThanOrEqualTo(size.height - 24),
        reason: reason,
      );

      await tester.tap(card('mia'));
      await tester.pump();
      await tester.pump();
      expect(faceUp(tester, 'mia'), isFalse, reason: reason);
      await tester.tap(card('mia'));
      await tester.pump();
      await tester.pump();
      expect(faceUp(tester, 'mia'), isTrue, reason: reason);

      // The long name keeps to its card and the last card can be reached.
      await tester.scrollUntilVisible(find.text('Alexandria Montgomery'), 100);
      final name = tester.renderObject<RenderBox>(
        find.text('Alexandria Montgomery'),
      );
      expect(
        name.size.width,
        lessThan(tester.getSize(card('long')).width),
        reason: reason,
      );
      final add = find.byKey(const ValueKey('new-player'));
      await tester.scrollUntilVisible(add, 150);
      await Scrollable.ensureVisible(tester.element(add), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(add.hitTestable(), findsOneWidget, reason: reason);
      expect(tester.takeException(), isNull, reason: reason);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  test('Wins are counted correctly in both languages', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final language = LanguageService();
    await Future<void>.delayed(Duration.zero);
    expect([0, 1, 2].map(language.winCount), ['0 wins', '1 win', '2 wins']);
    await language.setLanguage('bs');
    expect([0, 1, 2, 4, 5, 12, 21, 22].map(language.winCount), [
      '0 pobjeda',
      '1 pobjeda',
      '2 pobjede',
      '4 pobjede',
      '5 pobjeda',
      '12 pobjeda',
      '21 pobjeda',
      '22 pobjede',
    ]);
  });
}
