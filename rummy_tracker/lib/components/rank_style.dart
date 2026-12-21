import 'package:flutter/material.dart';

const gold = Color(0xFFFFD700);
const silver = Color(0xFFC0C0C0);
const bronze = Color(0xFFCD7F32);
const teal = Color(0xFF30E8BF);

/// Medal color for a competition rank; plain white past third place.
Color rankColor(int rank) => switch (rank) {
  1 => gold,
  2 => silver,
  3 => bronze,
  _ => Colors.white70,
};

/// Fades and slides [child] up after [delay] milliseconds.
class AnimatedEntry extends StatelessWidget {
  final Widget child;
  final int delay;

  const AnimatedEntry({super.key, required this.child, this.delay = 0});

  @override
  Widget build(BuildContext context) {
    final total = 800 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
