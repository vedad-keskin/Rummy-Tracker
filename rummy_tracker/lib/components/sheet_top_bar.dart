import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// Round navy buttons on the bars around the paper.
ButtonStyle sheetRoundButton() => IconButton.styleFrom(
  backgroundColor: sheetInk,
  foregroundColor: Colors.white,
  minimumSize: const Size.square(48),
);

/// Back button, centered title and an optional [action].
class SheetTopBar extends StatelessWidget {
  const SheetTopBar({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          tooltip: context.watch<LanguageService>().translate('sheet_back'),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          style: sheetRoundButton(),
        ),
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
