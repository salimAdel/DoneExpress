import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../storage/local_storage.dart';

enum UpdateStatus {
  upToDate,
  optionalUpdate,
  forceUpdate,
}

class UpdateConfig {
  final bool enabled;
  final String minRequiredVersion;
  final String latestVersion;
  final String storeUrlAndroid;
  final String storeUrlIos;
  final String releaseNotes;

  const UpdateConfig({
    this.enabled = true,
    required this.minRequiredVersion,
    required this.latestVersion,
    required this.storeUrlAndroid,
    required this.storeUrlIos,
    required this.releaseNotes,
  });

  factory UpdateConfig.fromMap(Map<String, dynamic> data) {
    final rawEnabled = data['enabled'];
    final enabled = rawEnabled == null ? true : (rawEnabled == true || rawEnabled.toString().toLowerCase() == 'true');
    return UpdateConfig(
      enabled: enabled,
      minRequiredVersion: data['min_required_version']?.toString().trim().isNotEmpty == true
          ? data['min_required_version'].toString().trim()
          : '1.0.0',
      latestVersion: data['latest_version']?.toString().trim().isNotEmpty == true
          ? data['latest_version'].toString().trim()
          : '1.0.0',
      storeUrlAndroid: data['store_url_android']?.toString().trim().isNotEmpty == true
          ? data['store_url_android'].toString().trim()
          : 'https://play.google.com/store/apps/details?id=com.doneexpress.app',
      storeUrlIos: data['store_url_ios']?.toString().trim() ?? '',
      releaseNotes: data['release_notes']?.toString().trim().isNotEmpty == true
          ? data['release_notes'].toString().trim()
          : 'تحسينات عامة في الأداء وتجربة المستخدم.',
    );
  }
}

class AppUpdateResult {
  final UpdateStatus status;
  final UpdateConfig config;
  final String currentVersion;

  const AppUpdateResult({
    required this.status,
    required this.config,
    required this.currentVersion,
  });

  bool get isForceUpdate => status == UpdateStatus.forceUpdate;
  bool get isOptionalUpdate => status == UpdateStatus.optionalUpdate;
  bool get isUpToDate => status == UpdateStatus.upToDate;
}

class AppUpdateService {
  static final AppUpdateService _instance = AppUpdateService._internal();
  factory AppUpdateService() => _instance;
  AppUpdateService._internal();

  /// Compares semantic versions `X.Y.Z` numerically by parts.
  /// Returns `true` if [current] is strictly older than [target].
  static bool isVersionOlder(String current, String target) {
    final cleanCurrent = _cleanVersion(current);
    final cleanTarget = _cleanVersion(target);

    final currentParts =
        cleanCurrent.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final targetParts =
        cleanTarget.split('.').map((p) => int.tryParse(p) ?? 0).toList();

    final maxLen = currentParts.length > targetParts.length
        ? currentParts.length
        : targetParts.length;

    for (var i = 0; i < maxLen; i++) {
      final curr = i < currentParts.length ? currentParts[i] : 0;
      final targ = i < targetParts.length ? targetParts[i] : 0;

      if (curr < targ) return true;
      if (curr > targ) return false;
    }

    return false;
  }

  static String _cleanVersion(String v) {
    var s = v.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1).trim();
    }
    if (s.contains('+')) {
      s = s.split('+').first.trim();
    }
    if (s.contains('-')) {
      s = s.split('-').first.trim();
    }
    return s;
  }

  /// Checks whether an update is available or required using Odoo's version config.
  Future<AppUpdateResult> checkUpdate({
    String? overrideCurrentVersion,
    UpdateConfig? overrideConfig,
  }) async {
    String currentVersion = overrideCurrentVersion ?? '1.0.0';
    if (overrideCurrentVersion == null) {
      try {
        final info = await PackageInfo.fromPlatform();
        currentVersion = info.version;
      } catch (e) {
        debugPrint('PackageInfo error: $e');
      }
    }

    final UpdateConfig config = overrideConfig ?? await _fetchOdooConfig();

    UpdateStatus status;
    if (!config.enabled) {
      status = UpdateStatus.upToDate;
    } else if (isVersionOlder(currentVersion, config.minRequiredVersion)) {
      status = UpdateStatus.forceUpdate;
    } else if (isVersionOlder(currentVersion, config.latestVersion)) {
      status = UpdateStatus.optionalUpdate;
    } else {
      status = UpdateStatus.upToDate;
    }

    return AppUpdateResult(
      status: status,
      config: config,
      currentVersion: currentVersion,
    );
  }

  Future<UpdateConfig> _fetchOdooConfig() async {
    const defaultConfig = UpdateConfig(
      enabled: true,
      minRequiredVersion: '1.0.0',
      latestVersion: '1.0.0',
      storeUrlAndroid:
          'https://play.google.com/store/apps/details?id=com.doneexpress.app',
      storeUrlIos: '',
      releaseNotes: 'تحسينات عامة في الأداء وتجربة المستخدم.',
    );

    try {
      final baseUrl = await LocalStorage.getBaseUrl();
      final uri = Uri.parse('$baseUrl/api/v1/app/version-config');
      final response = await http
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final data = decoded['data'] is Map
              ? Map<String, dynamic>.from(decoded['data'] as Map)
              : decoded;
          return UpdateConfig.fromMap(data);
        }
      }
    } catch (e) {
      debugPrint('Odoo app version config fetch error: $e');
    }
    return defaultConfig;
  }

  /// Opens the store URL directly (Google Play / App Store) with browser fallback.
  static Future<bool> openStore(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    try {
      final uri = Uri.parse(trimmed);
      if (uri.scheme != 'https' && uri.scheme != 'market') {
        debugPrint('Blocked unsupported store URL scheme: $trimmed');
        return false;
      }
      final launchedExternal = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launchedExternal) return true;
      return await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (e) {
      debugPrint('Error launching store URL ($trimmed): $e');
    }
    return false;
  }

  /// Convenience method to get appropriate store URL for current platform.
  static String getStoreUrl(UpdateConfig config) {
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        config.storeUrlIos.isNotEmpty) {
      return config.storeUrlIos;
    }
    return config.storeUrlAndroid;
  }
}
