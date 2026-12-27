import 'branch_model.dart';
import 'shipment_model.dart';

class OpsPermissions {
  final bool canReceive;
  final bool canDeliver;
  final bool canReportFailedDelivery;
  final bool canViewCustody;
  final bool canViewCommissions;
  final bool canManageShelves;
  final bool canCreateTrip;
  final bool canDepartArriveTrip;
  final bool canDeconsolidate;
  final bool canCloseTrip;
  final bool canViewAllBranches;

  const OpsPermissions({
    this.canReceive = false,
    this.canDeliver = false,
    this.canReportFailedDelivery = false,
    this.canViewCustody = false,
    this.canViewCommissions = false,
    this.canManageShelves = false,
    this.canCreateTrip = false,
    this.canDepartArriveTrip = false,
    this.canDeconsolidate = false,
    this.canCloseTrip = false,
    this.canViewAllBranches = false,
  });

  factory OpsPermissions.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return const OpsPermissions();
    }
    final json = Map<String, dynamic>.from(rawJson);
    bool parseFlag(String snakeKey, String camelKey) {
      final val = json.containsKey(snakeKey) ? json[snakeKey] : json[camelKey];
      return val == true;
    }

    return OpsPermissions(
      canReceive: parseFlag('can_receive', 'canReceive'),
      canDeliver: parseFlag('can_deliver', 'canDeliver'),
      canReportFailedDelivery: parseFlag('can_report_failed_delivery', 'canReportFailedDelivery'),
      canViewCustody: parseFlag('can_view_custody', 'canViewCustody'),
      canViewCommissions: parseFlag('can_view_commissions', 'canViewCommissions'),
      canManageShelves: parseFlag('can_manage_shelves', 'canManageShelves'),
      canCreateTrip: parseFlag('can_create_trip', 'canCreateTrip'),
      canDepartArriveTrip: parseFlag('can_depart_arrive_trip', 'canDepartArriveTrip'),
      canDeconsolidate: parseFlag('can_deconsolidate', 'canDeconsolidate'),
      canCloseTrip: parseFlag('can_close_trip', 'canCloseTrip'),
      canViewAllBranches: parseFlag('can_view_all_branches', 'canViewAllBranches'),
    );
  }

  Map<String, dynamic> toJson() => {
    'can_receive': canReceive,
    'can_deliver': canDeliver,
    'can_report_failed_delivery': canReportFailedDelivery,
    'can_view_custody': canViewCustody,
    'can_view_commissions': canViewCommissions,
    'can_manage_shelves': canManageShelves,
    'can_create_trip': canCreateTrip,
    'can_depart_arrive_trip': canDepartArriveTrip,
    'can_deconsolidate': canDeconsolidate,
    'can_close_trip': canCloseTrip,
    'can_view_all_branches': canViewAllBranches,
  };
}

class UserModel {
  final int id;
  final String name;
  final String login;
  final String? email;
  final String? phone;
  final String userType;
  final PartnerModel? partner;
  final String? role;
  final bool isHq;
  final bool isCourierFlag;
  final bool canActAsCourierFlag;
  final String? courierPaymentType;
  final Map<String, dynamic>? pickupPoint;
  final String? lang;
  final OpsPermissions permissions;
  final BranchModel? activeBranch;
  final List<BranchModel> allowedBranches;

  UserModel({
    required this.id,
    required this.name,
    required this.login,
    this.email,
    this.phone,
    this.userType = 'customer',
    this.partner,
    this.role,
    this.isHq = false,
    this.isCourierFlag = false,
    this.canActAsCourierFlag = false,
    this.courierPaymentType,
    this.pickupPoint,
    this.lang,
    this.permissions = const OpsPermissions(),
    this.activeBranch,
    this.allowedBranches = const [],
  });

  /// Pure courier mode (restricted 3-tab CourierScaffold).
  bool get isCourier =>
      isCourierFlag ||
      role?.toLowerCase() == 'courier' ||
      userType == 'courier' ||
      userType == 'driver';

  /// True for both pure couriers and hybrid branch employees who also deliver as couriers.
  bool get canActAsCourier => isCourier || canActAsCourierFlag;

  bool get isEmployee =>
      isCourier ||
      userType == 'employee' ||
      userType == 'admin' ||
      userType == 'operations';
  bool get isBranchEmployee => isEmployee && !isCourier;
  bool get isCustomer => !isEmployee;

  String get homeRoute =>
      isCourier ? '/courier/deliveries' : (isEmployee ? '/ops/hub' : '/dashboard');

  bool canReportFailedDeliveryForShipment(ShipmentModel shipment) {
    if (!isEmployee) return false;
    final hasPerm = permissions.canReportFailedDelivery || (isCourier && permissions.canDeliver);
    if (!hasPerm) return false;
    if (shipment.status != 'ready_for_pickup') return false;
    if (isCourier) return true;
    if (hasAllBranchesAccess) return true;
    return isBranchAuthorized(shipment.currentBranch?.id);
  }

  bool get hasAllBranchesAccess => isHq || permissions.canViewAllBranches;

  Set<int> get authorizedBranchIds {
    if (allowedBranches.isNotEmpty) {
      return allowedBranches.map((b) => b.id).where((id) => id > 0).toSet();
    }
    if (activeBranch != null && activeBranch!.id > 0) {
      return {activeBranch!.id};
    }
    if (partner?.branchId != null && partner!.branchId! > 0) {
      return {partner!.branchId!};
    }
    return const {};
  }

  bool isBranchAuthorized(int? branchId) {
    if (hasAllBranchesAccess) return true;
    if (branchId == null || branchId <= 0) return false;
    return authorizedBranchIds.contains(branchId);
  }

  int? _effectiveReceivingBranchId(ShipmentModel shipment) {
    final currentId = shipment.currentBranch?.id;
    if (currentId != null && currentId > 0) return currentId;
    final originId = shipment.originBranch?.id;
    if (originId != null && originId > 0) return originId;
    return null;
  }

  bool get canAccessTrips =>
      permissions.canCreateTrip ||
      permissions.canDepartArriveTrip ||
      permissions.canDeconsolidate ||
      permissions.canCloseTrip;

  bool canReceiveShipment(ShipmentModel shipment) {
    if (!isEmployee || !permissions.canReceive) return false;
    if (shipment.status != 'created' && shipment.status != 'draft' && shipment.status != 'received') {
      return false;
    }
    if (hasAllBranchesAccess) return true;
    return isBranchAuthorized(_effectiveReceivingBranchId(shipment));
  }

  bool canDeliverShipment(ShipmentModel shipment) {
    if (!isEmployee || !permissions.canDeliver) return false;
    final validStatus = shipment.deliveryMethod == 'pickup_point'
        ? shipment.status == 'ready_for_pickup'
        : (shipment.status == 'ready_for_pickup' || shipment.status == 'warehouse');
    if (!validStatus) return false;
    if (hasAllBranchesAccess) return true;
    return isBranchAuthorized(shipment.currentBranch?.id);
  }

  bool canManageShelfForShipment(ShipmentModel shipment) {
    if (!isEmployee || !permissions.canManageShelves) return false;
    if (shipment.status != 'warehouse' && shipment.status != 'ready_for_pickup') {
      return false;
    }
    if (hasAllBranchesAccess) return true;
    return isBranchAuthorized(shipment.currentBranch?.id);
  }

  bool canPrepareDeliveryForShipment(ShipmentModel shipment) {
    if (!isBranchEmployee) return false;
    if (!permissions.canManageShelves && !permissions.canDeliver) return false;
    if (shipment.status != 'warehouse' && shipment.status != 'ready_for_pickup') {
      return false;
    }
    if (hasAllBranchesAccess) return true;
    return isBranchAuthorized(shipment.currentBranch?.id);
  }

  factory UserModel.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return UserModel(id: 0, name: '', login: '');
    }
    final json = Map<String, dynamic>.from(rawJson);
    final userMap = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'])
        : json;
    final partnerMap = json['partner'] is Map
        ? Map<String, dynamic>.from(json['partner'])
        : (userMap['partner'] is Map ? Map<String, dynamic>.from(userMap['partner']) : null);

    final id = userMap['id'] is int
        ? userMap['id']
        : int.tryParse(userMap['id']?.toString() ?? '') ?? 0;

    final rawType = (userMap['user_type'] ?? userMap['type'] ?? partnerMap?['user_type'] ?? '')
        .toString()
        .toLowerCase();

    final rawRole = userMap['role'] ?? json['role'];
    final rawIsHq = userMap['is_hq'] ?? userMap['isHq'] ?? json['is_hq'] ?? json['isHq'];
    final rawIsCourier = userMap['is_courier_only'] ??
        userMap['isCourierOnly'] ??
        json['is_courier_only'] ??
        json['isCourierOnly'] ??
        userMap['is_courier'] ??
        userMap['isCourier'] ??
        json['is_courier'] ??
        json['isCourier'];
    final rawCanActAsCourier = userMap['can_act_as_courier'] ??
        userMap['canActAsCourier'] ??
        json['can_act_as_courier'] ??
        json['canActAsCourier'];
    final rawCourierPaymentType = userMap['courier_payment_type'] ??
        userMap['courierPaymentType'] ??
        json['courier_payment_type'] ??
        json['courierPaymentType'];
    final rawPickupPoint = userMap['pickup_point'] ??
        userMap['pickupPoint'] ??
        json['pickup_point'] ??
        json['pickupPoint'];
    final rawLang = (userMap['lang'] ?? json['lang'])?.toString().toLowerCase();
    String? normalizedLang;
    if (rawLang != null && rawLang.isNotEmpty) {
      if (rawLang.startsWith('ar')) {
        normalizedLang = 'ar';
      } else if (rawLang.startsWith('en')) {
        normalizedLang = 'en';
      }
    }
    final rawPermissions = userMap['permissions'] ?? json['permissions'];
    final rawActiveBranch = userMap['active_branch'] ??
        userMap['activeBranch'] ??
        json['active_branch'] ??
        json['activeBranch'];
    final rawAllowedBranches = userMap['allowed_branches'] ??
        userMap['allowedBranches'] ??
        json['allowed_branches'] ??
        json['allowedBranches'];

    return UserModel(
      id: id,
      name: userMap['name']?.toString() ?? '',
      login: userMap['login']?.toString() ?? '',
      email: userMap['email'] is String ? userMap['email'] : null,
      phone: userMap['phone'] is String ? userMap['phone'] : null,
      userType: rawType.isNotEmpty ? rawType : 'customer',
      partner: partnerMap != null ? PartnerModel.fromJson(partnerMap) : null,
      role: rawRole is String && rawRole.isNotEmpty ? rawRole : null,
      isHq: rawIsHq == true,
      isCourierFlag: rawIsCourier == true,
      canActAsCourierFlag: rawCanActAsCourier == true,
      courierPaymentType:
          rawCourierPaymentType is String && rawCourierPaymentType.isNotEmpty
              ? rawCourierPaymentType
              : null,
      pickupPoint: rawPickupPoint is Map
          ? Map<String, dynamic>.from(rawPickupPoint)
          : null,
      lang: normalizedLang,
      permissions: OpsPermissions.fromJson(rawPermissions),
      activeBranch: rawActiveBranch is Map
          ? BranchModel.fromJson(Map<String, dynamic>.from(rawActiveBranch))
          : null,
      allowedBranches: rawAllowedBranches is List
          ? rawAllowedBranches
              .whereType<Map>()
              .map((b) => BranchModel.fromJson(Map<String, dynamic>.from(b)))
              .toList()
          : const [],
    );
  }

  UserModel copyWith({
    int? id,
    String? name,
    String? login,
    String? email,
    String? phone,
    String? userType,
    PartnerModel? partner,
    String? role,
    bool? isHq,
    bool? isCourierFlag,
    bool? canActAsCourierFlag,
    String? courierPaymentType,
    Map<String, dynamic>? pickupPoint,
    String? lang,
    OpsPermissions? permissions,
    BranchModel? activeBranch,
    List<BranchModel>? allowedBranches,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      login: login ?? this.login,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      userType: userType ?? this.userType,
      partner: partner ?? this.partner,
      role: role ?? this.role,
      isHq: isHq ?? this.isHq,
      isCourierFlag: isCourierFlag ?? this.isCourierFlag,
      canActAsCourierFlag: canActAsCourierFlag ?? this.canActAsCourierFlag,
      courierPaymentType: courierPaymentType ?? this.courierPaymentType,
      pickupPoint: pickupPoint ?? this.pickupPoint,
      lang: lang ?? this.lang,
      permissions: permissions ?? this.permissions,
      activeBranch: activeBranch ?? this.activeBranch,
      allowedBranches: allowedBranches ?? this.allowedBranches,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'login': login,
    'email': email,
    'phone': phone,
    'user_type': userType,
    'partner': partner?.toJson(),
    'role': role,
    'is_hq': isHq,
    'is_courier': isCourier,
    'is_courier_only': isCourier,
    'can_act_as_courier': canActAsCourier,
    'courier_payment_type': courierPaymentType,
    'pickup_point': pickupPoint,
    'lang': lang,
    'permissions': permissions.toJson(),
    'active_branch': activeBranch?.toJson(),
    'allowed_branches': allowedBranches.map((b) => b.toJson()).toList(),
  };
}

class PartnerModel {
  final int id;
  final String name;
  final int? branchId;
  final String? branchName;
  final String? branchCode;
  final bool hasActiveContract;
  final String? phone;
  final String? userType;

  PartnerModel({
    required this.id,
    required this.name,
    this.branchId,
    this.branchName,
    this.branchCode,
    this.hasActiveContract = true,
    this.phone,
    this.userType,
  });

  factory PartnerModel.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return PartnerModel(id: 0, name: '');
    }
    final json = Map<String, dynamic>.from(rawJson);

    String? bName;
    if (json['branch_name'] is String) {
      bName = json['branch_name'];
    } else if (json['branch'] is Map && json['branch']['name'] is String) {
      bName = json['branch']['name'];
    }

    String? bCode;
    if (json['branch_code'] is String) {
      bCode = json['branch_code'];
    } else if (json['branch'] is Map && json['branch']['code'] is String) {
      bCode = json['branch']['code'];
    }

    return PartnerModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      branchId: json['branch_id'] is int
          ? json['branch_id']
          : int.tryParse(json['branch_id']?.toString() ?? ''),
      branchName: bName,
      branchCode: bCode,
      hasActiveContract: json['has_active_contract'] == true || json['has_active_contract'] == null,
      phone: json['phone'] is String ? json['phone'] : null,
      userType: json['user_type'] is String ? json['user_type'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'branch_id': branchId,
    'branch_name': branchName,
    'branch_code': branchCode,
    'has_active_contract': hasActiveContract,
    'phone': phone,
    'user_type': userType,
  };
}
