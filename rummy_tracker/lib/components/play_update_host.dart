import 'dart:async';
import 'update_visuals.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/local_writes.dart';

/// Consent and restart stay on the menu, outside games and modal routes.
class PlayUpdateNavigation extends NavigatorObserver {
  TransitionRoute<dynamic>? _top;
  VoidCallback? onChanged;

  bool get reserveSpace => _top?.settings.name == '/menu';
  bool get eligible {
    final top = _top;
    // A route that is measured offstage before it opens looks completed.
    if (top is ModalRoute && top.offstage) return false;
    return top?.settings.name == '/menu' &&
        (top?.animation?.isCompleted ?? true);
  }

  void _changed() => WidgetsBinding.instance.addPostFrameCallback((_) {
    onChanged?.call();
  });

  void _status(AnimationStatus status) => _changed();

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _top?.animation?.removeStatusListener(_status);
    _top = topRoute is TransitionRoute ? topRoute : null;
    _top?.animation?.addStatusListener(_status);
    _changed();
  }

  void close() {
    _top?.animation?.removeStatusListener(_status);
    onChanged = null;
  }
}

class PlayUpdateHost extends StatefulWidget {
  const PlayUpdateHost({
    super.key,
    required this.navigation,
    required this.child,
  });

  final PlayUpdateNavigation navigation;
  final Widget child;

  @override
  State<PlayUpdateHost> createState() => _PlayUpdateHostState();
}

enum _Stage {
  downloading,
  ready,
  installing,
  downloadFailed,
  installFailed,
  saveFailed,
}

class _PlayUpdateHostState extends State<PlayUpdateHost>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('rummy_tracker/updates');
  bool _wasEligible = false;
  bool _checking = false;
  bool _checkPending = false;
  bool _pendingUserInitiated = false;
  bool _completing = false;
  bool _hidden = false;
  int _revision = 0;
  int? _versionCode;
  _Stage? _stage;
  double? _progress;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _eligible => mounted && _supported && widget.navigation.eligible;
  bool get _visible =>
      _eligible &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.navigation.onChanged = _refresh;
    if (_supported) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'state' && mounted) {
          _revision++;
          _receive(call.arguments as Map<Object?, Object?>?);
        }
      });
    }
  }

  void _refresh() {
    if (!mounted) return;
    final eligible = _eligible;
    final becameEligible = eligible && !_wasEligible;
    if (!eligible && _wasEligible) _revision++;
    _wasEligible = eligible;
    setState(() {});
    if (becameEligible) unawaited(_check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check({bool userInitiated = false}) async {
    if (!_visible || _completing) return;
    if (_checking) {
      _checkPending = true;
      _pendingUserInitiated |= userInitiated;
      return;
    }
    userInitiated |= _pendingUserInitiated;
    _pendingUserInitiated = false;
    _checking = true;
    _checkPending = false;
    var starting = userInitiated;
    try {
      final revision = _revision;
      final state = await _channel
          .invokeMapMethod<String, Object?>('check')
          .timeout(const Duration(seconds: 15));
      if (!_visible || revision != _revision) return;
      _receive(state);
      final status = state?['status'];
      if (status == 'available' &&
          _stage != null &&
          _stage != _Stage.downloadFailed) {
        return;
      }
      if (status != 'available' &&
          !(userInitiated && (status == 'failed' || status == 'canceled'))) {
        return;
      }
      final code = state?['versionCode'] as int?;
      if (code == null || code <= 0) return;
      final prefs = await SharedPreferences.getInstance();
      final key = 'playUpdatePromptAt.$code';
      final now = DateTime.now().millisecondsSinceEpoch;
      final previous = prefs.getInt(key);
      if (!userInitiated &&
          previous != null &&
          now - previous < const Duration(days: 1).inMilliseconds) {
        return;
      }
      if (!_visible || revision != _revision) return;
      // Save before consent so dismissal and process death keep the cooldown.
      if (!await prefs.setInt(key, now)) return;
      if (!_visible || revision != _revision) return;
      starting = true;
      final accepted = await _channel.invokeMethod<bool>('start');
      if (!mounted) return;
      if (accepted != true) {
        _receive({'status': 'canceled'});
      } else if (_stage == null || _stage == _Stage.downloadFailed) {
        _receive({'status': 'pending'});
      }
    } catch (error) {
      debugPrint('Could not check Google Play updates: $error');
      if (starting && mounted) _receive({'status': 'failed'});
    } finally {
      _checking = false;
      if (_checkPending && _visible) {
        unawaited(_check(userInitiated: _pendingUserInitiated));
      }
    }
  }

  void _receive(Map<Object?, Object?>? state) {
    if (!mounted) return;
    final code = state?['versionCode'] as int?;
    if (code != null &&
        code > 0 &&
        _versionCode != null &&
        code < _versionCode!) {
      return;
    }
    final newer = code != null && code > 0 && code != _versionCode;
    if (code != null && code > 0) _versionCode = code;
    final status = state?['status'];
    final next = switch (status) {
      'pending' || 'downloading' => _Stage.downloading,
      'downloaded' => _Stage.ready,
      'installing' => _Stage.installing,
      'failed' =>
        _completing || _stage == _Stage.installFailed
            ? _Stage.installFailed
            : _Stage.downloadFailed,
      _ => null,
    };
    if (!newer) {
      // Play can briefly report available before its download status catches up.
      if (status == 'available' && _stage == _Stage.downloading) return;
      final downloaded =
          _stage == _Stage.ready ||
          _stage == _Stage.installFailed ||
          _stage == _Stage.saveFailed ||
          _stage == _Stage.installing;
      if (downloaded && (next == _Stage.downloading || status == 'available')) {
        return;
      }
      if (_completing && _stage == _Stage.installing && next == _Stage.ready) {
        return;
      }
    }
    final total = state?['total'] as num? ?? 0;
    final downloaded = state?['downloaded'] as num? ?? 0;
    setState(() {
      if (status == 'failed' ||
          status == 'canceled' ||
          status == 'unavailable') {
        _completing = false;
      }
      if (newer || next != _stage) _hidden = false;
      _stage = next;
      _progress = total > 0 ? (downloaded / total).clamp(0.0, 1.0) : null;
    });
  }

  Future<void> _install() async {
    if (!_visible || _completing) return;
    setState(() {
      _completing = true;
      _stage = _Stage.installing;
    });
    var saved = false;
    try {
      await LocalWrites.flush().timeout(const Duration(seconds: 8));
      saved = true;
      if (!mounted || !_completing || _stage != _Stage.installing) return;
      if (!_visible) {
        if (mounted) {
          setState(() {
            _completing = false;
            _stage = _Stage.ready;
          });
        }
        return;
      }
      await _channel.invokeMethod<void>('complete');
    } catch (error) {
      debugPrint('Could not finish Google Play update: $error');
      if (mounted) {
        setState(() {
          _completing = false;
          _stage = saved ? _Stage.installFailed : _Stage.saveFailed;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.navigation.close();
    if (_supported) _channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final show = _eligible && _stage != null && !_hidden;
    return Overlay.wrap(
      child: UpdateLayout(
        enabled: _supported && widget.navigation.reserveSpace,
        panel: show ? _card(context) : null,
        child: ExcludeFocus(
          excluding: _completing,
          child: AbsorbPointer(absorbing: _completing, child: widget.child),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final tr = context.watch<LanguageService>().translate;
    final downloading = _stage == _Stage.downloading;
    final installing = _stage == _Stage.installing;
    final failed =
        _stage == _Stage.downloadFailed ||
        _stage == _Stage.installFailed ||
        _stage == _Stage.saveFailed;
    final title = tr(switch (_stage!) {
      _Stage.downloading => 'update_downloading',
      _Stage.ready => 'update_ready',
      _Stage.installing => 'update_installing',
      _Stage.downloadFailed => 'update_download_failed',
      _Stage.installFailed => 'update_install_failed',
      _Stage.saveFailed => 'update_save_failed',
    });
    final detail = tr(switch (_stage!) {
      _Stage.downloading => 'update_downloading_detail',
      _Stage.ready => 'update_ready_detail',
      _Stage.installing => 'update_installing_detail',
      _Stage.downloadFailed => 'update_download_failed_detail',
      _Stage.installFailed => 'update_install_failed_detail',
      _Stage.saveFailed => 'update_save_failed_detail',
    });
    final ready = _stage == _Stage.ready;
    const radius = BorderRadius.all(Radius.circular(10));
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: Color(0xB3000F19), blurRadius: 28, spreadRadius: 2),
        ],
      ),
      child: Material(
        key: const ValueKey('play-update-card'),
        color: sheetPaper,
        // The card lies above the pages, so it brings its own text style.
        textStyle: sheetText(17).copyWith(decoration: TextDecoration.none),
        // The menu's cards behind it are the same paper.
        shape: const RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: sheetInk, width: 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: Builder(
          builder: (context) {
            final content = Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            title,
                            style: sheetText(
                              24,
                              color: failed ? sheetRedInk : sheetInk,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                      if (downloading)
                        IconButton(
                          tooltip: tr('update_hide'),
                          onPressed: () => setState(() => _hidden = true),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: sheetInk,
                          ),
                        ),
                    ],
                  ),
                  if (!downloading) ...[
                    const SizedBox(height: 6),
                    Text(
                      detail,
                      style: sheetText(
                        17,
                        weight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (downloading || installing) ...[
                    SizedBox(height: downloading ? 4 : 12),
                    UpdateProgress(
                      key: const ValueKey('play-update-progress'),
                      value: installing ? null : _progress,
                      color: sheetRed,
                      backgroundColor: sheetInk.withValues(alpha: 0.16),
                      label: title,
                    ),
                  ],
                  if (ready || failed) ...[
                    const SizedBox(height: 14),
                    TweenAnimationBuilder<double>(
                      key: const ValueKey('play-update-actions'),
                      tween: Tween(begin: 0, end: 1),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) => IgnorePointer(
                        ignoring: value < 1,
                        child: Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 8 * (1 - value)),
                            child: child,
                          ),
                        ),
                      ),
                      child: _actions(context, tr),
                    ),
                  ],
                ],
              ),
            );
            // Bypass AnimatedSize: zero-duration layout changes can re-dirty it.
            return MediaQuery.disableAnimationsOf(context)
                ? content
                : AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.bottomCenter,
                    child: content,
                  );
          },
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, String Function(String) tr) {
    Widget label(String key) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(tr(key)));
    final later = TextButton(
      onPressed: () => setState(() => _hidden = true),
      style: TextButton.styleFrom(
        foregroundColor: sheetInk,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: sheetText(19),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: label('update_later'),
    );
    final go = ElevatedButton(
      onPressed: () => unawaited(
        _stage == _Stage.downloadFailed
            ? _check(userInitiated: true)
            : _install(),
      ),
      style: sheetButton(background: sheetRed, height: 52, fontSize: 19),
      child: label(
        _stage == _Stage.downloadFailed || _stage == _Stage.saveFailed
            ? 'update_retry'
            : 'update_restart',
      ),
    );
    // Large text needs the whole width for each button.
    return MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [go, const SizedBox(height: 4), later],
          )
        : Row(
            children: [
              later,
              const SizedBox(width: 10),
              Expanded(child: go),
            ],
          );
  }
}
