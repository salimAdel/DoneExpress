import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/storage/local_storage.dart';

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
  SettingsCubit() : super(const SettingsState());

  ThemeMode get themeMode => state.themeMode;
  bool get isDarkMode => state.isDarkMode;
  String get baseUrl => state.baseUrl;
  Locale get locale => state.locale;

  Future<void> initialize() async {
    final savedMode = await LocalStorage.getThemeMode();
    final mode = (savedMode == 'light') ? ThemeMode.light : ThemeMode.dark;
    final url = await LocalStorage.getBaseUrl();
    emit(state.copyWith(themeMode: mode, baseUrl: url));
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
}

typedef SettingsViewModel = SettingsCubit;
