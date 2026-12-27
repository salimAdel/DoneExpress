import '../models/shipment_model.dart';
import '../models/trip_model.dart';
import '../models/branch_model.dart';
import '../models/package_type_model.dart';
import '../models/commission_model.dart';
import '../services/operations_service.dart';

class OperationsRepository {
  final OperationsService _service;
  OperationsRepository({required OperationsService service}) : _service = service;

  Future<Map<String, dynamic>> getProfile() => _service.getOpsProfile();

  Future<List<BranchModel>> getBranches() => _service.getBranches();

  Future<List<PackageTypeModel>> getPackageTypes({int? shipmentId, int? branchId}) =>
      _service.getPackageTypes(shipmentId: shipmentId, branchId: branchId);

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

  Future<List<Map<String, dynamic>>> getOpsPickupPoints({required int branchId}) =>
      _service.getOpsPickupPoints(branchId: branchId);

  Future<List<Map<String, dynamic>>> getOpsShelves({required int pickupPointId}) =>
      _service.getOpsShelves(pickupPointId: pickupPointId);

  Future<Map<String, dynamic>> assignPickupPointAndShelf({
    required dynamic shipmentIdOrTracking,
    required int pickupPointId,
    required int shelfId,
    String? notes,
  }) =>
      _service.assignPickupPointAndShelf(
        shipmentIdOrTracking: shipmentIdOrTracking,
        pickupPointId: pickupPointId,
        shelfId: shelfId,
        notes: notes,
      );

  Future<List<Map<String, dynamic>>> getOpsCouriers({int? branchId, String? search}) =>
      _service.getOpsCouriers(branchId: branchId, search: search);

  Future<Map<String, dynamic>> assignCourier({
    required dynamic shipmentIdOrTracking,
    required int courierId,
    String? notes,
  }) =>
      _service.assignCourier(
        shipmentIdOrTracking: shipmentIdOrTracking,
        courierId: courierId,
        notes: notes,
      );

  Future<List<Map<String, dynamic>>> getThirdPartyCarriers({String? search}) =>
      _service.getThirdPartyCarriers(search: search);

  Future<Map<String, dynamic>> handoverThirdParty({
    required dynamic shipmentIdOrTracking,
    required int thirdPartyPartnerId,
    required String thirdPartyTrackingNumber,
    String? notes,
  }) =>
      _service.handoverThirdParty(
        shipmentIdOrTracking: shipmentIdOrTracking,
        thirdPartyPartnerId: thirdPartyPartnerId,
        thirdPartyTrackingNumber: thirdPartyTrackingNumber,
        notes: notes,
      );

  Future<List<ShipmentModel>> getReadyForDelivery({
    int? branchId,
    int? pickupPointId,
    bool assignedToMe = false,
    String? search,
  }) =>
      _service.getReadyForDelivery(
        branchId: branchId,
        pickupPointId: pickupPointId,
        assignedToMe: assignedToMe,
        search: search,
      );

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
    String? deliveryCode,
    bool codCollected = false,
    String? collectionMethod,
    int? bankJournalId,
    String? bankTransferReference,
    String? bankTransferReceiptBase64,
    String? bankTransferReceiptFilename,
    String? deliveryPhotoBase64,
    String? deliveryPhotoFilename,
    String? notes,
  }) {
    return _service.deliverToCustomer(
      trackingNumber: trackingNumber,
      deliveryCode: deliveryCode,
      codCollected: codCollected,
      collectionMethod: collectionMethod,
      bankJournalId: bankJournalId,
      bankTransferReference: bankTransferReference,
      bankTransferReceiptBase64: bankTransferReceiptBase64,
      bankTransferReceiptFilename: bankTransferReceiptFilename,
      deliveryPhotoBase64: deliveryPhotoBase64,
      deliveryPhotoFilename: deliveryPhotoFilename,
      notes: notes,
    );
  }

  Future<Map<String, dynamic>> resendDeliveryCode(String trackingNumber) =>
      _service.resendDeliveryCode(trackingNumber);

  Future<List<Map<String, dynamic>>> getOpsBankAccounts() =>
      _service.getOpsBankAccounts();

  Future<Map<String, dynamic>> getCustodySummary() =>
      _service.getCustodySummary();

  Future<Map<String, dynamic>> resubmitBankReceipt({
    int? collectionId,
    String? trackingNumber,
    required int bankJournalId,
    String? bankTransferReference,
    required String bankTransferReceiptBase64,
    String? bankTransferReceiptFilename,
    String? notes,
  }) =>
      _service.resubmitBankReceipt(
        collectionId: collectionId,
        trackingNumber: trackingNumber,
        bankJournalId: bankJournalId,
        bankTransferReference: bankTransferReference,
        bankTransferReceiptBase64: bankTransferReceiptBase64,
        bankTransferReceiptFilename: bankTransferReceiptFilename,
        notes: notes,
      );

  Future<Map<String, dynamic>> reportFailedDelivery({
    required String trackingNumber,
    required String reason,
    String action = 'attempt',
    String? notes,
    String? photoBase64,
    String? photoFilename,
  }) =>
      _service.reportFailedDelivery(
        trackingNumber: trackingNumber,
        reason: reason,
        action: action,
        notes: notes,
        photoBase64: photoBase64,
        photoFilename: photoFilename,
      );

  Future<CourierCommissionsResponse> getCourierCommissions({
    String? state,
    String? dateFrom,
    String? dateTo,
    int limit = 50,
  }) =>
      _service.getCourierCommissions(
        state: state,
        dateFrom: dateFrom,
        dateTo: dateTo,
        limit: limit,
      );
}

