import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/storage/local_storage.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/localization/app_strings.dart';

class SettingsState {
  final ThemeMode themeMode;
  final String baseUrl;
  final Locale locale;

  const SettingsState({
    this.themeMode = ThemeMode.dark,
    this.baseUrl = LocalStorage.defaultBaseUrl,
    this.locale = const Locale('ar'),
  });

  bool get isDarkMode => themeMode == ThemeMode.dark;

  SettingsState copyWith({
    ThemeMode? themeMode,
    String? baseUrl,
    Locale? locale,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      baseUrl: baseUrl ?? this.baseUrl,
      locale: locale ?? this.locale,
    );
  }
}

class SettingsCubit extends Cubit<SettingsState> {
  final ApiClient _apiClient = ApiClient();

  SettingsCubit() : super(const SettingsState());

  ThemeMode get themeMode => state.themeMode;
  bool get isDarkMode => state.isDarkMode;
  String get baseUrl => state.baseUrl;
  Locale get locale => state.locale;

  Future<void> initialize() async {
    final savedMode = await LocalStorage.getThemeMode();
    final mode = (savedMode == 'light') ? ThemeMode.light : ThemeMode.dark;
    final url = await LocalStorage.getBaseUrl();
    final lang = await LocalStorage.getLang();
    final locale = lang == 'en' ? const Locale('en') : const Locale('ar');
    AppStrings.setLocale(locale.languageCode);
    emit(state.copyWith(themeMode: mode, baseUrl: url, locale: locale));
  }

  void toggleTheme() {
    final newMode = state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    LocalStorage.saveThemeMode(newMode == ThemeMode.dark ? 'dark' : 'light');
    emit(state.copyWith(themeMode: newMode));
  }

  Future<void> updateBaseUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    await LocalStorage.saveBaseUrl(clean);
    emit(state.copyWith(baseUrl: clean));
  }

  void setLocale(Locale newLocale) {
    final code = newLocale.languageCode == 'en' ? 'en' : 'ar';
    AppStrings.setLocale(code);
    LocalStorage.saveLang(code);
    emit(state.copyWith(locale: Locale(code)));
  }

  Future<void> syncFromUserLang(String? lang) async {
    if (lang == null || lang.isEmpty) return;
    final code = lang.toLowerCase().startsWith('en') ? 'en' : 'ar';
    if (state.locale.languageCode == code) return;
    await LocalStorage.saveLang(code);
    AppStrings.setLocale(code);
    emit(state.copyWith(locale: Locale(code)));
  }

  Future<void> setLanguage(String lang) async {
    // lang: 'ar' or 'en'
    final code = lang == 'en' ? 'en' : 'ar';
    await LocalStorage.saveLang(code);
    AppStrings.setLocale(code);
    final newLocale = Locale(code);
    emit(state.copyWith(locale: newLocale));
    // Notify server
    try {
      await _apiClient.put('/api/v1/auth/language', {'lang': code});
    } catch (_) {
      // non-fatal: ignore if request fails (e.g. not logged in)
    }
  }
}

typedef SettingsViewModel = SettingsCubit;
