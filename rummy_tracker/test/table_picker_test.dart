import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/layouts/table_picker_screen.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/translations_bs.dart';
import 'package:rummy_tracker/offline_db/translations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _open = find.byKey(const ValueKey('change-background'));
Finder _swatch(CardTable table) => find.byKey(ValueKey('table-${table.name}'));

Future<BackgroundService> _pumpMenu(
  WidgetTester tester, [
  Map<String, Object> saved = const {},
]) async {
  SharedPreferences.setMockInitialValues(saved);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => BackgroundService()),
      ],
      child: const MaterialApp(home: MainMenuScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return tester.element(find.byType(MainMenuScreen)).read<BackgroundService>();
}

/// The cloth painted behind [page].
Gradient? _cloth(WidgetTester tester, Type page) {
  final cloth = find.descendant(
    of: find.byType(page),
    matching: find.byType(TableBackground),
  );
  final box = tester.widget<DecoratedBox>(
    find.descendant(of: cloth.first, matching: find.byType(DecoratedBox)).first,
  );
  return (box.decoration as BoxDecoration).gradient;
}

double _contrast(Color a, Color b) {
  final light = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (light[1] + 0.05) / (light[0] + 0.05);
}

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  test('Every table has its own id, names and a color white text reads on', () {
    const all = CardTable.values;
    expect({for (final table in all) table.id}, hasLength(all.length));
    for (final table in all) {
      expect(enTranslations[table.nameKey], isNotNull);
      expect(bsTranslations[table.nameKey], isNotNull);
      expect(
        _contrast(table.color, Colors.white),
        greaterThan(4.5),
        reason: table.name,
      );
      // The navy buttons near the edges must not melt into the cloth.
      expect(
        _contrast(table.light.colors.last, sheetInk),
        greaterThan(1.1),
        reason: table.name,
      );
    }
  });

  testWidgets('A table is tried on first and only used when chosen', (
    tester,
  ) async {
    await _pumpMenu(tester);
    expect(find.byTooltip('Pick a table: Casino Red'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    final backgrounds = await _pumpMenu(tester, {'app_background': 4});
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(find.text('Pick a table'), findsOneWidget);
    expect(find.text('Deep Teal'), findsOneWidget);

    await tester.tap(find.byTooltip('Next table'));
    await tester.pumpAndSettle();
    expect(find.text('Royal Blue'), findsOneWidget);
    await tester.fling(
      find.byKey(const ValueKey('table-preview')),
      const Offset(200, 0),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.text('Deep Teal'), findsOneWidget);
    // Round to the other end.
    for (final name in ['Classic Green', 'Charcoal']) {
      await tester.tap(find.byTooltip('Previous table'));
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(_swatch(CardTable.red));
    await tester.pumpAndSettle();
    expect(find.text('Casino Red'), findsOneWidget);
    expect(_cloth(tester, TablePickerScreen), CardTable.red.light);
    expect(backgrounds.table, CardTable.teal);

    // Leaving changes nothing.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(_cloth(tester, MainMenuScreen), CardTable.teal.light);

    await tester.tap(_open);
    await tester.pumpAndSettle();
    await tester.tap(_swatch(CardTable.green));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this table'));
    await tester.pumpAndSettle();
    expect(find.byType(TablePickerScreen), findsNothing);
    expect(_cloth(tester, MainMenuScreen), CardTable.green.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('app_background'), 1);

    // It is still there after a restart.
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpMenu(tester, {'app_background': 1});
    expect(_cloth(tester, MainMenuScreen), CardTable.green.light);
  });

  testWidgets('Pick a table fits every screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (size, textScale, language) in [
      (const Size(320, 568), 1.0, 'bs'),
      (const Size(320, 568), 2.0, 'bs'),
      (const Size(390, 844), 1.0, 'en'),
      (const Size(390, 844), 2.0, 'bs'),
      (const Size(640, 360), 1.0, 'bs'),
      (const Size(640, 360), 2.0, 'en'),
      (const Size(768, 1024), 1.0, 'en'),
      (const Size(1024, 768), 1.3, 'bs'),
    ]) {
      final reason = '$size, text $textScale, $language';
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await _pumpMenu(tester, {'app_language': language});
      await tester.tap(_open);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: reason);

      final preview = tester.getRect(
        find.byKey(const ValueKey('table-preview')),
      );
      expect(preview.height, greaterThan(130), reason: reason);
      expect(
        preview.bottom,
        lessThanOrEqualTo(size.height - 24),
        reason: reason,
      );
      final use = find.text(
        language == 'en' ? 'Use this table' : 'Koristi ovaj stol',
      );
      for (final table in CardTable.values) {
        await tester.ensureVisible(_swatch(table));
        await tester.pump();
        expect(
          tester.getSize(_swatch(table)).shortestSide,
          greaterThanOrEqualTo(48),
        );
        await tester.tap(_swatch(table));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: reason);
      }
      await tester.ensureVisible(use);
      await tester.pumpAndSettle();
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(find.byType(TablePickerScreen), findsNothing, reason: reason);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('New table every game changes it for new games only', (
    tester,
  ) async {
    final saved = {
      'app_background': 4,
      'rummy_players': jsonEncode([
        for (final id in ['mia', 'leo']) {'id': id, 'name': id, 'wins': 0},
      ]),
    };
    final backgrounds = await _pumpMenu(tester, saved);
    await backgrounds.newGame();
    expect(backgrounds.table, CardTable.teal, reason: 'Off at first');

    await tester.tap(_open);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New table every game'));
    await tester.pumpAndSettle();
    expect(backgrounds.everyGame, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('app_new_table_every_game'), isTrue);
    expect(backgrounds.table, CardTable.teal, reason: 'No new game yet');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(backgrounds.table, CardTable.teal, reason: 'Still choosing');
    await tester.tap(find.text('Start with 2 players'));
    await tester.pumpAndSettle();
    expect(find.byType(PhaseTwoTrackingScreen), findsOneWidget);
    final table = backgrounds.table;
    expect(table, isNot(CardTable.teal));
    expect(_cloth(tester, PhaseTwoTrackingScreen), table.light);
    expect(prefs.getInt('app_background'), table.id);
    for (var game = 0; game < 30; game++) {
      final previous = backgrounds.table;
      await backgrounds.newGame();
      expect(backgrounds.table, isNot(previous));
    }
    expect(tester.takeException(), isNull);
  });
}
