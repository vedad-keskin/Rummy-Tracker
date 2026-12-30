import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'translations_en.dart';
import 'translations_bs.dart';

class LanguageService extends ChangeNotifier {
  static const String _languageKey = 'app_language';
  String _currentLanguage = 'en';

  /// Done once the saved language is known.
  late final Future<void> loaded;

  LanguageService() {
    loaded = _loadLanguage();
  }

  String get currentLanguage => _currentLanguage;

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    _currentLanguage = prefs.getString(_languageKey) ?? 'en';
    notifyListeners();
  }

  Future<void> setLanguage(String langCode) async {
    if (_currentLanguage == langCode) return;
    _currentLanguage = langCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, langCode);
    notifyListeners();
  }

  String translate(String key) {
    if (_currentLanguage == 'bs') {
      return bsTranslations[key] ?? enTranslations[key] ?? key;
    }
    return enTranslations[key] ?? key;
  }

  /// "1 win", "3 wins"; Bosnian has its own form for 2 to 4.
  String winCount(int wins) {
    final few =
        wins % 10 >= 2 &&
        wins % 10 <= 4 &&
        (wins % 100 < 12 || wins % 100 > 14);
    final key = wins == 1
        ? 'win_count_one'
        : few
        ? 'win_count_few'
        : 'win_count_many';
    return translate(key).replaceAll('{n}', '$wins');
  }

  /// [winCount] without the number.
  String winWord(int wins) => winCount(wins).substring('$wins '.length);

  /// "1st" in English, "1." in Bosnian.
  String place(int rank) {
    if (_currentLanguage != 'en') return '$rank.';
    final teen = rank % 100 >= 11 && rank % 100 <= 13;
    return '$rank${switch (rank % 10) {
      1 when !teen => 'st',
      2 when !teen => 'nd',
      3 when !teen => 'rd',
      _ => 'th',
    }}';
  }

  /// "Ana, Ben and Mia".
  String joinNames(List<String> names) => names.length < 2
      ? names.join()
      : '${names.take(names.length - 1).join(', ')} '
            '${translate('sheet_and')} ${names.last}';

  /// "28 Dec", with the year once it is not this one.
  String shortDate(DateTime date) {
    final day = translate('date_short')
        .replaceAll('{day}', '${date.day}')
        .replaceAll('{month}', translate('months').split(' ')[date.month - 1]);
    return date.year == DateTime.now().year ? day : '$day ${date.year}';
  }
}
