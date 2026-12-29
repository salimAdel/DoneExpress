import '../../core/localization/app_strings.dart';
import 'safe_parser.dart';

class ChildShipmentModel {
  final int id;
  final String name;
  final String trackingNumber;
  final String? orderRef;
  final int piecesCount;
  final String state;

  ChildShipmentModel({
    required this.id,
    required this.name,
    required this.trackingNumber,
    this.orderRef,
    this.piecesCount = 1,
    required this.state,
  });

  factory ChildShipmentModel.fromJson(Map<String, dynamic> json) {
    return ChildShipmentModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: parseString(json['name']),
      trackingNumber: parseStringOrNull(json['tracking_number']) ?? parseString(json['name']),
      orderRef: parseStringOrNull(json['order_ref']),
      piecesCount: parseInt(json['pieces_count'], 1),
      state: parseString(json['state']),
    );
  }
}

class ShipmentModel {
  final int id;
  final String name;
  final String trackingNumber;
  final String? merchantTrackingNumber;
  final bool hasMerchantTracking;
  final int? internationalCompanyId;
  final String? internationalCompanyName;
  final bool canEdit;
  final String? clientOrderRef;
  final String status;
  final String statusLabel;
  final String? customerState;
  final String? customerStateLabel;
  final String? internalState;
  final String? deliveryMethod;
  final String? deliveryMethodLabel;
  final bool isImport;
  final bool isReturn;
  final String? returnType;
  final String? returnReason;
  final String? returnPickupMethod;
  final int? originalShipmentId;
  final String? originalShipmentName;
  final bool isConsolidated;
  final int? consolidatedShipmentId;
  final String? consolidatedShipmentName;
  final String? consolidatedShipmentTracking;
  final List<ChildShipmentModel> childShipments;
  final String? createdAt;

  final BranchInfoModel? originBranch;
  final BranchInfoModel? destinationBranch;
  final BranchInfoModel? currentBranch;
  final PickupPointInfoModel? pickupPoint;
  final ShelfInfoModel? shelf;
  final PersonContactModel? sender;
  final PersonContactModel? receiver;
  final CouriersInfoModel? couriers;
  final CourierDetailModel? thirdPartyPartner;
  final String? thirdPartyTrackingNumber;
  final PackageSpecsModel? package;
  final ShipmentFinancialsModel? financials;
  final List<HandlingAlertInfoModel> handlingAlerts;
  final String? notes;
  final LabelInfoModel? label;
  final bool hasPickupPhoto;
  final PickupProofModel? pickupProof;
  final bool deliveryCodeRequired;
  final bool deliveryCodeSent;
  final bool hasDeliveryPhoto;
  final DeliveryProofModel? deliveryProof;
  final DeliveryCollectionModel? deliveryCollection;

  // Fallbacks for direct fields
  final String? _legacyBranchName;
  final String? _legacyPickupPointName;
  final double _legacyWeight;
  final int _legacyPiecesCount;
  final String? _legacyContentDescription;

  ShipmentModel({
    required this.id,
    required this.name,
    required this.trackingNumber,
    this.merchantTrackingNumber,
    this.hasMerchantTracking = false,
    this.internationalCompanyId,
    this.internationalCompanyName,
    this.canEdit = false,
    this.clientOrderRef,
    required this.status,
    required this.statusLabel,
    this.customerState,
    this.customerStateLabel,
    this.internalState,
    this.deliveryMethod,
    this.deliveryMethodLabel,
    this.isImport = false,
    this.isReturn = false,
    this.returnType,
    this.returnReason,
    this.returnPickupMethod,
    this.originalShipmentId,
    this.originalShipmentName,
    this.isConsolidated = false,
    this.consolidatedShipmentId,
    this.consolidatedShipmentName,
    this.consolidatedShipmentTracking,
    this.childShipments = const [],
    this.createdAt,
    this.originBranch,
    this.destinationBranch,
    this.currentBranch,
    this.pickupPoint,
    this.shelf,
    this.sender,
    this.receiver,
    this.couriers,
    this.thirdPartyPartner,
    this.thirdPartyTrackingNumber,
    this.package,
    this.financials,
    this.handlingAlerts = const [],
    this.notes,
    this.label,
    this.hasPickupPhoto = false,
    this.pickupProof,
    this.deliveryCodeRequired = true,
    this.deliveryCodeSent = false,
    this.hasDeliveryPhoto = false,
    this.deliveryProof,
    this.deliveryCollection,
    String? branchName,
    String? pickupPointName,
    double weight = 1.0,
    int piecesCount = 1,
    String? contentDescription,
  })  : _legacyBranchName = branchName,
        _legacyPickupPointName = pickupPointName,
        _legacyWeight = weight,
        _legacyPiecesCount = piecesCount,
        _legacyContentDescription = contentDescription;

  // Getters for convenient UI access
  /// Always returns the official DoneExpress waybill number (e.g. DN021027, RET-...),
  /// falling back to trackingNumber only if name is absent.
  String get displayWaybill => name.trim().isNotEmpty ? name.trim() : trackingNumber.trim();

  /// Returns the external merchant/carrier tracking number (e.g. SHEIN / Amazon / AliExpress)
  /// only when present and different from the DoneExpress waybill number.
  String? get externalTrackingNumber {
    final m = (merchantTrackingNumber ?? '').trim();
    if (m.isNotEmpty && m != displayWaybill) return m;
    final t = trackingNumber.trim();
    if (t.isNotEmpty && t != displayWaybill) return t;
    return null;
  }

  String? get branchName => destinationBranch?.name ?? _legacyBranchName;
  String? get pickupPointName => pickupPoint?.name ?? _legacyPickupPointName;
  double get weight => package?.weight ?? _legacyWeight;
  int get piecesCount => package?.piecesCount ?? _legacyPiecesCount;
  String? get contentDescription => package?.contentDescription ?? _legacyContentDescription;

  factory ShipmentModel.fromJson(Map<String, dynamic> json, {bool isOps = false}) {
    final state = parseStringOrNull(json['status']) ?? parseStringOrNull(json['state']) ?? 'created';
    final tracking = parseStringOrNull(json['tracking_number']) ?? parseString(json['name']);
    final orderRef = parseStringOrNull(json['order_ref']) ?? parseStringOrNull(json['client_order_ref']);

    // Branch parsing
    BranchInfoModel? originB;
    if (json['origin_branch'] is Map) {
      originB = BranchInfoModel.fromJson(Map<String, dynamic>.from(json['origin_branch']));
    }

    BranchInfoModel? destB;
    String? legacyBranch;
    if (json['destination_branch'] is Map) {
      destB = BranchInfoModel.fromJson(Map<String, dynamic>.from(json['destination_branch']));
      legacyBranch = destB.name;
    } else if (json['destination_branch'] is String) {
      legacyBranch = json['destination_branch'];
    } else if (json['destination_branch_name'] is String) {
      legacyBranch = json['destination_branch_name'];
    }

    // Pickup point parsing
    PickupPointInfoModel? pp;
    String? legacyPp;
    if (json['pickup_point'] is Map<String, dynamic>) {
      pp = PickupPointInfoModel.fromJson(json['pickup_point']);
      legacyPp = pp.name;
    } else if (json['pickup_point'] is Map) {
      pp = PickupPointInfoModel.fromJson(Map<String, dynamic>.from(json['pickup_point']));
      legacyPp = pp.name;
    } else if (json['pickup_point'] is String) {
      legacyPp = json['pickup_point'];
    }

    // Sender & Receiver
    PersonContactModel? senderModel;
    if (json['sender'] is Map<String, dynamic>) {
      senderModel = PersonContactModel.fromJson(json['sender']);
    } else if (json['sender'] is Map) {
      senderModel = PersonContactModel.fromJson(Map<String, dynamic>.from(json['sender']));
    }

    PersonContactModel? receiverModel;
    if (json['receiver'] is Map<String, dynamic>) {
      receiverModel = PersonContactModel.fromJson(json['receiver']);
    } else if (json['receiver'] is Map) {
      receiverModel = PersonContactModel.fromJson(Map<String, dynamic>.from(json['receiver']));
    }

    // Shelf parsing
    ShelfInfoModel? shelfModel;
    if (json['shelf'] is Map) {
      shelfModel = ShelfInfoModel.fromJson(Map<String, dynamic>.from(json['shelf']));
    }

    // Couriers (supports both nested 'couriers' and Ops top-level 'delivery_courier')
    CouriersInfoModel? couriersModel;
    if (json['couriers'] is Map) {
      couriersModel = CouriersInfoModel.fromJson(Map<String, dynamic>.from(json['couriers']));
    }
    if (json['delivery_courier'] is Map) {
      final delivCourier = CourierDetailModel.fromJson(Map<String, dynamic>.from(json['delivery_courier']));
      couriersModel = CouriersInfoModel(
        pickupCourier: couriersModel?.pickupCourier,
        deliveryCourier: delivCourier,
      );
    }

    // Third-party carrier (3PL)
    CourierDetailModel? thirdPartyModel;
    if (json['third_party_partner'] is Map) {
      thirdPartyModel = CourierDetailModel.fromJson(Map<String, dynamic>.from(json['third_party_partner']));
    }
    final thirdPartyTracking = parseStringOrNull(json['third_party_tracking_number']);

    // Package specs
    PackageSpecsModel? packageSpecs;
    if (json['package'] is Map<String, dynamic>) {
      packageSpecs = PackageSpecsModel.fromJson(json['package']);
    } else if (json['package'] is Map) {
      packageSpecs = PackageSpecsModel.fromJson(Map<String, dynamic>.from(json['package']));
    }

    // Financials
    ShipmentFinancialsModel? fin;
    if (json['financials'] is Map) {
      final finMap = Map<String, dynamic>.from(json['financials']);
      if ((finMap['payment_method'] == null || finMap['payment_method'] == false) && json['payment_method'] is String) {
        finMap['payment_method'] = json['payment_method'];
      }
      fin = ShipmentFinancialsModel.fromJson(finMap);
    } else {
      fin = ShipmentFinancialsModel(
        shippingFee: parseDouble(json['shipping_fee']),
        codFee: parseDouble(json['cod_fee']),
        codAmount: parseDouble(json['cod_amount']),
        totalPrice: parseDouble(json['total_price']),
        paymentMethod: parseStringOrNull(json['payment_method']) ?? 'prepaid',
      );
    }

    // Handling alerts
    final alertsList = <HandlingAlertInfoModel>[];
    if (json['handling_alerts'] is List) {
      for (var a in json['handling_alerts']) {
        if (a is Map<String, dynamic>) {
          alertsList.add(HandlingAlertInfoModel.fromJson(a));
        } else if (a is Map) {
          alertsList.add(HandlingAlertInfoModel.fromJson(Map<String, dynamic>.from(a)));
        } else if (a != null && a != false) {
          alertsList.add(HandlingAlertInfoModel(id: 0, name: a.toString(), code: ''));
        }
      }
    }

    // Label
    LabelInfoModel? labelInfo;
    if (json['label'] is Map<String, dynamic>) {
      labelInfo = LabelInfoModel.fromJson(json['label']);
    } else if (json['label'] is Map) {
      labelInfo = LabelInfoModel.fromJson(Map<String, dynamic>.from(json['label']));
    }

    final shipmentId = json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0;
    final nameStr = parseString(json['name']);

    // Pickup proof & photo
    PickupProofModel? proof;
    if (json['pickup_proof'] is Map<String, dynamic>) {
      proof = PickupProofModel.fromJson(json['pickup_proof']);
    } else if (json['pickup_proof'] is Map) {
      proof = PickupProofModel.fromJson(Map<String, dynamic>.from(json['pickup_proof']));
    }

    final pickupPhotoUrl = parseStringOrNull(json['pickup_photo_url']);
    final pickupPhoto = parseStringOrNull(json['pickup_photo']);
    final hasPhoto = json['has_pickup_photo'] == true ||
        json['has_photo'] == true ||
        (proof?.hasPhoto ?? false) ||
        (pickupPhotoUrl != null && pickupPhotoUrl.toLowerCase() != 'false') ||
        (pickupPhoto != null && pickupPhoto.toLowerCase() != 'false');

    String? effectivePhotoUrl = proof?.photoUrl;
    if (effectivePhotoUrl == null || effectivePhotoUrl.isEmpty) {
      if (pickupPhotoUrl != null && pickupPhotoUrl.toLowerCase() != 'false') {
        effectivePhotoUrl = pickupPhotoUrl;
      } else if (pickupPhoto != null && pickupPhoto.toLowerCase() != 'false') {
        effectivePhotoUrl = pickupPhoto;
      } else if (hasPhoto) {
        if (isOps) {
          if (shipmentId > 0) {
            effectivePhotoUrl = '/api/v1/ops/shipments/$shipmentId/pickup-photo';
          } else if (tracking.isNotEmpty) {
            effectivePhotoUrl = '/api/v1/ops/shipments/$tracking/pickup-photo';
          } else if (nameStr.isNotEmpty) {
            effectivePhotoUrl = '/api/v1/ops/shipments/$nameStr/pickup-photo';
          }
        } else {
          final ref = nameStr.isNotEmpty
              ? nameStr
              : (tracking.isNotEmpty ? tracking : (shipmentId > 0 ? '$shipmentId' : ''));
          if (ref.isNotEmpty) {
            effectivePhotoUrl = '/api/v1/store/shipments/$ref/pickup-photo';
          }
        }
      }
    }

    if (proof == null && (hasPhoto || effectivePhotoUrl != null)) {
      String? courier;
      if (json['pickup_courier'] is String) {
        courier = json['pickup_courier'];
      } else if (json['pickup_courier'] is Map) {
        courier = parseStringOrNull(json['pickup_courier']['name']);
      }

      proof = PickupProofModel(
        hasPhoto: hasPhoto,
        photoUrl: effectivePhotoUrl,
        pickupDatetime: json['pickup_datetime'] is String ? json['pickup_datetime'] : null,
        pickupCourier: courier,
      );
    } else if (proof != null && (proof.photoUrl == null || proof.photoUrl!.isEmpty) && effectivePhotoUrl != null) {
      proof = PickupProofModel(
        hasPhoto: true,
        photoUrl: effectivePhotoUrl,
        pickupDatetime: proof.pickupDatetime,
        pickupCourier: proof.pickupCourier,
      );
    }

    final apiStateLabel = parseStringOrNull(json['state_label']);
    final apiStatusLabel = parseStringOrNull(json['status_label']);
    final apiCustomerState = parseStringOrNull(json['customer_state']);
    final apiCustomerStateLabel = parseStringOrNull(json['customer_state_label']);
    final resolvedStatusLabel = isOps
        ? (apiStateLabel ?? apiStatusLabel ?? apiCustomerStateLabel ?? _mapStatusLabel(state))
        : (apiStatusLabel ?? apiCustomerStateLabel ?? apiStateLabel ?? _mapStatusLabel(state));

    final isReturnFlag = json['is_return'] == true ||
        nameStr.toUpperCase().startsWith('RET-') ||
        tracking.toString().toUpperCase().startsWith('RET-');

    final merchantTracking = parseStringOrNull(json['merchant_tracking_number']);
    final hasMerchantTrackingFlag = json['has_merchant_tracking'] == true ||
        (merchantTracking != null && merchantTracking.isNotEmpty) ||
        (tracking.toString().isNotEmpty && tracking.toString() != nameStr);

    int? intlCompId;
    String? intlCompName;
    if (json['international_company'] is Map) {
      final compMap = Map<String, dynamic>.from(json['international_company']);
      intlCompId = compMap['id'] is int ? compMap['id'] : int.tryParse(compMap['id']?.toString() ?? '');
      intlCompName = parseStringOrNull(compMap['name']);
    }

    final internalStateStr = json['internal_state'] is String ? json['internal_state'] as String : null;
    final rawCanEdit = json['can_edit'];
    final canEditFlag = rawCanEdit is bool
        ? rawCanEdit
        : ((internalStateStr ?? state) == 'created' && !isReturnFlag);

    final delivProof = json['delivery_proof'] is Map
        ? DeliveryProofModel.fromJson(Map<String, dynamic>.from(json['delivery_proof']))
        : null;
    final hasDelivPhoto = json['has_delivery_photo'] == true || (delivProof?.hasPhoto ?? false);
    final delivCollection = json['delivery_collection'] is Map
        ? DeliveryCollectionModel.fromJson(Map<String, dynamic>.from(json['delivery_collection']))
        : null;
    final dmStr = json['delivery_method'] is String ? json['delivery_method'] as String : null;
    final codeReq = json['delivery_code_required'] is bool
        ? json['delivery_code_required'] as bool
        : (dmStr != 'third_party');

    return ShipmentModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: nameStr,
      trackingNumber: tracking,
      merchantTrackingNumber: merchantTracking,
      hasMerchantTracking: hasMerchantTrackingFlag,
      internationalCompanyId: intlCompId,
      internationalCompanyName: intlCompName,
      canEdit: canEditFlag,
      clientOrderRef: orderRef is String ? orderRef : null,
      status: state,
      statusLabel: resolvedStatusLabel,
      customerState: apiCustomerState,
      customerStateLabel: apiCustomerStateLabel,
      internalState: json['internal_state'] is String ? json['internal_state'] : null,
      deliveryMethod: json['delivery_method'] is String ? json['delivery_method'] : null,
      deliveryMethodLabel: parseStringOrNull(json['delivery_method_label']),
      isImport: json['is_import'] == true,
      isReturn: isReturnFlag,
      returnType: parseStringOrNull(json['return_type']),
      returnReason: parseStringOrNull(json['return_reason']),
      returnPickupMethod: parseStringOrNull(json['return_pickup_method']),
      originalShipmentId: json['original_shipment_id'] is int
          ? json['original_shipment_id']
          : int.tryParse(json['original_shipment_id']?.toString() ?? ''),
      originalShipmentName: parseStringOrNull(json['original_shipment_name']),
      isConsolidated: json['is_consolidated'] == true,
      consolidatedShipmentId: json['consolidated_shipment_id'] is int
          ? json['consolidated_shipment_id']
          : int.tryParse(json['consolidated_shipment_id']?.toString() ?? ''),
      consolidatedShipmentName: parseStringOrNull(json['consolidated_shipment_name']),
      consolidatedShipmentTracking: parseStringOrNull(json['consolidated_shipment_tracking']),
      childShipments: (json['child_shipments'] is List)
          ? (json['child_shipments'] as List)
              .whereType<Map>()
              .map((e) => ChildShipmentModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      createdAt: json['created_at'] is String ? json['created_at'] : null,
      originBranch: originB,
      destinationBranch: destB,
      currentBranch: json['current_branch'] is Map
          ? BranchInfoModel.fromJson(Map<String, dynamic>.from(json['current_branch']))
          : null,
      pickupPoint: pp,
      shelf: shelfModel,
      sender: senderModel,
      receiver: receiverModel,
      couriers: couriersModel,
      thirdPartyPartner: thirdPartyModel,
      thirdPartyTrackingNumber: thirdPartyTracking,
      package: packageSpecs,
      financials: fin,
      handlingAlerts: alertsList,
      notes: json['notes'] is String ? json['notes'] : null,
      label: labelInfo,
      hasPickupPhoto: hasPhoto,
      pickupProof: proof,
      deliveryCodeRequired: codeReq,
      deliveryCodeSent: json['delivery_code_sent'] == true,
      hasDeliveryPhoto: hasDelivPhoto,
      deliveryProof: delivProof,
      deliveryCollection: delivCollection,
      branchName: legacyBranch,
      pickupPointName: legacyPp,
      weight: parseDouble(json['weight'], packageSpecs?.weight ?? 1.0),
      piecesCount: parseInt(json['pieces_count'], packageSpecs?.piecesCount ?? 1),
      contentDescription: json['content_description'] is String ? json['content_description'] : packageSpecs?.contentDescription,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'tracking_number': trackingNumber,
    'merchant_tracking_number': merchantTrackingNumber,
    'has_merchant_tracking': hasMerchantTracking,
    'international_company': internationalCompanyId != null
        ? {'id': internationalCompanyId, 'name': internationalCompanyName ?? ''}
        : null,
    'can_edit': canEdit,
    'client_order_ref': clientOrderRef,
    'status': status,
    'status_label': statusLabel,
    'customer_state': customerState,
    'customer_state_label': customerStateLabel,
    'internal_state': internalState,
    'delivery_method': deliveryMethod,
    'delivery_method_label': deliveryMethodLabel,
    'is_import': isImport,
    'is_return': isReturn,
    'return_type': returnType,
    'return_reason': returnReason,
    'return_pickup_method': returnPickupMethod,
    'original_shipment_id': originalShipmentId,
    'original_shipment_name': originalShipmentName,
    'is_consolidated': isConsolidated,
    'created_at': createdAt,
    'origin_branch': originBranch?.toJson(),
    'destination_branch': destinationBranch?.toJson(),
    'current_branch': currentBranch?.toJson(),
    'pickup_point': pickupPoint?.toJson(),
    'shelf': shelf?.toJson(),
    'sender': sender?.toJson(),
    'receiver': receiver?.toJson(),
    'couriers': couriers?.toJson(),
    'third_party_partner': thirdPartyPartner?.toJson(),
    'third_party_tracking_number': thirdPartyTrackingNumber,
    'package': package?.toJson(),
    'financials': financials?.toJson(),
    'handling_alerts': handlingAlerts.map((a) => a.toJson()).toList(),
    'notes': notes,
    'label': label?.toJson(),
    'has_pickup_photo': hasPickupPhoto,
    'pickup_proof': pickupProof?.toJson(),
    'delivery_code_required': deliveryCodeRequired,
    'delivery_code_sent': deliveryCodeSent,
    'has_delivery_photo': hasDeliveryPhoto,
    'delivery_proof': deliveryProof?.toJson(),
    'delivery_collection': deliveryCollection?.toJson(),
    'weight': weight,
    'pieces_count': piecesCount,
    'content_description': contentDescription,
  };

  String get returnReasonLabel {
    switch (returnReason) {
      case 'damaged':
        return AppStrings.t('تالف / مكسور', 'Damaged');
      case 'wrong_item':
        return AppStrings.t('منتج خاطئ', 'Wrong Item');
      case 'wrong_size':
        return AppStrings.t('مقاس غير مناسب', 'Wrong Size');
      case 'no_longer_needed':
        return AppStrings.t('لم يعد مطلوباً', 'No Longer Needed');
      case 'customer_refused':
        return AppStrings.t('رفض العميل الاستلام', 'Customer Refused');
      case 'unreachable':
        return AppStrings.t('تعذر الوصول للعميل', 'Customer Unreachable');
      case 'other':
        return AppStrings.t('سبب آخر', 'Other');
      default:
        return returnReason ?? '';
    }
  }

  static String _mapStatusLabel(String state) {
    switch (state) {
      case 'created':
      case 'draft':
        return AppStrings.t('تم إنشاء الطلب', 'Order Created');
      case 'received':
        return AppStrings.t('تم استلام الطلب', 'Order Received');
      case 'warehouse':
      case 'received_branch':
      case 'warehouse_received':
        return AppStrings.t('في المستودع', 'In Warehouse');
      case 'in_transit':
        return AppStrings.t('في الطريق', 'In Transit');
      case 'ready_for_pickup':
        return AppStrings.t('جاهزة للاستلام', 'Ready for Pickup');
      case 'ready_for_consolidation':
        return AppStrings.t('جاهزة للتجميع', 'Ready for Consolidation');
      case 'consolidated':
        return AppStrings.t('تم التجميع', 'Consolidated');
      case 'delivered':
        return AppStrings.t('تم التسليم', 'Delivered');
      case 'cancelled':
        return AppStrings.t('ملغية', 'Cancelled');
      case 'returned':
        return AppStrings.t('مرتجعة', 'Returned');
      default:
        return state;
    }
  }
}

class ShelfInfoModel {
  final int? id;
  final String name;
  final String shelfNumber;
  final String code;

  ShelfInfoModel({this.id, required this.name, this.shelfNumber = '', this.code = ''});

  factory ShelfInfoModel.fromJson(Map<String, dynamic> json) {
    return ShelfInfoModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: parseString(json['name']),
      shelfNumber: parseString(json['shelf_number']),
      code: parseString(json['code']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'shelf_number': shelfNumber,
    'code': code,
  };
}

class BranchInfoModel {
  final int? id;
  final String name;
  final String code;

  BranchInfoModel({this.id, required this.name, this.code = ''});

  factory BranchInfoModel.fromJson(Map<String, dynamic> json) {
    return BranchInfoModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: parseString(json['name']),
      code: parseString(json['code']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'code': code,
  };
}

class PickupPointInfoModel {
  final int? id;
  final String name;
  final String code;
  final String? address;

  PickupPointInfoModel({this.id, required this.name, this.code = '', this.address});

  factory PickupPointInfoModel.fromJson(Map<String, dynamic> json) {
    return PickupPointInfoModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: parseString(json['name']),
      code: parseString(json['code']),
      address: json['address'] is String ? json['address'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'code': code,
    'address': address,
  };
}

class PersonContactModel {
  final String name;
  final String phone;
  final String? address;

  PersonContactModel({
    required this.name,
    required this.phone,
    this.address,
  });

  factory PersonContactModel.fromJson(Map<String, dynamic> json) {
    return PersonContactModel(
      name: parseString(json['name']),
      phone: parseString(json['phone']),
      address: json['address'] is String ? json['address'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'address': address,
      };
}

// Backward compatibility alias
typedef ReceiverModel = PersonContactModel;

class CourierDetailModel {
  final int? id;
  final String name;
  final String phone;

  CourierDetailModel({this.id, required this.name, this.phone = ''});

  factory CourierDetailModel.fromJson(Map<String, dynamic> json) {
    return CourierDetailModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: parseString(json['name']),
      phone: parseString(json['phone']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
  };
}

class CouriersInfoModel {
  final CourierDetailModel? pickupCourier;
  final CourierDetailModel? deliveryCourier;

  CouriersInfoModel({this.pickupCourier, this.deliveryCourier});

  factory CouriersInfoModel.fromJson(Map<String, dynamic> json) {
    return CouriersInfoModel(
      pickupCourier: json['pickup_courier'] is Map
          ? CourierDetailModel.fromJson(Map<String, dynamic>.from(json['pickup_courier']))
          : null,
      deliveryCourier: json['delivery_courier'] is Map
          ? CourierDetailModel.fromJson(Map<String, dynamic>.from(json['delivery_courier']))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'pickup_courier': pickupCourier?.toJson(),
    'delivery_courier': deliveryCourier?.toJson(),
  };
}

class PackageSpecsModel {
  final int? packageTypeId;
  final String packageTypeName;
  final int piecesCount;
  final double weight;
  final double volume;
  final double volumetricWeight;
  final String? contentDescription;

  PackageSpecsModel({
    this.packageTypeId,
    this.packageTypeName = '',
    this.piecesCount = 1,
    this.weight = 1.0,
    this.volume = 0.0,
    this.volumetricWeight = 0.0,
    this.contentDescription,
  });

  factory PackageSpecsModel.fromJson(Map<String, dynamic> json) {
    return PackageSpecsModel(
      packageTypeId: json['package_type_id'] is int
          ? json['package_type_id']
          : int.tryParse(json['package_type_id']?.toString() ?? ''),
      packageTypeName: parseString(json['package_type_name']),
      piecesCount: parseInt(json['pieces_count'], 1),
      weight: parseDouble(json['weight'], 1.0),
      volume: parseDouble(json['volume'], 0.0),
      volumetricWeight: parseDouble(json['volumetric_weight'], 0.0),
      contentDescription: parseStringOrNull(json['content_description']),
    );
  }

  Map<String, dynamic> toJson() => {
    'package_type_id': packageTypeId,
    'package_type_name': packageTypeName,
    'pieces_count': piecesCount,
    'weight': weight,
    'volume': volume,
    'volumetric_weight': volumetricWeight,
    'content_description': contentDescription,
  };
}

class HandlingAlertInfoModel {
  final int id;
  final String name;
  final String code;

  HandlingAlertInfoModel({required this.id, required this.name, required this.code});

  factory HandlingAlertInfoModel.fromJson(Map<String, dynamic> json) {
    return HandlingAlertInfoModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: parseString(json['name']),
      code: parseString(json['code']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'code': code,
  };
}

class LabelInfoModel {
  final String labelUrl;
  final String? labelPdfBase64;
  final String? contentType;

  LabelInfoModel({required this.labelUrl, this.labelPdfBase64, this.contentType});

  factory LabelInfoModel.fromJson(Map<String, dynamic> json) {
    return LabelInfoModel(
      labelUrl: parseString(json['label_url']),
      labelPdfBase64: json['label_pdf_base64'] is String ? json['label_pdf_base64'] : null,
      contentType: json['content_type'] is String ? json['content_type'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'label_url': labelUrl,
    'label_pdf_base64': labelPdfBase64,
    'content_type': contentType,
  };
}

class PickupProofModel {
  final bool hasPhoto;
  final String? photoUrl;
  final String? pickupDatetime;
  final String? pickupCourier;

  PickupProofModel({
    this.hasPhoto = false,
    this.photoUrl,
    this.pickupDatetime,
    this.pickupCourier,
  });

  factory PickupProofModel.fromJson(Map<String, dynamic> json) {
    final photo = parseStringOrNull(json['photo_url']) ??
        parseStringOrNull(json['photo']) ??
        parseStringOrNull(json['pickup_photo_url']);

    String? courier;
    if (json['pickup_courier'] is String) {
      courier = json['pickup_courier'];
    } else if (json['pickup_courier'] is Map) {
      courier = parseStringOrNull(json['pickup_courier']['name']);
    }

    return PickupProofModel(
      hasPhoto: json['has_photo'] == true ||
          (photo != null && photo.toLowerCase() != 'false'),
      photoUrl: photo,
      pickupDatetime: json['pickup_datetime'] is String ? json['pickup_datetime'] : null,
      pickupCourier: courier,
    );
  }

  Map<String, dynamic> toJson() => {
    'has_photo': hasPhoto,
    'photo_url': photoUrl,
    'pickup_datetime': pickupDatetime,
    'pickup_courier': pickupCourier,
  };
}

class DeliveryProofModel {
  final bool hasPhoto;
  final String? photoUrl;
  final String? deliveredAt;
  final String? deliveredBy;
  final bool codeVerified;

  DeliveryProofModel({
    this.hasPhoto = false,
    this.photoUrl,
    this.deliveredAt,
    this.deliveredBy,
    this.codeVerified = false,
  });

  factory DeliveryProofModel.fromJson(Map<String, dynamic> json) {
    final photo = parseStringOrNull(json['photo_url']);
    String? byName;
    if (json['delivered_by'] is String) {
      byName = json['delivered_by'];
    } else if (json['delivered_by'] is Map) {
      byName = parseStringOrNull(json['delivered_by']['name']);
    }
    return DeliveryProofModel(
      hasPhoto: json['has_photo'] == true || (photo != null && photo.isNotEmpty),
      photoUrl: photo,
      deliveredAt: parseStringOrNull(json['delivered_at']),
      deliveredBy: byName,
      codeVerified: json['code_verified'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'has_photo': hasPhoto,
    'photo_url': photoUrl,
    'delivered_at': deliveredAt,
    'delivered_by': deliveredBy,
    'code_verified': codeVerified,
  };
}

class DeliveryCollectionModel {
  final int? id;
  final String name;
  final String method; // 'cash' | 'bank_transfer'
  final double amount;
  final double goodsCodAmount;
  final double receiverFeeAmount;
  final String currency;
  final String state; // 'in_custody' | 'pending_verification' | 'verified' | 'settled'
  final String bankName;
  final String transferReference;
  final bool wasBankRejected;
  final String rejectionReason;
  final int resubmissionCount;
  final bool canResubmitReceipt;

  DeliveryCollectionModel({
    this.id,
    this.name = '',
    required this.method,
    required this.amount,
    this.goodsCodAmount = 0.0,
    this.receiverFeeAmount = 0.0,
    this.currency = 'SAR',
    required this.state,
    this.bankName = '',
    this.transferReference = '',
    this.wasBankRejected = false,
    this.rejectionReason = '',
    this.resubmissionCount = 0,
    this.canResubmitReceipt = false,
  });

  factory DeliveryCollectionModel.fromJson(Map<String, dynamic> json) {
    return DeliveryCollectionModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: parseString(json['name']),
      method: parseString(json['method'], 'cash'),
      amount: parseDouble(json['amount']),
      goodsCodAmount: parseDouble(json['goods_cod_amount']),
      receiverFeeAmount: parseDouble(json['receiver_fee_amount']),
      currency: parseString(json['currency'], 'SAR'),
      state: parseString(json['state'], 'in_custody'),
      bankName: parseString(json['bank_name']),
      transferReference: parseString(json['transfer_reference']),
      wasBankRejected: json['was_bank_rejected'] == true,
      rejectionReason: parseString(json['rejection_reason']),
      resubmissionCount: json['resubmission_count'] is int
          ? json['resubmission_count']
          : int.tryParse(json['resubmission_count']?.toString() ?? '') ?? 0,
      canResubmitReceipt: json['can_resubmit_receipt'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'method': method,
    'amount': amount,
    'goods_cod_amount': goodsCodAmount,
    'receiver_fee_amount': receiverFeeAmount,
    'currency': currency,
    'state': state,
    'bank_name': bankName,
    'transfer_reference': transferReference,
    'was_bank_rejected': wasBankRejected,
    'rejection_reason': rejectionReason,
    'resubmission_count': resubmissionCount,
    'can_resubmit_receipt': canResubmitReceipt,
  };
}

class ShipmentFinancialsModel {
  final double packageValue;
  final double shippingFee;
  final double codFee;
  final double codAmount;
  final double totalPrice;
  final String paymentMethod;
  final String shippingCostPayer;
  final String currency;

  ShipmentFinancialsModel({
    this.packageValue = 0.0,
    this.shippingFee = 0.0,
    this.codFee = 0.0,
    this.codAmount = 0.0,
    this.totalPrice = 0.0,
    this.paymentMethod = 'prepaid',
    this.shippingCostPayer = 'sender',
    this.currency = 'SAR',
  });

  factory ShipmentFinancialsModel.fromJson(Map<String, dynamic> json) {
    return ShipmentFinancialsModel(
      packageValue: parseDouble(json['package_value']),
      shippingFee: parseDouble(json['shipping_fee']),
      codFee: parseDouble(json['cod_fee']),
      codAmount: parseDouble(json['cod_amount']),
      totalPrice: parseDouble(json['total_price'], parseDouble(json['shipping_fee'])),
      paymentMethod: parseStringOrNull(json['payment_method']) ?? 'prepaid',
      shippingCostPayer: parseStringOrNull(json['shipping_cost_payer']) ?? 'sender',
      currency: parseStringOrNull(json['currency']) ?? 'SAR',
    );
  }

  Map<String, dynamic> toJson() => {
    'package_value': packageValue,
    'shipping_fee': shippingFee,
    'cod_fee': codFee,
    'cod_amount': codAmount,
    'total_price': totalPrice,
    'payment_method': paymentMethod,
    'shipping_cost_payer': shippingCostPayer,
    'currency': currency,
  };
}
