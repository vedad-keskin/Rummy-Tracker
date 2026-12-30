import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/players_section/players_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder card(String id) => find.byKey(ValueKey('player-$id'));
Finder action(String name) => find.byKey(ValueKey('card-$name'));

Map<String, Object> roster(int extra, {String language = 'en'}) => {
  'app_language': language,
  'rummy_players': jsonEncode([
    {'id': 'mia', 'name': 'Mia', 'wins': 3},
    {'id': 'leo', 'name': 'Leo', 'wins': 0},
    if (extra > 0) {'id': 'long', 'name': 'Alexandria Montgomery', 'wins': 12},
    for (var i = 1; i < extra; i++) {'id': '$i', 'name': 'P$i', 'wins': 0},
  ]),
};

Future<void> open(WidgetTester tester) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => BackgroundService()),
      ],
      child: const MaterialApp(home: PlayersScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<List<(String, int)>> saved() async => [
  for (final p
      in jsonDecode(
            (await SharedPreferences.getInstance()).getString('rummy_players')!,
          )
          as List)
    (p['name'] as String, p['wins'] as int),
];

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  // One test for everything that saves: LocalWrites is a static queue.
  testWidgets('Players can be added, renamed and deleted on their cards', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(roster(0));
    await open(tester);
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // Only one card is turned over at a time.
    expect(find.text('3 wins'), findsOneWidget);
    expect(action('delete'), findsNothing);
    await tap(card('mia'));
    expect(action('delete'), findsOneWidget);
    await tap(card('leo'));
    expect(action('delete'), findsOneWidget);
    expect(find.text('3 wins'), findsOneWidget);
    await tap(action('turn-back'));
    expect(action('delete'), findsNothing);

    // A name that is taken is refused; changing its own letters is fine.
    await tap(card('mia'));
    await tap(action('rename'));
    await tester.enterText(find.byType(TextField), 'LEO');
    await tap(find.text('Save name'));
    expect(find.text('Player already exists!'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  ');
    await tap(find.text('Save name'));
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'MIA');
    await tap(find.text('Save name'));
    expect(find.byType(TextField), findsNothing);
    expect(action('rename'), findsNothing);
    expect(await saved(), [('MIA', 3), ('Leo', 0)]);

    // Deleting asks first and says what is lost.
    await tap(card('mia'));
    await tap(action('delete'));
    expect(find.text('Delete MIA?'), findsOneWidget);
    expect(find.textContaining('3 wins on the ranking'), findsOneWidget);
    await tap(find.text('Keep player'));
    expect(await saved(), hasLength(2));
    await tap(action('delete'));
    await tap(find.text('Delete player'));
    expect(await saved(), [('Leo', 0)]);
    expect(card('mia'), findsNothing);

    // The last player stays.
    await tap(card('leo'));
    await tap(action('delete'));
    expect(find.text('Keep at least one player'), findsOneWidget);
    await tap(find.text('Done'));
    expect(await saved(), [('Leo', 0)]);

    // Both ways to add a player.
    for (final (key, name) in [('add-player', 'Zoe'), ('new-player', 'Ana')]) {
      await tap(find.byKey(ValueKey(key)));
      await tester.enterText(find.byType(TextField), name);
      await tap(find.text('Add'));
      expect(find.text(name).hitTestable(), findsOneWidget);
    }
    expect(await saved(), [('Leo', 0), ('Zoe', 0), ('Ana', 0)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Both sides of the cards fit every screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (size, textScale, language) in [
      (const Size(320, 568), 1.0, 'en'),
      (const Size(320, 568), 2.0, 'bs'),
      (const Size(640, 360), 1.0, 'bs'),
      (const Size(844, 390), 2.0, 'en'),
      (const Size(390, 844), 1.0, 'bs'),
      (const Size(768, 1024), 1.0, 'en'),
    ]) {
      final reason = '$size, text $textScale, $language';
      SharedPreferences.setMockInitialValues(roster(9, language: language));
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await open(tester);
      expect(tester.takeException(), isNull, reason: reason);

      await Scrollable.ensureVisible(
        tester.element(card('long')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(card('long'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: reason);
      final bounds = tester.getRect(card('long'));
      for (final name in ['rename', 'delete', 'turn-back']) {
        final button = tester.getRect(action(name));
        expect(button.height, greaterThanOrEqualTo(48), reason: reason);
        expect(bounds.contains(button.topLeft), isTrue, reason: reason);
        expect(bounds.bottom, greaterThan(button.bottom), reason: reason);
        expect(action(name).hitTestable(), findsOneWidget, reason: reason);
      }

      final add = find.byKey(const ValueKey('new-player'));
      await tester.scrollUntilVisible(add, 150);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: reason);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });
}
