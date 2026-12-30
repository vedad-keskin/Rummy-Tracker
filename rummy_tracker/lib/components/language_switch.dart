import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// One tap anywhere on the switch changes to the other language.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    final isEn = language.currentLanguage == 'en';

    return Semantics(
      container: true,
      button: true,
      label: language.translate('menu_language'),
      child: Material(
        color: sheetInk,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => language.setLanguage(isEn ? 'bs' : 'en'),
          child: Container(
            width: 104,
            height: 50,
            padding: const EdgeInsets.all(3),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  alignment: isEn
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Container(
                    width: 48,
                    decoration: BoxDecoration(
                      color: sheetPaper,
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final flag in ['uk', 'bih'])
                      SizedBox(
                        width: 48,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: Image.asset(
                              'assets/images/$flag.png',
                              width: 28,
                              height: 18,
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
