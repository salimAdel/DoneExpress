import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_cache_service.dart';

class LocalStorage {
  static const String _keyToken = 'done_token';
  static const String _keyUser = 'done_user';
  static const String _keyPartner = 'done_partner';
  static const String _keyThemeMode = 'done_theme_mode';
  static const String _keyBaseUrl = 'done_base_url';
  static const String _keyLang = 'done_lang';
  static const String _keyActiveBranchId = 'done_active_branch_id';

  static const String defaultBaseUrl = 'https://ship.doneexpress.com';
  static const String? defaultDb = null;

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken);
  }

  static Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUser);
    await prefs.remove(_keyPartner);
    await prefs.remove(_keyActiveBranchId);
    await LocalCacheService.clearAll();
  }

  static Future<void> saveBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    var cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!kDebugMode) {
      if (cleanUrl.startsWith('http://')) {
        cleanUrl = 'https://${cleanUrl.substring(7)}';
      } else if (!cleanUrl.startsWith('https://')) {
        cleanUrl = 'https://$cleanUrl';
      }
    }
    await prefs.setString(_keyBaseUrl, cleanUrl);
  }

  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyBaseUrl);
    if (saved != null && saved.trim().isNotEmpty && !saved.contains('trycloudflare.com')) {
      return saved.trim().replaceAll(RegExp(r'/+$'), '');
    }
    return defaultBaseUrl;
  }

  static Future<void> saveThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, mode);
  }

  static Future<String?> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyThemeMode);
  }

  static Future<void> saveLang(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLang, lang);
  }

  static Future<String> getLang() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLang) ?? 'ar';
  }

  static Future<void> saveActiveBranchId(int? branchId) async {
    final prefs = await SharedPreferences.getInstance();
    if (branchId == null || branchId <= 0) {
      await prefs.remove(_keyActiveBranchId);
    } else {
      await prefs.setInt(_keyActiveBranchId, branchId);
    }
  }

  static Future<int?> getActiveBranchId() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getInt(_keyActiveBranchId);
    return (val != null && val > 0) ? val : null;
  }
}
