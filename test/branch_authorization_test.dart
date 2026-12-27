import 'package:flutter_test/flutter_test.dart';
import 'package:done_express/data/models/branch_model.dart';
import 'package:done_express/data/models/shipment_model.dart';
import 'package:done_express/data/models/user_model.dart';

void main() {
  final adenBranch = BranchModel(id: 2, name: 'عدن', code: 'AD');
  final sharorahBranch = BranchModel(id: 5, name: 'شرورة', code: 'sh');

  ShipmentModel buildShipment({
    required String status,
    String? deliveryMethod,
    BranchInfoModel? origin,
    BranchInfoModel? current,
    BranchInfoModel? destination,
  }) {
    return ShipmentModel(
      id: 404,
      name: 'DN021004',
      trackingNumber: 'DN021004',
      status: status,
      statusLabel: status,
      deliveryMethod: deliveryMethod,
      originBranch: origin,
      currentBranch: current,
      destinationBranch: destination,
    );
  }

  group('UserModel branch authorization', () {
    final adenEmployee = UserModel(
      id: 10,
      name: 'عاطف اليافعي',
      login: 'atef',
      userType: 'employee',
      isHq: false,
      permissions: const OpsPermissions(
        canReceive: true,
        canDeliver: true,
        canManageShelves: true,
        canViewAllBranches: false,
      ),
      activeBranch: adenBranch,
      allowedBranches: [adenBranch],
    );

    final hqManager = UserModel(
      id: 1,
      name: 'HQ Manager',
      login: 'hq',
      userType: 'employee',
      isHq: true,
      permissions: const OpsPermissions(
        canReceive: true,
        canDeliver: true,
        canManageShelves: true,
        canViewAllBranches: true,
      ),
      activeBranch: adenBranch,
      allowedBranches: [adenBranch, sharorahBranch],
    );

    test('Aden-only employee CANNOT receive shipment located in Sharorah even if destination is Aden', () {
      final dn021004 = buildShipment(
        status: 'created',
        deliveryMethod: 'pickup_point',
        origin: BranchInfoModel(id: 5, name: 'شرورة', code: 'sh'),
        current: BranchInfoModel(id: 5, name: 'شرورة', code: 'sh'),
        destination: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
      );

      expect(adenEmployee.canReceiveShipment(dn021004), isFalse);
      expect(adenEmployee.canDeliverShipment(dn021004), isFalse);
      expect(adenEmployee.canManageShelfForShipment(dn021004), isFalse);
    });

    test('Aden-only employee CAN receive shipment located in Aden', () {
      final localShipment = buildShipment(
        status: 'created',
        origin: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
        current: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
        destination: BranchInfoModel(id: 5, name: 'شرورة', code: 'sh'),
      );

      expect(adenEmployee.canReceiveShipment(localShipment), isTrue);
    });

    test('Aden-only employee CAN deliver/assign shelf once shipment arrives in Aden', () {
      final arrivedAtAden = buildShipment(
        status: 'ready_for_pickup',
        deliveryMethod: 'pickup_point',
        origin: BranchInfoModel(id: 5, name: 'شرورة', code: 'sh'),
        current: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
        destination: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
      );

      expect(adenEmployee.canDeliverShipment(arrivedAtAden), isTrue);
      expect(adenEmployee.canManageShelfForShipment(arrivedAtAden), isTrue);
    });

    test('HQ manager CAN receive shipment at any branch', () {
      final dn021004 = buildShipment(
        status: 'created',
        origin: BranchInfoModel(id: 5, name: 'شرورة', code: 'sh'),
        current: BranchInfoModel(id: 5, name: 'شرورة', code: 'sh'),
        destination: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
      );

      expect(hqManager.canReceiveShipment(dn021004), isTrue);
    });

    test('Employee without canReceive permission CANNOT receive even in own branch', () {
      final restrictedEmployee = adenEmployee.copyWith(
        permissions: const OpsPermissions(canReceive: false, canDeliver: true),
      );
      final localShipment = buildShipment(
        status: 'created',
        origin: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
        current: BranchInfoModel(id: 2, name: 'عدن', code: 'AD'),
      );

      expect(restrictedEmployee.canReceiveShipment(localShipment), isFalse);
    });
  });
}
