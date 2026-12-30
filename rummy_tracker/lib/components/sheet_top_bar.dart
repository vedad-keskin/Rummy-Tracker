import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// Round navy buttons on the table. The thin edge keeps them visible on the
/// darkest cloths.
ButtonStyle sheetRoundButton() => IconButton.styleFrom(
  backgroundColor: sheetInk,
  foregroundColor: Colors.white,
  minimumSize: const Size.square(48),
  side: const BorderSide(color: Color(0x40FFFFFF)),
);

class SheetBackButton extends StatelessWidget {
  const SheetBackButton({super.key, this.closes = false});

  /// Shows a cross, on a page with arrows of its own.
  final bool closes;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => Navigator.pop(context),
    tooltip: context.watch<LanguageService>().translate('sheet_back'),
    icon: closes
        ? const Icon(Icons.close_rounded, size: 26)
        : const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
    style: sheetRoundButton(),
  );
}

/// Back button, centered title and an optional [action].
class SheetTopBar extends StatelessWidget {
  const SheetTopBar({
    super.key,
    required this.title,
    this.action,
    this.closes = false,
  });

  final String title;
  final Widget? action;
  final bool closes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: Row(
      children: [
        SheetBackButton(closes: closes),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                style: sheetText(28, color: Colors.white, height: 1.1),
              ),
            ),
          ),
        ),
        action ?? const SizedBox(width: 48),
      ],
    ),
  );
}
