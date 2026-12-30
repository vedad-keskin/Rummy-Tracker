import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';

/// Nightfall Studio wordmark in card cream. A soft shadow follows the letters
/// so they stay readable on any background artwork.
class StudioMark extends StatelessWidget {
  const StudioMark({super.key, this.height = 30});

  final double height;

  static const asset = 'assets/branding/nightfall-wordmark.png';

  @override
  Widget build(BuildContext context) {
    Widget mark(Color color) =>
        Image.asset(asset, height: height, color: color);
    Widget shadow(double blur) => ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      child: mark(const Color(0xFF000F19)),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [shadow(6), shadow(2.5), shadow(1.2), mark(sheetPaper)],
    );
  }
}
