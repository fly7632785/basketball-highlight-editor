import 'dart:ui';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_log.dart';

const String bheLocalePrefsKey = 'bhe.locale';

/// Persisted locale preference: `'system'` (or `null`) follows OS locale;
/// explicit tags (`'zh'`, `'zh-Hant'`, `'en'`, `'ja'`) override it.
class LocalePreferenceNotifier extends Notifier<String> {
  @override
  String build() {
    _load();
    return BheLocale.systemPreference;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(bheLocalePrefsKey);
      if (saved == null || BheLocale.isSystemPreference(saved)) {
        state = BheLocale.systemPreference;
      } else {
        state = BheLocale.storageTag(BheLocale.fromName(saved));
      }
    } catch (error) {
      appLog('warn', 'locale_provider', '_load 忽略了错误: $error');
    }
  }

  Future<void> setPreference(String preference) async {
    final normalized = BheLocale.isSystemPreference(preference)
        ? BheLocale.systemPreference
        : BheLocale.storageTag(BheLocale.fromName(preference));
    if (normalized != state) {
      appLog('info', 'settings', '切换语言偏好 $normalized');
    }
    state = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(bheLocalePrefsKey, normalized);
    } catch (error) {
      appLog('warn', 'locale_provider', 'set 忽略了错误: $error');
    }
  }
}

final NotifierProvider<LocalePreferenceNotifier, String>
appLocalePreferenceProvider =
    NotifierProvider<LocalePreferenceNotifier, String>(
      LocalePreferenceNotifier.new,
    );

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    final pref = ref.watch(appLocalePreferenceProvider);
    final systemLocale = PlatformDispatcher.instance.locale;
    return BheLocale.resolvePreference(pref, systemLocale);
  }

  Future<void> set(Locale locale) async {
    await ref
        .read(appLocalePreferenceProvider.notifier)
        .setPreference(BheLocale.storageTag(locale));
  }

  Future<void> setSystem() async {
    await ref
        .read(appLocalePreferenceProvider.notifier)
        .setPreference(BheLocale.systemPreference);
  }
}

final NotifierProvider<LocaleNotifier, Locale> appLocaleProvider =
    NotifierProvider<LocaleNotifier, Locale>(LocaleNotifier.new);
