import 'package:flutter/material.dart';

/// A joker's hat with three bells, in the colors of its points.
class JokerHatPainter extends CustomPainter {
  const JokerHatPainter({
    required this.left,
    required this.middle,
    required this.right,
  });

  final Color left;
  final Color middle;
  final Color right;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 206 by 150 grid.
    canvas.save();
    canvas.scale(size.width / 206, size.height / 150);
    void fill(Path path, Color color) =>
        canvas.drawPath(path, Paint()..color = color);
    fill(
      Path()
        ..moveTo(52, 112)
        ..cubicTo(48, 78, 38, 58, 14, 60)
        ..cubicTo(22, 30, 62, 22, 84, 62)
        ..lineTo(88, 112)
        ..close(),
      left,
    );
    fill(
      Path()
        ..moveTo(154, 112)
        ..cubicTo(158, 78, 168, 58, 192, 60)
        ..cubicTo(184, 30, 144, 22, 122, 62)
        ..lineTo(118, 112)
        ..close(),
      right,
    );
    fill(
      Path()
        ..moveTo(70, 112)
        ..cubicTo(66, 70, 78, 34, 103, 14)
        ..cubicTo(128, 34, 140, 70, 136, 112)
        ..close(),
      middle,
    );
    paintSuit(canvas, 3, const Offset(103, 63), 40, left);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 108, 118, 22),
        const Radius.circular(8),
      ),
      Paint()..color = right,
    );
    for (final (center, color) in [
      (const Offset(14, 66), middle),
      (const Offset(192, 66), middle),
      (const Offset(103, 14), left),
    ]) {
      canvas.drawCircle(center, 11.5, Paint()..color = right);
      canvas.drawCircle(center, 8.5, Paint()..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(JokerHatPainter oldDelegate) =>
      left != oldDelegate.left ||
      middle != oldDelegate.middle ||
      right != oldDelegate.right;
}

/// A single suit symbol that fills its box.
class SuitPainter extends CustomPainter {
  const SuitPainter(this.suit, this.color);
  final int suit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    paintSuit(canvas, suit, size.center(Offset.zero), size.width, color);
    if (suit == 2) {
      // The club's three circles leave a small hole where they meet.
      canvas.drawCircle(
        Offset(size.width * 0.5, size.height * 0.53),
        size.width * 0.08,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(SuitPainter oldDelegate) =>
      suit != oldDelegate.suit || color != oldDelegate.color;
}

/// Suits: 0 heart, 1 spade, 2 club, 3 diamond.
void paintSuit(
  Canvas canvas,
  int suit,
  Offset center,
  double size,
  Color color,
) {
  canvas.save();
  canvas.translate(center.dx - size / 2, center.dy - size / 2);
  canvas.scale(size);
  final paint = Paint()..color = color;
  final path = Path();
  if (suit == 0) {
    path.moveTo(0.5, 0.95);
    path.cubicTo(0.42, 0.82, 0.05, 0.60, 0.05, 0.33);
    path.cubicTo(0.05, 0.05, 0.38, 0, 0.5, 0.25);
    path.cubicTo(0.62, 0, 0.95, 0.05, 0.95, 0.33);
    path.cubicTo(0.95, 0.60, 0.58, 0.82, 0.5, 0.95);
    path.close();
  } else if (suit == 3) {
    path.moveTo(0.5, 0.02);
    path.lineTo(0.95, 0.5);
    path.lineTo(0.5, 0.98);
    path.lineTo(0.05, 0.5);
    path.close();
  } else {
    if (suit == 1) {
      path.moveTo(0.5, 0.02);
      path.cubicTo(0.4, 0.2, 0.05, 0.43, 0.05, 0.65);
      path.cubicTo(0.05, 0.91, 0.38, 0.97, 0.5, 0.75);
      path.cubicTo(0.62, 0.97, 0.95, 0.91, 0.95, 0.65);
      path.cubicTo(0.95, 0.43, 0.6, 0.2, 0.5, 0.02);
      path.close();
    } else {
      for (final point in [
        const Offset(0.5, 0.26),
        const Offset(0.26, 0.57),
        const Offset(0.74, 0.57),
      ]) {
        path.addOval(Rect.fromCircle(center: point, radius: 0.24));
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(0.46, 0.6)
        ..quadraticBezierTo(0.45, 0.9, 0.3, 0.98)
        ..lineTo(0.7, 0.98)
        ..quadraticBezierTo(0.55, 0.9, 0.54, 0.6)
        ..close(),
      paint,
    );
  }
  canvas.drawPath(path, paint);
  canvas.restore();
}
