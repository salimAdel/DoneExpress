import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

enum UpdateStatus {
  upToDate,
  optionalUpdate,
  forceUpdate,
}

class UpdateConfig {
  final String minRequiredVersion;
  final String latestVersion;
  final String storeUrlAndroid;
  final String storeUrlIos;
  final String releaseNotes;

  const UpdateConfig({
    required this.minRequiredVersion,
    required this.latestVersion,
    required this.storeUrlAndroid,
    required this.storeUrlIos,
    required this.releaseNotes,
  });

  factory UpdateConfig.fromMap(Map<String, dynamic> data) {
    return UpdateConfig(
      minRequiredVersion: data['min_required_version']?.toString() ?? '1.0.0',
      latestVersion: data['latest_version']?.toString() ?? '1.0.0',
      storeUrlAndroid: data['store_url_android']?.toString() ??
          'https://play.google.com/store/apps/details?id=com.doneexpress.app',
      storeUrlIos: data['store_url_ios']?.toString() ??
          'https://apps.apple.com/app/id0000000000',
      releaseNotes: data['release_notes']?.toString() ??
          'تحسينات عامة في الأداء وتجربة المستخدم.',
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

  /// Checks whether an update is available or required.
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

    UpdateConfig config = overrideConfig ?? await _fetchRemoteConfig();

    UpdateStatus status;
    if (isVersionOlder(currentVersion, config.minRequiredVersion)) {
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

  Future<UpdateConfig> _fetchRemoteConfig() async {
    const defaultConfig = UpdateConfig(
      minRequiredVersion: '1.0.0',
      latestVersion: '1.0.0',
      storeUrlAndroid:
          'https://play.google.com/store/apps/details?id=com.doneexpress.app',
      storeUrlIos: 'https://apps.apple.com/app/id0000000000',
      releaseNotes: 'تحسينات عامة في الأداء وتجربة المستخدم.',
    );

    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(hours: 1),
        ),
      );

      await remoteConfig.setDefaults({
        'min_required_version': defaultConfig.minRequiredVersion,
        'latest_version': defaultConfig.latestVersion,
        'store_url_android': defaultConfig.storeUrlAndroid,
        'store_url_ios': defaultConfig.storeUrlIos,
        'release_notes': defaultConfig.releaseNotes,
      });

      await remoteConfig.fetchAndActivate();

      final minVer = remoteConfig.getString('min_required_version');
      final latestVer = remoteConfig.getString('latest_version');
      final storeAndroid = remoteConfig.getString('store_url_android');
      final storeIos = remoteConfig.getString('store_url_ios');
      final notes = remoteConfig.getString('release_notes');

      return UpdateConfig(
        minRequiredVersion:
            minVer.isNotEmpty ? minVer : defaultConfig.minRequiredVersion,
        latestVersion:
            latestVer.isNotEmpty ? latestVer : defaultConfig.latestVersion,
        storeUrlAndroid: storeAndroid.isNotEmpty
            ? storeAndroid
            : defaultConfig.storeUrlAndroid,
        storeUrlIos:
            storeIos.isNotEmpty ? storeIos : defaultConfig.storeUrlIos,
        releaseNotes:
            notes.isNotEmpty ? notes : defaultConfig.releaseNotes,
      );
    } catch (e) {
      debugPrint('RemoteConfig fetch error: $e');
      return defaultConfig;
    }
  }

  /// Opens the store URL using [LaunchMode.externalApplication].
  static Future<bool> openStore(String url) async {
    try {
      final uri = Uri.parse(url);
      if (uri.scheme != 'https') {
        debugPrint('Blocked non-HTTPS store URL: $url');
        return false;
      }
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Error launching store URL ($url): $e');
    }
    return false;
  }

  /// Convenience method to get appropriate store URL for current platform.
  static String getStoreUrl(UpdateConfig config) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return config.storeUrlIos;
    }
    return config.storeUrlAndroid;
  }
}
