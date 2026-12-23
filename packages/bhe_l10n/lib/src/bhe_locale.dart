import 'package:flutter/material.dart';

class BheLocale {
  const BheLocale._();

  static const zh = Locale('zh');
  static const zhHant = Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hant',
  );
  static const en = Locale('en');
  static const ja = Locale('ja');
  static const systemPreference = 'system';

  static const supported = <Locale>[zh, zhHant, en, ja];

  static bool isTraditionalChinese(Locale locale) {
    final lang = locale.languageCode.toLowerCase();
    if (lang != 'zh') return false;
    final script = locale.scriptCode?.toLowerCase();
    final country = locale.countryCode?.toUpperCase();
    return script == 'hant' ||
        country == 'TW' ||
        country == 'HK' ||
        country == 'MO';
  }

  static bool isSimplifiedChinese(Locale locale) {
    return locale.languageCode.toLowerCase() == 'zh' &&
        !isTraditionalChinese(locale);
  }

  static bool isJapanese(Locale locale) {
    return locale.languageCode.toLowerCase() == 'ja';
  }

  static bool isEnglish(Locale locale) {
    return locale.languageCode.toLowerCase() == 'en';
  }

  static bool isSystemPreference(String? name) {
    if (name == null) return true;
    final normalized = name.trim().toLowerCase();
    return normalized.isEmpty || normalized == systemPreference;
  }

  static Locale fromSystem(Locale locale) {
    final lang = locale.languageCode.toLowerCase();
    if (lang == 'ja') return ja;
    if (lang == 'zh') {
      return isTraditionalChinese(locale) ? zhHant : zh;
    }
    return en;
  }

  static Locale fromName(String? name) {
    if (name == null || name.trim().isEmpty) return en;
    final normalized = name.trim().toLowerCase().replaceAll('_', '-');
    if (normalized == systemPreference) return en;
    if (normalized == 'ja' || normalized.startsWith('ja-')) return ja;
    if (normalized == 'zh-hant' ||
        normalized.startsWith('zh-hant-') ||
        normalized == 'zh-tw' ||
        normalized == 'zh-hk' ||
        normalized == 'zh-mo') {
      return zhHant;
    }
    if (normalized == 'zh' ||
        normalized == 'zh-hans' ||
        normalized.startsWith('zh-hans-') ||
        normalized == 'zh-cn' ||
        normalized == 'zh-sg') {
      return zh;
    }
    if (normalized == 'en' || normalized.startsWith('en-')) return en;
    return en;
  }

  /// Resolves a persisted preference (`'system'` / locale tag / null) against
  /// the active OS locale.
  static Locale resolvePreference(String? saved, Locale systemLocale) {
    if (isSystemPreference(saved)) return fromSystem(systemLocale);
    return fromName(saved);
  }

  /// Stable persistence tag that preserves `zh-Hant` `scriptCode`.
  static String storageTag(Locale? locale) {
    if (locale == null) return systemPreference;
    final normalized = fromSystem(locale);
    if (normalized == zhHant) return 'zh-Hant';
    if (normalized == zh) return 'zh';
    if (normalized == ja) return 'ja';
    return 'en';
  }

  /// Matches `BheLocalizations.localeName` (e.g. `'zh'`, `'zh_Hant'`, `'en'`, `'ja'`).
  static String codeForLocaleName(String? localeName) {
    if (localeName == null || localeName.trim().isEmpty) return 'en';
    final normalized = localeName.trim().toLowerCase().replaceAll('-', '_');
    if (normalized == 'ja' || normalized.startsWith('ja_')) return 'ja';
    if (normalized == 'zh_hant' ||
        normalized.startsWith('zh_hant_') ||
        normalized == 'zh_tw' ||
        normalized == 'zh_hk' ||
        normalized == 'zh_mo') {
      return 'zh_Hant';
    }
    if (normalized == 'zh' ||
        normalized == 'zh_hans' ||
        normalized.startsWith('zh_hans_') ||
        normalized == 'zh_cn' ||
        normalized == 'zh_sg') {
      return 'zh';
    }
    return 'en';
  }

  static String nativeLabel(Locale locale) {
    final normalized = fromSystem(locale);
    if (normalized == zhHant) return '繁體中文';
    if (normalized == zh) return '简体中文';
    if (normalized == ja) return '日本語';
    return 'English';
  }
}
