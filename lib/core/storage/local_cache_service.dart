import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../../data/models/shipment_model.dart';
import '../../data/models/dashboard_summary_model.dart';
import '../../data/models/branch_model.dart';
import '../../data/models/package_type_model.dart';

class LocalCacheService {
  static const String shipmentsBoxName = 'shipments_box';
  static const String dashboardBoxName = 'dashboard_box';
  static const String metadataBoxName = 'metadata_box';

  static const String _keyShipments = 'cached_shipments';
  static const String _keyDashboard = 'cached_dashboard_summary';
  static const String _keyBranches = 'cached_branches';
  static const String _keyPackageTypes = 'cached_package_types';

  static Future<void> init([String? subDir]) async {
    try {
      await Hive.initFlutter(subDir);
    } catch (_) {
      // Allows unit test runners without Flutter path provider to proceed
    }

    try {
      if (!Hive.isBoxOpen(shipmentsBoxName)) {
        await Hive.openBox<String>(shipmentsBoxName);
      }
      if (!Hive.isBoxOpen(dashboardBoxName)) {
        await Hive.openBox<String>(dashboardBoxName);
      }
      if (!Hive.isBoxOpen(metadataBoxName)) {
        await Hive.openBox<String>(metadataBoxName);
      }
    } catch (_) {}
  }

  static Box<String>? _box(String name) {
    try {
      if (Hive.isBoxOpen(name)) {
        return Hive.box<String>(name);
      }
    } catch (_) {}
    return null;
  }

  // --- Shipments ---
  static Future<void> cacheShipments(List<ShipmentModel> shipments) async {
    try {
      final box = _box(shipmentsBoxName);
      if (box == null) return;
      final encoded = jsonEncode(shipments.map((s) => s.toJson()).toList());
      await box.put(_keyShipments, encoded);
    } catch (_) {}
  }

  static List<ShipmentModel> getCachedShipments() {
    try {
      final box = _box(shipmentsBoxName);
      final raw = box?.get(_keyShipments);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // --- Dashboard ---
  static Future<void> cacheDashboardSummary(DashboardSummaryModel summary) async {
    try {
      final box = _box(dashboardBoxName);
      if (box == null) return;
      final encoded = jsonEncode(summary.toJson());
      await box.put(_keyDashboard, encoded);
    } catch (_) {}
  }

  static DashboardSummaryModel? getCachedDashboardSummary() {
    try {
      final box = _box(dashboardBoxName);
      final raw = box?.get(_keyDashboard);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DashboardSummaryModel.fromJson(decoded);
      } else if (decoded is Map) {
        return DashboardSummaryModel.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  // --- Branches ---
  static Future<void> cacheAllowedBranches(AllowedBranchesModel branches) async {
    try {
      final box = _box(metadataBoxName);
      if (box == null) return;
      final encoded = jsonEncode(branches.toJson());
      await box.put(_keyBranches, encoded);
    } catch (_) {}
  }

  static AllowedBranchesModel? getCachedAllowedBranches() {
    try {
      final box = _box(metadataBoxName);
      final raw = box?.get(_keyBranches);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AllowedBranchesModel.fromJson(decoded);
      } else if (decoded is Map) {
        return AllowedBranchesModel.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  static Future<void> cacheBranches(List<BranchModel> branches) async {
    try {
      final box = _box(metadataBoxName);
      if (box == null) return;
      final encoded = jsonEncode(branches.map((b) => b.toJson()).toList());
      await box.put(_keyBranches, encoded);
    } catch (_) {}
  }

  static List<BranchModel> getCachedBranches() {
    try {
      final box = _box(metadataBoxName);
      final raw = box?.get(_keyBranches);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => BranchModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // --- Package Types ---
  static Future<void> cachePackageTypes(List<PackageTypeModel> types) async {
    try {
      final box = _box(metadataBoxName);
      if (box == null) return;
      final encoded = jsonEncode(types.map((t) => t.toJson()).toList());
      await box.put(_keyPackageTypes, encoded);
    } catch (_) {}
  }

  static List<PackageTypeModel> getCachedPackageTypes() {
    try {
      final box = _box(metadataBoxName);
      final raw = box?.get(_keyPackageTypes);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => PackageTypeModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // --- Clear ---
  static Future<void> clearAll() async {
    try {
      await Future.wait([
        if (_box(shipmentsBoxName) != null) _box(shipmentsBoxName)!.clear(),
        if (_box(dashboardBoxName) != null) _box(dashboardBoxName)!.clear(),
        if (_box(metadataBoxName) != null) _box(metadataBoxName)!.clear(),
      ]);
    } catch (_) {}
  }
}
