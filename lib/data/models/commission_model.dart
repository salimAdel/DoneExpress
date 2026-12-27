class CourierCommissionsSummary {
  final double pendingTotal;
  final int pendingCount;
  final double inSettlementTotal;
  final int inSettlementCount;
  final double settledTotal;
  final int settledCount;
  final double totalEarned;
  final double openCashCustodyTotal;
  final int openCashCustodyCount;

  const CourierCommissionsSummary({
    this.pendingTotal = 0.0,
    this.pendingCount = 0,
    this.inSettlementTotal = 0.0,
    this.inSettlementCount = 0,
    this.settledTotal = 0.0,
    this.settledCount = 0,
    this.totalEarned = 0.0,
    this.openCashCustodyTotal = 0.0,
    this.openCashCustodyCount = 0,
  });

  factory CourierCommissionsSummary.fromJson(dynamic raw) {
    if (raw is! Map) return const CourierCommissionsSummary();
    final json = Map<String, dynamic>.from(raw);
    double d(String key) => (json[key] as num?)?.toDouble() ?? double.tryParse(json[key]?.toString() ?? '') ?? 0.0;
    int i(String key) => (json[key] as num?)?.toInt() ?? int.tryParse(json[key]?.toString() ?? '') ?? 0;

    return CourierCommissionsSummary(
      pendingTotal: d('pending_total'),
      pendingCount: i('pending_count'),
      inSettlementTotal: d('in_settlement_total'),
      inSettlementCount: i('in_settlement_count'),
      settledTotal: d('settled_total'),
      settledCount: i('settled_count'),
      totalEarned: d('total_earned'),
      openCashCustodyTotal: d('open_cash_custody_total'),
      openCashCustodyCount: i('open_cash_custody_count'),
    );
  }
}

class CommissionLineModel {
  final int id;
  final String name;
  final int? shipmentId;
  final String shipmentName;
  final String trackingNumber;
  final String date;
  final String operationType;
  final String operationTypeLabel;
  final String deliveryMethod;
  final double amount;
  final String currency;
  final String state;
  final String stateLabel;
  final int? settlementId;
  final String settlementName;
  final String notes;

  const CommissionLineModel({
    required this.id,
    this.name = '',
    this.shipmentId,
    this.shipmentName = '',
    this.trackingNumber = '',
    this.date = '',
    this.operationType = '',
    this.operationTypeLabel = '',
    this.deliveryMethod = '',
    this.amount = 0.0,
    this.currency = 'SAR',
    this.state = 'pending',
    this.stateLabel = '',
    this.settlementId,
    this.settlementName = '',
    this.notes = '',
  });

  factory CommissionLineModel.fromJson(dynamic raw) {
    if (raw is! Map) return const CommissionLineModel(id: 0);
    final json = Map<String, dynamic>.from(raw);
    return CommissionLineModel(
      id: (json['id'] as num?)?.toInt() ?? int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      shipmentId: (json['shipment_id'] as num?)?.toInt() ?? int.tryParse(json['shipment_id']?.toString() ?? ''),
      shipmentName: json['shipment_name']?.toString() ?? '',
      trackingNumber: json['tracking_number']?.toString() ?? json['shipment_name']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      operationType: json['operation_type']?.toString() ?? '',
      operationTypeLabel: json['operation_type_label']?.toString() ?? json['operation_type']?.toString() ?? '',
      deliveryMethod: json['delivery_method']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? double.tryParse(json['amount']?.toString() ?? '') ?? 0.0,
      currency: json['currency']?.toString() ?? 'SAR',
      state: json['state']?.toString() ?? 'pending',
      stateLabel: json['state_label']?.toString() ?? json['state']?.toString() ?? '',
      settlementId: (json['settlement_id'] as num?)?.toInt() ?? int.tryParse(json['settlement_id']?.toString() ?? ''),
      settlementName: json['settlement_name']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
    );
  }
}

class CommissionSettlementModel {
  final int id;
  final String name;
  final String date;
  final double totalAmount;
  final int shipmentCount;
  final String state;
  final String paymentState;

  const CommissionSettlementModel({
    required this.id,
    this.name = '',
    this.date = '',
    this.totalAmount = 0.0,
    this.shipmentCount = 0,
    this.state = '',
    this.paymentState = '',
  });

  factory CommissionSettlementModel.fromJson(dynamic raw) {
    if (raw is! Map) return const CommissionSettlementModel(id: 0);
    final json = Map<String, dynamic>.from(raw);
    return CommissionSettlementModel(
      id: (json['id'] as num?)?.toInt() ?? int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? double.tryParse(json['total_amount']?.toString() ?? '') ?? 0.0,
      shipmentCount: (json['shipment_count'] as num?)?.toInt() ?? int.tryParse(json['shipment_count']?.toString() ?? '') ?? 0,
      state: json['state']?.toString() ?? '',
      paymentState: json['payment_state']?.toString() ?? '',
    );
  }
}

class CourierCommissionsResponse {
  final int partnerId;
  final String partnerName;
  final String courierPaymentType;
  final String currency;
  final CourierCommissionsSummary summary;
  final List<CommissionLineModel> lines;
  final List<CommissionSettlementModel> recentSettlements;

  const CourierCommissionsResponse({
    this.partnerId = 0,
    this.partnerName = '',
    this.courierPaymentType = 'commission',
    this.currency = 'SAR',
    this.summary = const CourierCommissionsSummary(),
    this.lines = const [],
    this.recentSettlements = const [],
  });

  factory CourierCommissionsResponse.fromJson(dynamic raw) {
    if (raw is! Map) return const CourierCommissionsResponse();
    final map = raw['data'] is Map ? Map<String, dynamic>.from(raw['data']) : Map<String, dynamic>.from(raw);
    final rawLines = map['lines'] is List ? map['lines'] as List : const [];
    final rawSettlements = map['recent_settlements'] is List ? map['recent_settlements'] as List : const [];

    return CourierCommissionsResponse(
      partnerId: (map['partner_id'] as num?)?.toInt() ?? int.tryParse(map['partner_id']?.toString() ?? '') ?? 0,
      partnerName: map['partner_name']?.toString() ?? '',
      courierPaymentType: map['courier_payment_type']?.toString() ?? 'commission',
      currency: map['currency']?.toString() ?? 'SAR',
      summary: CourierCommissionsSummary.fromJson(map['summary']),
      lines: rawLines.map(CommissionLineModel.fromJson).toList(),
      recentSettlements: rawSettlements.map(CommissionSettlementModel.fromJson).toList(),
    );
  }
}
