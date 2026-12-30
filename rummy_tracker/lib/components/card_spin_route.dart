import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';

/// Opens [page] from a playing card: the card leaves its place, spins once
/// around while it grows, and the side that comes round last is the page.
/// Going back plays it in reverse. With reduced motion the page only fades.
class CardSpinRoute<T> extends PageRouteBuilder<T> {
  CardSpinRoute({
    required Widget page,
    required this.origin,
    required this.tilt,
    required this.card,
    required this.reduceMotion,
    this.cover,
  }) : super(
         pageBuilder: (context, animation, secondaryAnimation) => page,
         transitionDuration: Duration(milliseconds: reduceMotion ? 150 : 750),
         reverseTransitionDuration: Duration(
           milliseconds: reduceMotion ? 150 : 500,
         ),
       );

  /// On the card's untilted box, so the screen may turn while the page is open.
  final GlobalKey origin;
  final double tilt;

  /// The card's front at the given width.
  final Widget Function(BuildContext context, double width) card;
  final bool reduceMotion;

  /// A card that lies on top of this one. It fades away as this card leaves,
  /// so the card does not jump in front of it.
  final ({GlobalKey origin, Widget Function(BuildContext, double) card})? cover;

  // Reacts at once to the tap, but leaves time to see the card's back.
  static const _ease = Cubic(0.42, 0, 0.38, 1);

  Rect? _start;
  late final CurvedAnimation _turn = CurvedAnimation(
    parent: animation!,
    curve: _ease,
    reverseCurve: _ease.flipped,
  );

  @override
  void dispose() {
    if (!reduceMotion) _turn.dispose();
    super.dispose();
  }

  static Rect? _place(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  Rect _startRect(Size screen) {
    _start = _place(origin) ?? _start;
    return _start ??
        Rect.fromCenter(
          center: screen.center(Offset.zero),
          width: 182,
          height: 264,
        );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion) return FadeTransition(opacity: animation, child: child);
    return AnimatedBuilder(
      animation: _turn,
      child: child,
      builder: (context, page) {
        final t = _turn.value;
        final screen = MediaQuery.sizeOf(context);
        final start = _startRect(screen);
        final rect = Rect.lerp(start, Offset.zero & screen, t)!;
        final depth = 0.7 / math.max(1, screen.longestSide);

        // Front, back and page each face the viewer for part of the turn.
        final showsPage = t >= 0.75;
        final showsBack = !showsPage && t >= 0.25;
        // Seen from behind, the card leans the other way.
        Matrix4 spin(double facing) => Matrix4.identity()
          ..setEntry(3, 2, depth)
          ..rotateY(t * 2 * math.pi - facing)
          ..rotateZ((showsBack ? -tilt : tilt) * (1 - t));

        final covering = t < 0.12 ? cover : null;
        final coverRect = covering == null ? null : _place(covering.origin);

        // The page always keeps this place in the tree, and so its state.
        return Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: ColoredBox(color: Color.fromRGBO(0, 8, 14, 0.45 * t)),
            ),
            Opacity(
              opacity: showsPage ? 1 : 0,
              child: Transform.translate(
                offset: rect.center - screen.center(Offset.zero),
                child: Transform(
                  alignment: Alignment.center,
                  transform: spin(2 * math.pi)
                    ..multiply(
                      Matrix4.diagonal3Values(
                        rect.width / math.max(1, screen.width),
                        rect.height / math.max(1, screen.height),
                        1,
                      ),
                    ),
                  child: ClipRRect(
                    clipBehavior: t < 1 ? Clip.antiAlias : Clip.none,
                    borderRadius: BorderRadius.circular(lerpDouble(40, 0, t)!),
                    child: page,
                  ),
                ),
              ),
            ),
            if (!showsPage)
              Positioned.fromRect(
                rect: rect,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Transform(
                      alignment: Alignment.center,
                      transform: spin(showsBack ? math.pi : 0),
                      child: FittedBox(
                        fit: BoxFit.fill,
                        child: showsBack
                            ? CardBack(size: start.size)
                            : card(context, start.width),
                      ),
                    ),
                  ),
                ),
              ),
            if (coverRect != null)
              Positioned.fromRect(
                rect: coverRect,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: 1 - t / 0.12,
                      child: covering!.card(context, coverRect.width),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Navy with a printed frame, like a player who is not dealt in.
class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    // Fits any shape; a menu card is 182 by 264.
    final unit = math.min(size.width / 182, size.height / 264);
    return Container(
      width: size.width,
      height: size.height,
      padding: EdgeInsets.all(7 * unit),
      decoration: BoxDecoration(
        color: sheetInk,
        borderRadius: BorderRadius.circular(12 * unit),
        boxShadow: [
          BoxShadow(
            color: const Color(0x80000F19),
            offset: Offset(0, 8 * unit),
            blurRadius: 18 * unit,
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7 * unit),
          border: Border.all(color: const Color(0xFF7F8AA3), width: 1.5 * unit),
        ),
        child: Center(
          child: Image.asset(
            'assets/images/logo_transparent.png',
            width: 120 * unit,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}
