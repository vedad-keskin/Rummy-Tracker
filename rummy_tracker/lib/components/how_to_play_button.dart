import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

class HowToPlayButton extends StatelessWidget {
  final VoidCallback onPressed;

  const HowToPlayButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: sheetInk,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.fromLTRB(13, 4, 16, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.help_outline_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        context.watch<LanguageService>().translate(
                          'menu_how_to_play',
                        ),
                        style: sheetText(
                          17,
                          weight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
