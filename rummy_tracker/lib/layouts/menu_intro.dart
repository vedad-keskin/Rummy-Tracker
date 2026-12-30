import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rummy_tracker/components/player_cards.dart';

/// How the menu arrives when the app starts: the logo appears in the middle and
/// rises, three cards are dealt face down and turn over, then the controls
/// appear. Every widget here is still once the intro is over.
const menuIntroDuration = Duration(milliseconds: 2000);

/// Same as `ic_launcher_background`, which Android shows before the first frame.
const launchColor = Color(0xFF101B2D);

const menuLogo = 'assets/images/logo_transparent.png';

const _ease = Cubic(0.2, 0.8, 0.2, 1);

/// Progress of the part between two moments, in milliseconds.
double _part(Animation<double> intro, int from, int to, [Curve curve = _ease]) {
  final total = menuIntroDuration.inMilliseconds;
  return Interval(
    from / total,
    to / total,
    curve: curve,
  ).transform(intro.value);
}

/// Where the widget of [context] lies without its own movement, or null before
/// its first layout.
Rect? _restingPlace(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.attached && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

/// Fades in between two moments of the intro.
class IntroFade extends StatelessWidget {
  const IntroFade.table({super.key, required this.intro, required this.child})
    : from = 0,
      to = 250;
  const IntroFade.controls({
    super.key,
    required this.intro,
    required this.child,
  }) : from = 1600,
       to = 2000;

  final Animation<double> intro;
  final int from;
  final int to;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: intro,
    child: child,
    builder: (context, child) =>
        Opacity(opacity: _part(intro, from, to), child: child),
  );
}

/// The logo grows in the middle of the screen, then rises to its place.
class IntroLogo extends StatelessWidget {
  const IntroLogo({super.key, required this.intro, required this.child});

  final Animation<double> intro;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: intro,
    child: child,
    builder: (context, child) {
      final away = 1 - _part(intro, 550, 1100);
      final place = away == 0 ? null : _restingPlace(context);
      final path = place == null
          ? Offset.zero
          : MediaQuery.sizeOf(context).center(Offset.zero) - place.center;
      return Transform.translate(
        offset: path * away,
        child: Opacity(
          // Its place is only known after the first layout.
          opacity: away > 0 && place == null ? 0 : _part(intro, 0, 250),
          child: Transform.scale(
            scale: 0.8 + 0.2 * _part(intro, 0, 385),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Slides a card from below the screen to its place, as number [turn].
class IntroDeal extends StatelessWidget {
  const IntroDeal({
    super.key,
    required this.intro,
    required this.turn,
    required this.side,
    required this.child,
  });

  final Animation<double> intro;
  final int turn;

  /// -1 for the left card, 1 for the right, 0 for the middle.
  final int side;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: intro,
    child: child,
    builder: (context, child) {
      final start = 500 + 120 * turn;
      final away = 1 - _part(intro, start, start + 550);
      final place = away == 0 ? null : _restingPlace(context);
      final height = MediaQuery.sizeOf(context).height;
      final width = place?.width ?? 0;
      return Transform.translate(
        offset:
            Offset(
              -side * width * 0.7,
              // A tilted card needs a little more room to be out of sight.
              height - (place?.top ?? 0) + width * 0.3,
            ) *
            away,
        child: Transform.rotate(
          angle: (side == 0 ? 12 : -side * 37) * math.pi / 180 * away,
          child: child,
        ),
      );
    },
  );
}

/// Turns a dealt card over, in the order of [turn].
class IntroTurn extends StatelessWidget {
  const IntroTurn({
    super.key,
    required this.intro,
    required this.turn,
    required this.front,
    required this.back,
  });

  final Animation<double> intro;
  final int turn;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: intro,
    builder: (context, _) {
      final start = 1100 + 120 * turn;
      return CardTurn(
        turn: _part(intro, start, start + 500, Curves.easeInOut),
        front: front,
        back: back,
      );
    },
  );
}
