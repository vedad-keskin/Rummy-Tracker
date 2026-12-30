import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/layouts/how_to_play_screen.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('ZillaSlab');
    for (final weight in ['Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/ZillaSlab-$weight.ttf'));
    }
    await font.load();
  });

  testWidgets('Picture steps swipe, fit every screen and close at the end', (
    tester,
  ) async {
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
      SharedPreferences.setMockInitialValues({'app_language': language});
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MultiProvider(
          key: ValueKey(reason),
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => BackgroundService()),
          ],
          child: MaterialApp(navigatorKey: navigator, home: const Text('menu')),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const HowToPlayScreen()),
      );
      await tester.pumpAndSettle();
      final next = find.byKey(const ValueKey('help-next'));
      final back = find.byKey(const ValueKey('help-back'));
      final of = language == 'en' ? 'of' : 'od';
      expect(tester.widget<ElevatedButton>(back).onPressed, isNull);
      final steps = [
        'pick',
        'write',
        'win',
        'lead',
        'fix',
        'players',
        'finish',
        'pause',
      ];
      for (final (index, step) in steps.indexed) {
        // Swiping and the button both go on.
        if (index.isOdd) {
          await tester.tap(next);
        } else if (index > 0) {
          await tester.fling(find.byType(PageView), const Offset(-200, 0), 900);
        }
        await tester.pumpAndSettle();
        expect(find.text('${index + 1} $of 8'), findsOneWidget, reason: reason);
        expect(
          find.byKey(ValueKey('help-$step')).hitTestable(),
          findsOneWidget,
          reason: '$reason, $step',
        );
        // Missing translations show their key.
        expect(find.textContaining('help_'), findsNothing, reason: reason);
        expect(tester.takeException(), isNull, reason: '$reason, $step');
      }
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('7 $of 8'), findsOneWidget, reason: reason);
      await tester.tap(next);
      await tester.pumpAndSettle();
      // On the last step the button closes the page.
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('menu'), findsOneWidget, reason: reason);
    }
  });
}
