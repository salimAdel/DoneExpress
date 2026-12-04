import 'safe_parser.dart';

class ChildShipmentModel {
  final int id;
  final String name;
  final String trackingNumber;
  final String state;

  ChildShipmentModel({
    required this.id,
    required this.name,
    required this.trackingNumber,
    required this.state,
  });

  factory ChildShipmentModel.fromJson(Map<String, dynamic> json) {
    return ChildShipmentModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      trackingNumber: json['tracking_number']?.toString() ?? json['name']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
    );
  }
}

class ShipmentModel {
  final int id;
  final String name;
  final String trackingNumber;
  final String? clientOrderRef;
  final String status;
  final String statusLabel;
  final String? internalState;
  final String? deliveryMethod;
  final String? deliveryMethodLabel;
  final bool isImport;
  final bool isConsolidated;
  final int? consolidatedShipmentId;
  final List<ChildShipmentModel> childShipments;
  final String? createdAt;

  final BranchInfoModel? originBranch;
  final BranchInfoModel? destinationBranch;
  final PickupPointInfoModel? pickupPoint;
  final PersonContactModel? sender;
  final PersonContactModel? receiver;
  final CouriersInfoModel? couriers;
  final PackageSpecsModel? package;
  final ShipmentFinancialsModel? financials;
  final List<HandlingAlertInfoModel> handlingAlerts;
  final String? notes;
  final LabelInfoModel? label;
  final bool hasPickupPhoto;
  final PickupProofModel? pickupProof;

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
    this.clientOrderRef,
    required this.status,
    required this.statusLabel,
    this.internalState,
    this.deliveryMethod,
    this.deliveryMethodLabel,
    this.isImport = false,
    this.isConsolidated = false,
    this.consolidatedShipmentId,
    this.childShipments = const [],
    this.createdAt,
    this.originBranch,
    this.destinationBranch,
    this.pickupPoint,
    this.sender,
    this.receiver,
    this.couriers,
    this.package,
    this.financials,
    this.handlingAlerts = const [],
    this.notes,
    this.label,
    this.hasPickupPhoto = false,
    this.pickupProof,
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
  String? get branchName => destinationBranch?.name ?? _legacyBranchName;
  String? get pickupPointName => pickupPoint?.name ?? _legacyPickupPointName;
  double get weight => package?.weight ?? _legacyWeight;
  int get piecesCount => package?.piecesCount ?? _legacyPiecesCount;
  String? get contentDescription => package?.contentDescription ?? _legacyContentDescription;

  factory ShipmentModel.fromJson(Map<String, dynamic> json) {
    final state = json['status'] ?? json['state'] ?? 'created';
    final tracking = json['tracking_number'] ?? json['name'] ?? '';
    final orderRef = json['order_ref'] ?? json['client_order_ref'];

    // Branch parsing
    BranchInfoModel? originB;
    if (json['origin_branch'] is Map<String, dynamic>) {
      originB = BranchInfoModel.fromJson(json['origin_branch']);
    }

    BranchInfoModel? destB;
    String? legacyBranch;
    if (json['destination_branch'] is Map<String, dynamic>) {
      destB = BranchInfoModel.fromJson(json['destination_branch']);
      legacyBranch = destB.name;
    } else if (json['destination_branch'] != null) {
      legacyBranch = json['destination_branch'].toString();
    } else if (json['destination_branch_name'] != null) {
      legacyBranch = json['destination_branch_name'].toString();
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

    // Couriers
    CouriersInfoModel? couriersModel;
    if (json['couriers'] is Map<String, dynamic>) {
      couriersModel = CouriersInfoModel.fromJson(json['couriers']);
    } else if (json['couriers'] is Map) {
      couriersModel = CouriersInfoModel.fromJson(Map<String, dynamic>.from(json['couriers']));
    }

    // Package specs
    PackageSpecsModel? packageSpecs;
    if (json['package'] is Map<String, dynamic>) {
      packageSpecs = PackageSpecsModel.fromJson(json['package']);
    } else if (json['package'] is Map) {
      packageSpecs = PackageSpecsModel.fromJson(Map<String, dynamic>.from(json['package']));
    }

    // Financials
    ShipmentFinancialsModel? fin;
    if (json['financials'] is Map<String, dynamic>) {
      fin = ShipmentFinancialsModel.fromJson(json['financials']);
    } else if (json['financials'] is Map) {
      fin = ShipmentFinancialsModel.fromJson(Map<String, dynamic>.from(json['financials']));
    } else {
      fin = ShipmentFinancialsModel(
        shippingFee: parseDouble(json['shipping_fee']),
        codAmount: parseDouble(json['cod_amount']),
        totalPrice: parseDouble(json['total_price']),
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
    final nameStr = json['name']?.toString() ?? '';

    // Pickup proof & photo
    PickupProofModel? proof;
    if (json['pickup_proof'] is Map<String, dynamic>) {
      proof = PickupProofModel.fromJson(json['pickup_proof']);
    } else if (json['pickup_proof'] is Map) {
      proof = PickupProofModel.fromJson(Map<String, dynamic>.from(json['pickup_proof']));
    }

    final hasPhoto = json['has_pickup_photo'] == true ||
        json['has_photo'] == true ||
        (proof?.hasPhoto ?? false) ||
        (json['pickup_photo_url'] != null && json['pickup_photo_url'].toString().isNotEmpty) ||
        (json['pickup_photo'] != null && json['pickup_photo'].toString().isNotEmpty);

    String? effectivePhotoUrl = proof?.photoUrl;
    if (effectivePhotoUrl == null || effectivePhotoUrl.isEmpty) {
      if (json['pickup_photo_url'] is String && (json['pickup_photo_url'] as String).isNotEmpty) {
        effectivePhotoUrl = json['pickup_photo_url'];
      } else if (json['pickup_photo'] is String && (json['pickup_photo'] as String).isNotEmpty) {
        effectivePhotoUrl = json['pickup_photo'];
      } else if (hasPhoto) {
        if (shipmentId > 0) {
          effectivePhotoUrl = '/api/v1/ops/shipments/$shipmentId/pickup-photo';
        } else if (tracking.isNotEmpty) {
          effectivePhotoUrl = '/api/v1/ops/shipments/$tracking/pickup-photo';
        } else if (nameStr.isNotEmpty) {
          effectivePhotoUrl = '/api/v1/ops/shipments/$nameStr/pickup-photo';
        }
      }
    }

    if (proof == null && (hasPhoto || effectivePhotoUrl != null)) {
      String? courier;
      if (json['pickup_courier'] is String) {
        courier = json['pickup_courier'];
      } else if (json['pickup_courier'] is Map) {
        courier = json['pickup_courier']['name']?.toString();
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

    return ShipmentModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      trackingNumber: tracking,
      clientOrderRef: orderRef is String ? orderRef : null,
      status: state,
      statusLabel: json['status_label']?.toString() ?? _mapStatusLabel(state),
      internalState: json['internal_state'] is String ? json['internal_state'] : null,
      deliveryMethod: json['delivery_method'] is String ? json['delivery_method'] : null,
      deliveryMethodLabel: json['delivery_method_label'] is String ? json['delivery_method_label'] : null,
      isImport: json['is_import'] == true,
      isConsolidated: json['is_consolidated'] == true,
      consolidatedShipmentId: json['consolidated_shipment_id'] is int
          ? json['consolidated_shipment_id']
          : int.tryParse(json['consolidated_shipment_id']?.toString() ?? ''),
      childShipments: (json['child_shipments'] is List)
          ? (json['child_shipments'] as List)
              .whereType<Map>()
              .map((e) => ChildShipmentModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      createdAt: json['created_at'] is String ? json['created_at'] : null,
      originBranch: originB,
      destinationBranch: destB,
      pickupPoint: pp,
      sender: senderModel,
      receiver: receiverModel,
      couriers: couriersModel,
      package: packageSpecs,
      financials: fin,
      handlingAlerts: alertsList,
      notes: json['notes'] is String ? json['notes'] : null,
      label: labelInfo,
      hasPickupPhoto: hasPhoto,
      pickupProof: proof,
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
    'client_order_ref': clientOrderRef,
    'status': status,
    'status_label': statusLabel,
    'internal_state': internalState,
    'delivery_method': deliveryMethod,
    'delivery_method_label': deliveryMethodLabel,
    'is_import': isImport,
    'is_consolidated': isConsolidated,
    'created_at': createdAt,
    'origin_branch': originBranch?.toJson(),
    'destination_branch': destinationBranch?.toJson(),
    'pickup_point': pickupPoint?.toJson(),
    'sender': sender?.toJson(),
    'receiver': receiver?.toJson(),
    'couriers': couriers?.toJson(),
    'package': package?.toJson(),
    'financials': financials?.toJson(),
    'handling_alerts': handlingAlerts.map((a) => a.toJson()).toList(),
    'notes': notes,
    'label': label?.toJson(),
    'has_pickup_photo': hasPickupPhoto,
    'pickup_proof': pickupProof?.toJson(),
    'weight': weight,
    'pieces_count': piecesCount,
    'content_description': contentDescription,
  };

  static String _mapStatusLabel(String state) {
    switch (state) {
      case 'created':
      case 'draft':
        return 'قيد المعالجة';
      case 'received_branch':
      case 'warehouse_received':
        return 'تم استلام الشحنة في الفرع';
      case 'in_transit':
        return 'في الطريق';
      case 'ready_for_pickup':
        return 'جاهزة للاستلام';
      case 'delivered':
        return 'تم التسليم بنجاح';
      case 'cancelled':
        return 'ملغية';
      case 'returned':
        return 'مرتجعة';
      default:
        return state;
    }
  }
}

class BranchInfoModel {
  final int? id;
  final String name;
  final String code;

  BranchInfoModel({this.id, required this.name, this.code = ''});

  factory BranchInfoModel.fromJson(Map<String, dynamic> json) {
    return BranchInfoModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: json['name'] ?? '',
      code: json['code'] ?? '',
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
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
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
      name: json['name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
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
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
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
      pickupCourier: json['pickup_courier'] is Map<String, dynamic>
          ? CourierDetailModel.fromJson(json['pickup_courier'])
          : null,
      deliveryCourier: json['delivery_courier'] is Map<String, dynamic>
          ? CourierDetailModel.fromJson(json['delivery_courier'])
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
      packageTypeName: json['package_type_name'] ?? '',
      piecesCount: parseInt(json['pieces_count'], 1),
      weight: parseDouble(json['weight'], 1.0),
      volume: parseDouble(json['volume'], 0.0),
      volumetricWeight: parseDouble(json['volumetric_weight'], 0.0),
      contentDescription: json['content_description'],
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
      name: json['name'] ?? '',
      code: json['code'] ?? '',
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
      labelUrl: json['label_url']?.toString() ?? '',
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
    final photo = json['photo_url'] is String
        ? json['photo_url']
        : (json['photo'] is String
            ? json['photo']
            : (json['pickup_photo_url'] is String ? json['pickup_photo_url'] : null));

    String? courier;
    if (json['pickup_courier'] is String) {
      courier = json['pickup_courier'];
    } else if (json['pickup_courier'] is Map) {
      courier = json['pickup_courier']['name']?.toString();
    }

    return PickupProofModel(
      hasPhoto: json['has_photo'] == true || (photo != null && (photo as String).isNotEmpty),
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

class ShipmentFinancialsModel {
  final double packageValue;
  final double shippingFee;
  final double codAmount;
  final double totalPrice;
  final String paymentMethod;
  final String shippingCostPayer;
  final String currency;

  ShipmentFinancialsModel({
    this.packageValue = 0.0,
    this.shippingFee = 0.0,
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
      codAmount: parseDouble(json['cod_amount']),
      totalPrice: parseDouble(json['total_price'], parseDouble(json['shipping_fee'])),
      paymentMethod: json['payment_method'] ?? 'prepaid',
      shippingCostPayer: json['shipping_cost_payer'] ?? 'sender',
      currency: json['currency'] ?? 'SAR',
    );
  }

  Map<String, dynamic> toJson() => {
    'package_value': packageValue,
    'shipping_fee': shippingFee,
    'cod_amount': codAmount,
    'total_price': totalPrice,
    'payment_method': paymentMethod,
    'shipping_cost_payer': shippingCostPayer,
    'currency': currency,
  };
}
