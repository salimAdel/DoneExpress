import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/storage/local_storage.dart';
import '../../../../core/network/api_client.dart';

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
    emit(state.copyWith(locale: newLocale));
  }

  Future<void> setLanguage(String lang) async {
    // lang: 'ar' or 'en'
    await LocalStorage.saveLang(lang);
    final newLocale = lang == 'en' ? const Locale('en') : const Locale('ar');
    emit(state.copyWith(locale: newLocale));
    // Notify server
    try {
      await _apiClient.put('/api/v1/auth/language', {'lang': lang});
    } catch (_) {
      // non-fatal: ignore if request fails (e.g. not logged in)
    }
  }
}

typedef SettingsViewModel = SettingsCubit;
