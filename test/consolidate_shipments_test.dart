import 'package:flutter_test/flutter_test.dart';
import 'package:done_express/core/network/api_client.dart';
import 'package:done_express/data/models/pickup_point_model.dart';
import 'package:done_express/data/models/shipment_model.dart';
import 'package:done_express/data/repositories/metadata_repository.dart';
import 'package:done_express/data/repositories/shipping_repository.dart';
import 'package:done_express/data/services/metadata_service.dart';
import 'package:done_express/data/services/shipping_service.dart';
import 'package:done_express/ui/features/new_shipment/cubits/consolidate_shipments_cubit.dart';

class _FakeShippingRepo extends ShippingRepository {
  final List<ShipmentModel> available;
  Map<String, dynamic>? lastPayload;

  _FakeShippingRepo(this.available)
      : super(shippingService: ShippingService(apiClient: ApiClient()));

  @override
  Future<List<ShipmentModel>> getAvailableForConsolidation({int? branchId}) async => available;

  @override
  Future<ShipmentModel> consolidateShipments(Map<String, dynamic> payload) async {
    lastPayload = payload;
    return ShipmentModel(
      id: 999,
      name: 'DN-BUNDLE-1',
      trackingNumber: 'DN-BUNDLE-1',
      status: 'created',
      statusLabel: 'قيد المعالجة',
      originBranch: available.first.originBranch,
      currentBranch: available.first.currentBranch,
      destinationBranch: available.first.destinationBranch,
    );
  }
}

class _FakeMetadataRepo extends MetadataRepository {
  final List<PickupPointModel> points;

  _FakeMetadataRepo(this.points)
      : super(metadataService: MetadataService(apiClient: ApiClient()));

  @override
  Future<List<PickupPointModel>> getPickupPoints({int? branchId}) async => points;
}

void main() {
  final sharorah = BranchInfoModel(id: 5, name: 'شرورة', code: 'SH');
  final mukallaHub = BranchInfoModel(id: 1, name: 'المكلا', code: 'MK');
  final aden = BranchInfoModel(id: 2, name: 'عدن', code: 'AD');
  final tarim = BranchInfoModel(id: 3, name: 'تريم', code: 'TR');

  ShipmentModel child({
    required int id,
    required BranchInfoModel origin,
    required BranchInfoModel hub,
    required BranchInfoModel dest,
    int? ppId,
  }) {
    return ShipmentModel(
      id: id,
      name: 'DN-$id',
      trackingNumber: 'DN-$id',
      status: 'ready_for_consolidation',
      statusLabel: 'جاهزة للتجميع',
      isConsolidated: true,
      originBranch: origin,
      currentBranch: hub,
      destinationBranch: dest,
      pickupPoint: ppId != null ? PickupPointInfoModel(id: ppId, name: 'PP $ppId') : null,
      receiver: PersonContactModel(name: 'سالم', phone: '711510077', address: 'عدن'),
      piecesCount: 2,
    );
  }

  test('locks selection to matching hub, origin, and destination and submits min 1 shipment', () async {
    final s1 = child(id: 10, origin: sharorah, hub: mukallaHub, dest: aden, ppId: 4);
    final s2 = child(id: 11, origin: sharorah, hub: mukallaHub, dest: aden, ppId: 4);
    final sDiffDest = child(id: 12, origin: sharorah, hub: mukallaHub, dest: tarim, ppId: 9);

    final shipRepo = _FakeShippingRepo([s1, s2, sDiffDest]);
    final metaRepo = _FakeMetadataRepo([
      PickupPointModel(id: 4, name: 'نقطة عدن', branchId: 2, branchName: 'عدن'),
      PickupPointModel(id: 9, name: 'نقطة تريم', branchId: 3, branchName: 'تريم'),
    ]);

    final cubit = ConsolidateShipmentsCubit(
      shippingRepository: shipRepo,
      metadataRepository: metaRepo,
    );

    await cubit.initialize();
    expect(cubit.state.availableShipments.length, 3);

    // Select first shipment -> locks route to sharorah -> aden at mukallaHub
    cubit.toggleShipment(s1);
    expect(cubit.state.selectedIds, {10});
    expect(cubit.state.isCompatibleWithSelection(s2), isTrue);
    expect(cubit.state.isCompatibleWithSelection(sDiffDest), isFalse);

    // Attempting to select incompatible destination is blocked
    cubit.toggleShipment(sDiffDest);
    expect(cubit.state.selectedIds, {10});
    expect(cubit.state.errorMessage, isNotNull);

    // Selecting compatible shipment succeeds
    cubit.toggleShipment(s2);
    expect(cubit.state.selectedIds, {10, 11});
    expect(cubit.state.totalPieces, 4);
    expect(cubit.state.selectedPickupPointId, 4);

    // Submit consolidation
    final ok = await cubit.submitConsolidation();
    expect(ok, isTrue);
    expect(shipRepo.lastPayload?['shipment_ids'], [10, 11]);
    expect(shipRepo.lastPayload?['pickup_point_id'], 4);
    expect(cubit.state.createdShipment?.trackingNumber, 'DN-BUNDLE-1');

    await cubit.close();
  });
}
