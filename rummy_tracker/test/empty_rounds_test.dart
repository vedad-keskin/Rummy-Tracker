import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/game_flow/phase_two_tracking.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';
import 'package:rummy_tracker/offline_db/translations_bs.dart';
import 'package:rummy_tracker/offline_db/translations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (size, language) in [
    (const Size(320, 568), 'en'),
    (const Size(360, 800), 'bs'),
    (const Size(640, 360), 'en'),
  ]) {
    testWidgets('Empty score sheet fits $size in $language', (tester) async {
      SharedPreferences.setMockInitialValues({'app_language': language});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => BackgroundService()),
          ],
          child: MaterialApp(
            home: PhaseTwoTrackingScreen(
              selectedPlayers: [
                Player(id: 'mia', name: 'Mia'),
                Player(id: 'leo', name: 'Leo'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The first line of the empty sheet says how to start.
      final writeLine = find.byKey(const ValueKey('write-line'));
      expect(writeLine.hitTestable(), findsOneWidget);
      expect(
        find.text(
          (language == 'bs' ? bsTranslations : enTranslations)['sheet_tap']!
              .replaceAll('{n}', '1'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('write-round')).hitTestable(),
        findsOneWidget,
      );
      // There is nothing to finish and nobody leads yet.
      expect(find.byKey(const ValueKey('finish')), findsNothing);
      expect(find.byKey(const ValueKey('rank-mia')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(writeLine);
      await tester.pumpAndSettle();
      expect(writeLine, findsNothing);
      expect(
        find.byKey(const ValueKey('cell-0-mia')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    });
  }
}
