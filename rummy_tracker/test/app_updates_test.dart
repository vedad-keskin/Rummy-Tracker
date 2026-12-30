import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/main.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';
import 'package:rummy_tracker/components/update_visuals.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('rummy_tracker/updates');

  testWidgets('Play updates recover, respect cooldown and animate in and out', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calls = <String>[];
    var status = 'available';
    var code = 3;
    var accepted = false;
    var failCheck = false;
    var failInstall = false;
    Completer<Map<String, Object?>>? delayedCheck;
    final messages = tester.binding.defaultBinaryMessenger;
    messages.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'check') {
        if (failCheck) throw PlatformException(code: 'offline');
        return delayedCheck?.future ??
            Future.value({
              'status': status,
              'versionCode': code,
              'downloaded': 0,
              'total': 0,
            });
      }
      if (call.method == 'start') return accepted;
      if (call.method == 'complete' && failInstall) {
        throw PlatformException(code: 'install_failed');
      }
      return null;
    });
    addTearDown(() => messages.setMockMethodCallHandler(channel, null));

    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }

    Future<void> notify(
      String value, {
      int downloaded = 0,
      int total = 0,
    }) async {
      await messages.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('state', {
            'status': value,
            'versionCode': code,
            'downloaded': downloaded,
            'total': total,
          }),
        ),
        (_) {},
      );
      await tester.pump();
    }

    Future<void> resume() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle();
    }

    Future<void> startMenu() async {
      await tester.pumpWidget(const MyApp());
      final menu = find.byType(MainMenuScreen);
      for (var i = 0; i < 20 && menu.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(menu, findsOneWidget);
    }

    Future<void> launch() async {
      await startMenu();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await settle();
      await settle();
    }

    final card = find.byKey(const ValueKey('play-update-card'));
    await startMenu();
    await tester.pump(const Duration(milliseconds: 1900));
    expect(calls, isEmpty, reason: 'Wait for the whole intro');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    await settle();
    await settle();
    expect(calls.where((call) => call == 'check'), isNotEmpty);
    expect(calls.where((call) => call == 'start'), hasLength(1));
    expect(prefs.getInt('playUpdatePromptAt.$code'), isNotNull);
    expect(card, findsNothing);
    await resume();
    await tester.pumpWidget(const SizedBox.shrink());
    await launch();
    expect(calls.where((call) => call == 'start'), hasLength(1));
    code++;
    await resume();
    expect(calls.where((call) => call == 'start'), hasLength(2));
    await prefs.setInt('playUpdatePromptAt.$code', 0);
    accepted = true;
    await resume();
    expect(find.text('Downloading update…'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      isNull,
    );
    await notify('downloading', downloaded: 50, total: 100);
    await settle();
    void expectUpdaterStyle(String text) {
      final rich = tester.widget<RichText>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(rich.text.style!.fontFamily, 'ZillaSlab');
      expect(rich.text.style!.color, sheetInk);
      expect(rich.text.style!.decoration, TextDecoration.none);
    }

    expectUpdaterStyle('Downloading update…');
    expect(find.text('50%'), findsOneWidget);
    final percentage = tester.widget<Text>(find.text('50%'));
    expect(percentage.style!.fontFamily, 'ZillaSlab');
    expect(percentage.style!.decoration, TextDecoration.none);
    expect(percentage.textAlign, TextAlign.center);
    expect(
      tester.getCenter(find.text('50%')).dx,
      tester.getCenter(find.byType(LinearProgressIndicator)).dx,
    );
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      closeTo(0.5, 0.01),
    );

    final compact = tester.getRect(card);
    await notify('downloaded');
    await tester.pump(const Duration(milliseconds: 100));
    final resizing = tester.getRect(card);
    final actions = find.byKey(const ValueKey('play-update-actions'));
    final actionOpacity = tester.widget<Opacity>(
      find.descendant(of: actions, matching: find.byType(Opacity)).first,
    );
    expect(actionOpacity.opacity, inExclusiveRange(0, 1));
    await settle();
    final expanded = tester.getRect(card);
    expect(expanded.height, greaterThan(compact.height));
    expect(resizing.height, inExclusiveRange(compact.height, expanded.height));
    expect(resizing.bottom, compact.bottom);
    expect(expanded.bottom, compact.bottom);
    expectUpdaterStyle('Update ready');
    expect(find.byType(UpdateProgress), findsNothing);
    expect(find.textContaining('Your scores are saved'), findsOneWidget);
    TextStyle buttonTextStyle(String label) => tester
        .widget<RichText>(
          find.descendant(
            of: find.text(label),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    final laterStyle = buttonTextStyle('Later');
    final restartStyle = buttonTextStyle('Restart');
    expect(laterStyle.fontFamily, restartStyle.fontFamily);
    expect(laterStyle.fontSize, restartStyle.fontSize);
    expect(laterStyle.fontWeight, restartStyle.fontWeight);
    code++;
    await notify('downloading', downloaded: 50, total: 100);
    await settle();

    await tester.tap(find.byTooltip('Hide update'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(card, findsOneWidget, reason: 'Keep outgoing card during exit');
    final outgoing = tester.widget<FadeTransition>(
      find.ancestor(of: card, matching: find.byType(FadeTransition)).first,
    );
    expect(outgoing.opacity.value, inExclusiveRange(0, 1));
    await settle();
    expect(card, findsNothing);
    await notify('downloading', downloaded: 60, total: 100);
    await settle();
    expect(card, findsNothing);
    await notify('downloaded');
    await tester.pump(const Duration(milliseconds: 140));
    final incoming = tester.widget<FadeTransition>(
      find.ancestor(of: card, matching: find.byType(FadeTransition)).first,
    );
    expect(incoming.opacity.value, inExclusiveRange(0, 1));
    await settle();
    expect(find.text('Update ready'), findsOneWidget);
    await notify('downloading', downloaded: 99, total: 100);
    await settle();
    expect(
      find.text('Update ready'),
      findsOneWidget,
      reason: 'Ignore late progress',
    );

    // Game/edit/modal routes hide the card and cannot open Play consent.
    final menu = tester.element(find.byType(MainMenuScreen));
    final navigator = Navigator.of(menu);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Game')),
      ),
    );
    await settle();
    await settle();
    final before = calls.length;
    await resume();
    expect(calls.length, before);
    expect(card, findsNothing);
    status = 'downloaded';
    navigator.pop();
    await settle();
    await settle();
    expect(card, findsOneWidget);
    unawaited(
      showDialog<void>(
        context: menu,
        builder: (_) => const AlertDialog(title: Text('Rules')),
      ),
    );
    await settle();
    await settle();
    expect(card, findsNothing);
    navigator.pop();
    await settle();
    await settle();

    delayedCheck = Completer();
    await resume();
    await notify('downloaded');
    delayedCheck.complete({'status': 'available', 'versionCode': code});
    delayedCheck = null;
    await settle();
    expect(find.text('Update ready'), findsOneWidget);
    failInstall = true;
    final pendingSave = Completer<bool>();
    final save = LocalWrites.run('update-test', () => pendingSave.future);
    final completions = calls.where((call) => call == 'complete').length;
    await tester.tap(find.text('Restart'));
    await settle();
    expect(
      calls.where((call) => call == 'complete'),
      hasLength(completions),
      reason: 'Google Play must wait for pending score writes',
    );
    pendingSave.complete(true);
    await save;
    await settle();
    expect(find.text('Could not install update'), findsOneWidget);
    failInstall = false;
    var saveFails = true;
    await expectLater(
      LocalWrites.run('update-test', () async => !saveFails),
      throwsStateError,
    );
    await tester.tap(find.text('Restart'));
    await settle();
    expect(find.text('Could not save your scores'), findsOneWidget);
    expect(
      calls.where((call) => call == 'complete'),
      hasLength(completions + 1),
    );
    saveFails = false;
    await tester.tap(find.text('Try again'));
    await settle();
    expect(find.text('Installing update…'), findsOneWidget);
    await notify('failed');
    await settle();
    expect(find.text('Could not install update'), findsOneWidget);

    // Language and reduced motion update the same host, including small landscape.
    final language = Provider.of<LanguageService>(menu, listen: false);
    await language.setLanguage('bs');
    await notify('downloaded');
    await settle();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final size in [const Size(320, 640), const Size(640, 320)]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      await settle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Kasnije'));
      await settle();
      expect(find.text('Kasnije').hitTestable(), findsOneWidget);
    }
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.tap(find.text('Kasnije'));
    await settle();
    expect(card, findsNothing);
    await resume();
    expect(card, findsNothing, reason: 'Later survives resume');
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    status = 'failed';
    await launch();
    await settle();
    expect(find.text('Preuzimanje je prekinuto'), findsOneWidget);
    await tester.ensureVisible(find.text('Pokušaj ponovo'));
    await settle();
    await tester.tap(find.text('Pokušaj ponovo'));
    await settle();
    expect(calls.last, 'start', reason: 'Explicit retry bypasses cooldown');
    await tester.pumpWidget(const SizedBox.shrink());
    failCheck = true;
    await launch();
    expect(card, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await launch();
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
