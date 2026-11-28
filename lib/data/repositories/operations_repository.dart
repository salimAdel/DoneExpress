import '../models/shipment_model.dart';
import '../models/trip_model.dart';
import '../models/branch_model.dart';
import '../models/package_type_model.dart';
import '../services/operations_service.dart';

class OperationsRepository {
  final OperationsService _service;
  OperationsRepository({required OperationsService service}) : _service = service;

  Future<Map<String, dynamic>> getProfile() => _service.getOpsProfile();

  Future<List<BranchModel>> getBranches() => _service.getBranches();

  Future<List<PackageTypeModel>> getPackageTypes() => _service.getPackageTypes();

  Future<List<Map<String, dynamic>>> getHandlingAlerts() => _service.getHandlingAlerts();

  Future<List<ShipmentModel>> getPendingReceipt({
    int? branchId,
    String? state,
    bool? isImport,
    String? search,
  }) {
    return _service.getPendingReceipt(
      branchId: branchId,
      state: state,
      isImport: isImport,
      search: search,
    );
  }

  Future<Map<String, dynamic>> receiveShipment({
    required dynamic shipmentIdOrTracking,
    String? trackingNumber,
    int? packageTypeId,
    double? weight,
    double? volume,
    int? piecesCount,
    List<int>? handlingAlertIds,
    String? notes,
    String? pickupPhotoBase64,
    String? pickupPhotoFilename,
  }) {
    return _service.receiveShipment(
      shipmentIdOrTracking: shipmentIdOrTracking,
      trackingNumber: trackingNumber,
      packageTypeId: packageTypeId,
      weight: weight,
      volume: volume,
      piecesCount: piecesCount,
      handlingAlertIds: handlingAlertIds,
      notes: notes,
      pickupPhotoBase64: pickupPhotoBase64,
      pickupPhotoFilename: pickupPhotoFilename,
    );
  }

  Future<List<TripModel>> getTrips({
    String? state,
    int? branchId,
    String? role,
  }) {
    return _service.getTrips(state: state, branchId: branchId, role: role);
  }

  Future<TripModel> getTripDetails(int tripId) => _service.getTripDetails(tripId);

  Future<TripModel> createTrip({
    required int destinationBranchId,
    int? originBranchId,
    String? expectedArrivalDatetime,
    String? notes,
  }) {
    return _service.createTrip(
      destinationBranchId: destinationBranchId,
      originBranchId: originBranchId,
      expectedArrivalDatetime: expectedArrivalDatetime,
      notes: notes,
    );
  }

  Future<Map<String, dynamic>> scanShipmentToTrip({
    required int tripId,
    required String trackingNumber,
    String? notes,
  }) {
    return _service.scanShipmentToTrip(
      tripId: tripId,
      trackingNumber: trackingNumber,
      notes: notes,
    );
  }

  Future<void> removeShipmentFromTrip({
    required int tripId,
    required int shipmentId,
  }) {
    return _service.removeShipmentFromTrip(tripId: tripId, shipmentId: shipmentId);
  }

  Future<TripModel> departTrip(int tripId) => _service.departTrip(tripId);

  Future<TripModel> arriveTrip(int tripId) => _service.arriveTrip(tripId);

  Future<Map<String, dynamic>> deconsolidateScan({
    required int tripId,
    required String trackingNumber,
    String? notes,
  }) {
    return _service.deconsolidateScan(
      tripId: tripId,
      trackingNumber: trackingNumber,
      notes: notes,
    );
  }

  Future<TripModel> closeTrip(int tripId) => _service.closeTrip(tripId);

  Future<Map<String, dynamic>> lookupShipment(String query) => _service.lookupShipment(query);

  Future<Map<String, dynamic>> deliverToCustomer({
    required String trackingNumber,
    bool codCollected = false,
    String? notes,
  }) {
    return _service.deliverToCustomer(
      trackingNumber: trackingNumber,
      codCollected: codCollected,
      notes: notes,
    );
  }
}

