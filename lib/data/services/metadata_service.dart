import '../../core/network/api_client.dart';
import '../models/branch_model.dart';
import '../models/pickup_point_model.dart';
import '../models/package_type_model.dart';
import '../models/contract_model.dart';
import '../models/address_model.dart';

class MetadataService {
  final ApiClient _apiClient;
  MetadataService({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<AllowedBranchesModel> getBranches() async {
    dynamic response;
    try {
      response = await _apiClient.get('/api/v1/store/branches');
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        response = await _apiClient.get('/api/v1/portal/coverage/destinations');
      } else {
        rethrow;
      }
    }

    if (response is Map<String, dynamic>) {
      return AllowedBranchesModel.fromJson(response);
    } else if (response is Map) {
      return AllowedBranchesModel.fromJson(Map<String, dynamic>.from(response));
    } else if (response is List) {
      return AllowedBranchesModel(
        allowedDestinations: response
            .whereType<Map>()
            .map((item) => BranchModel.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
      );
    }
    return AllowedBranchesModel(allowedDestinations: []);
  }

  Future<List<PickupPointModel>> getPickupPoints({int? branchId}) async {
    final query = <String, String>{};
    if (branchId != null) query['branch_id'] = branchId.toString();

    dynamic response;
    try {
      response = await _apiClient.get('/api/v1/store/pickup-points', queryParams: query);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        return [];
      }
      rethrow;
    }

    if (response is List) {
      return response
          .whereType<Map>()
          .map((item) => PickupPointModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return [];
  }

  Future<List<PackageTypeModel>> getPackageTypes() async {
    dynamic response;
    try {
      response = await _apiClient.get('/api/v1/store/package-types');
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        response = await _apiClient.get('/api/v1/portal/coverage/package-types');
      } else {
        rethrow;
      }
    }

    if (response is List) {
      return response
          .whereType<Map>()
          .map((item) => PackageTypeModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return [];
  }

  Future<StoreContractModel> getContract() async {
    dynamic response;
    try {
      response = await _apiClient.get('/api/v1/store/contract');
    } catch (_) {
      response = await _apiClient.get('/api/v1/shipping/contract');
    }
    if (response is Map<String, dynamic>) {
      return StoreContractModel.fromJson(response);
    } else if (response is Map) {
      return StoreContractModel.fromJson(Map<String, dynamic>.from(response));
    }
    return StoreContractModel(
      id: 0,
      title: 'عقد شحن',
      reference: '',
      status: 'Running',
      dateStart: '',
      dateEnd: '',
      pricingRules: [],
    );
  }

  Future<List<CustomerAddressModel>> getAddresses() async {
    dynamic response;
    try {
      response = await _apiClient.get('/api/v1/store/addresses');
    } catch (_) {
      response = await _apiClient.get('/api/v1/shipping/addresses');
    }
    if (response is List) {
      return response
          .whereType<Map>()
          .map((item) => CustomerAddressModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return [];
  }

  Future<CustomerAddressModel> createAddress(Map<String, dynamic> data) async {
    dynamic response;
    try {
      response = await _apiClient.post('/api/v1/store/addresses', data);
    } catch (_) {
      response = await _apiClient.post('/api/v1/shipping/addresses', data);
    }
    if (response is Map<String, dynamic>) {
      return CustomerAddressModel.fromJson(response);
    } else if (response is Map) {
      return CustomerAddressModel.fromJson(Map<String, dynamic>.from(response));
    }
    throw Exception('استجابة غير صالحة عند إنشاء العنوان');
  }

  Future<void> deleteAddress(int id) async {
    try {
      await _apiClient.delete('/api/v1/store/addresses/$id');
    } catch (_) {
      await _apiClient.delete('/api/v1/shipping/addresses/$id');
    }
  }

  Future<List<Map<String, dynamic>>> getInternationalCompanies() async {
    try {
      final response = await _apiClient.get('/api/v1/store/international-companies');
      if (response is List) {
        return response
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (response is Map) {
        final data = response['companies'] ?? response['data'] ?? response['items'];
        if (data is List) {
          return data
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<List<Map<String, dynamic>>> getHandlingAlerts() async {
    for (final path in const [
      '/api/v1/store/handling-alerts',
      '/api/v1/ops/handling-alerts',
    ]) {
      try {
        final response = await _apiClient.get(path);
        if (response is List) {
          return response
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (response is Map) {
          final data = response['alerts'] ?? response['data'] ?? response['items'];
          if (data is List) {
            return data
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
        }
      } catch (_) {}
    }
    return [];
  }
}
