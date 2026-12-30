import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/layouts/main_layout.dart';
import 'package:rummy_tracker/layouts/menu_intro.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// Continues Android's plain launch screen until the chosen table, the language
/// and the logo are there. The menu then opens and plays its own intro.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// Opens the menu anyway when something takes too long to load.
  late final AnimationController _patience;
  bool _started = false;
  bool _ready = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _patience =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 800),
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) _openMenu();
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Android can lay out the first frame before the window has a size.
    final sized = !MediaQuery.sizeOf(context).isEmpty;
    if (_ready && sized) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openMenu());
    }
    if (_started) return;
    _started = true;
    _patience.forward();
    _prepare();
  }

  Future<void> _prepare() async {
    final backgrounds = context.read<BackgroundService>();
    final language = context.read<LanguageService>();
    try {
      await Future.wait([backgrounds.loaded, language.loaded]);
      if (!mounted) return;
      await precacheImage(const AssetImage(menuLogo), context);
    } catch (error) {
      debugPrint('Could not prepare the menu: $error');
    }
    _openMenu();
  }

  void _openMenu() {
    _ready = true;
    if (!mounted || _leaving || MediaQuery.sizeOf(context).isEmpty) return;
    _leaving = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: '/menu'),
        // The intro is this route's transition, so whatever waits for the menu
        // to finish opening, like the update check, waits for the intro too.
        transitionDuration: reduceMotion
            ? const Duration(milliseconds: 180)
            : menuIntroDuration,
        pageBuilder: (context, animation, secondaryAnimation) => reduceMotion
            ? const MainMenuScreen()
            : MainMenuScreen(intro: animation),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            reduceMotion
            ? FadeTransition(opacity: animation, child: child)
            : child,
      ),
    );
  }

  @override
  void dispose() {
    _patience.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: launchColor);
}
