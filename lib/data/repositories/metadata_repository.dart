import '../services/metadata_service.dart';
import '../models/branch_model.dart';
import '../models/pickup_point_model.dart';
import '../models/package_type_model.dart';
import '../models/contract_model.dart';
import '../models/address_model.dart';
import '../../core/storage/local_cache_service.dart';

class MetadataRepository {
  final MetadataService _metadataService;
  MetadataRepository({required MetadataService metadataService})
      : _metadataService = metadataService;

  Future<AllowedBranchesModel> getBranches() async {
    try {
      final branches = await _metadataService.getBranches();
      await LocalCacheService.cacheAllowedBranches(branches);
      return branches;
    } catch (_) {
      final cached = LocalCacheService.getCachedAllowedBranches();
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<List<PickupPointModel>> getPickupPoints({int? branchId}) =>
      _metadataService.getPickupPoints(branchId: branchId);

  Future<List<PackageTypeModel>> getPackageTypes() async {
    try {
      final types = await _metadataService.getPackageTypes();
      await LocalCacheService.cachePackageTypes(types);
      return types;
    } catch (_) {
      final cached = LocalCacheService.getCachedPackageTypes();
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  Future<StoreContractModel> getContract() => _metadataService.getContract();
  Future<List<CustomerAddressModel>> getAddresses() => _metadataService.getAddresses();
  Future<CustomerAddressModel> createAddress(Map<String, dynamic> data) =>
      _metadataService.createAddress(data);
  Future<void> deleteAddress(int id) => _metadataService.deleteAddress(id);
  Future<List<Map<String, dynamic>>> getInternationalCompanies() =>
      _metadataService.getInternationalCompanies();
  Future<List<Map<String, dynamic>>> getHandlingAlerts() =>
      _metadataService.getHandlingAlerts();
}

