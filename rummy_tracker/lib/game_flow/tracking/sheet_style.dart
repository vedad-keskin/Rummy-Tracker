import 'package:flutter/material.dart';

/// Colors of the score sheet: cream card stock, navy ink and red wins, taken
/// from the cards in the app's artwork.
const sheetPaper = Color(0xFFF8EDD3);
const sheetInk = Color(0xFF14233F);
const sheetMuted = Color(0xFF4D5873);
const sheetRed = Color(0xFFB3261E);
const sheetRedInk = Color(0xFFA11D16);
const sheetLeader = Color(0xFFFBDD7E);
const sheetYellow = Color(0xFFFBD35E);

TextStyle sheetText(
  double size, {
  FontWeight weight = FontWeight.w700,
  Color color = sheetInk,
  double? height,
}) => TextStyle(
  fontFamily: 'ZillaSlab',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: 0,
);

/// Solid button used across the sheet, the pad and the dialogs.
ButtonStyle sheetButton({
  required Color background,
  Color foreground = Colors.white,
  double height = 54,
  double fontSize = 20,
  EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 16),
}) => ElevatedButton.styleFrom(
  backgroundColor: background,
  foregroundColor: foreground,
  disabledBackgroundColor: background.withValues(alpha: 0.4),
  minimumSize: Size(0, height),
  padding: padding,
  elevation: 0,
  // A red button can lie on a red table.
  side: const BorderSide(color: Color(0x40FFFFFF)),
  textStyle: sheetText(fontSize),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
);
