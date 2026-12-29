import 'safe_parser.dart';

class TripModel {
  final int id;
  final String name;
  final String state;
  final String stateLabel;
  final int originBranchId;
  final String originBranchName;
  final String originBranchCode;
  final int destinationBranchId;
  final String destinationBranchName;
  final String destinationBranchCode;
  final int shipmentCount;
  final int totalPieces;
  final int receivedCount;
  final int remainingCount;
  final String? departureDatetime;
  final String? arrivalDatetime;
  final String? closedDatetime;
  final String? responsibleUserName;
  final String? notes;
  final List<TripLineModel> lines;

  TripModel({
    required this.id,
    required this.name,
    required this.state,
    required this.stateLabel,
    required this.originBranchId,
    required this.originBranchName,
    this.originBranchCode = '',
    required this.destinationBranchId,
    required this.destinationBranchName,
    this.destinationBranchCode = '',
    this.shipmentCount = 0,
    this.totalPieces = 0,
    this.receivedCount = 0,
    this.remainingCount = 0,
    this.departureDatetime,
    this.arrivalDatetime,
    this.closedDatetime,
    this.responsibleUserName,
    this.notes,
    this.lines = const [],
  });

  String get _normalizedState => state.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  bool get isDraft => _normalizedState == 'draft';
  bool get isLoaded => _normalizedState == 'loaded' || _normalizedState == 'ready';
  bool get isInTransit => _normalizedState == 'in_transit' || _normalizedState == 'departed';
  bool get isArrived => _normalizedState == 'arrived';
  bool get isClosed => _normalizedState == 'closed';

  factory TripModel.fromJson(Map<String, dynamic> json) {
    final originBranch = json['origin_branch'] is Map<String, dynamic>
        ? json['origin_branch']
        : <String, dynamic>{};
    final destBranch = json['destination_branch'] is Map<String, dynamic>
        ? json['destination_branch']
        : <String, dynamic>{};
    final respUser = json['responsible_user'] is Map<String, dynamic>
        ? json['responsible_user']
        : <String, dynamic>{};

    final linesList = <TripLineModel>[];
    if (json['lines'] is List) {
      for (final line in json['lines']) {
        if (line is Map<String, dynamic>) {
          linesList.add(TripLineModel.fromJson(line));
        }
      }
    }

    return TripModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: parseString(json['name']),
      state: parseString(json['state'], 'draft'),
      stateLabel: parseStringOrNull(json['state_label']) ?? _mapStateLabel(parseString(json['state'], 'draft')),
      originBranchId: originBranch['id'] is int ? originBranch['id'] : int.tryParse(originBranch['id']?.toString() ?? '') ?? 0,
      originBranchName: parseString(originBranch['name']),
      originBranchCode: parseString(originBranch['code']),
      destinationBranchId: destBranch['id'] is int ? destBranch['id'] : int.tryParse(destBranch['id']?.toString() ?? '') ?? 0,
      destinationBranchName: parseString(destBranch['name']),
      destinationBranchCode: parseString(destBranch['code']),
      shipmentCount: parseInt(json['shipment_count'], linesList.length),
      totalPieces: parseInt(json['total_pieces'], 0),
      receivedCount: parseInt(json['received_count'], 0),
      remainingCount: parseInt(json['remaining_count'], 0),
      departureDatetime: json['departure_datetime'] is String ? json['departure_datetime'] : null,
      arrivalDatetime: json['arrival_datetime'] is String ? json['arrival_datetime'] : null,
      closedDatetime: json['closed_datetime'] is String ? json['closed_datetime'] : null,
      responsibleUserName: respUser['name'] is String ? respUser['name'] : (json['responsible_user'] is String ? json['responsible_user'] : null),
      notes: json['notes'] is String ? json['notes'] : null,
      lines: linesList,
    );
  }

  String localizedStateLabel(bool isArabic) {
    if (stateLabel.isNotEmpty && stateLabel != state) {
      return stateLabel;
    }
    if (!isArabic) return stateLabel.isNotEmpty ? stateLabel : state;
    return _mapStateLabel(_normalizedState);
  }

  static String _mapStateLabel(String state) {
    switch (state) {
      case 'draft':
        return 'مسودة';
      case 'loaded':
      case 'ready':
        return 'جاهزة للمغادرة';
      case 'in_transit':
      case 'departed':
        return 'قيد النقل';
      case 'arrived':
        return 'وصلت للفرع';
      case 'closed':
        return 'مغلقة';
      case 'cancelled':
        return 'ملغاة';
      default:
        return state;
    }
  }
}

class TripLineModel {
  final int lineId;
  final int shipmentId;
  final String trackingNumber;
  final String name;
  final String merchantTrackingNumber;
  final String receiverName;
  final String receiverPhone;
  final String destinationBranch;
  final double weight;
  final int piecesCount;
  final String lineState;
  final bool receivedConfirmed;
  final bool isReturn;
  final String? loadedAt;
  final String? unloadedAt;

  TripLineModel({
    required this.lineId,
    required this.shipmentId,
    required this.trackingNumber,
    required this.name,
    this.merchantTrackingNumber = '',
    this.receiverName = '',
    this.receiverPhone = '',
    this.destinationBranch = '',
    this.weight = 0.0,
    this.piecesCount = 1,
    this.lineState = 'loaded',
    this.receivedConfirmed = false,
    this.isReturn = false,
    this.loadedAt,
    this.unloadedAt,
  });

  bool get isUnloaded => receivedConfirmed || lineState == 'unloaded';
  String get displayWaybill => name.trim().isNotEmpty ? name.trim() : trackingNumber.trim();
  String? get externalTrackingNumber {
    final m = merchantTrackingNumber.trim();
    if (m.isNotEmpty && m != displayWaybill) return m;
    final t = trackingNumber.trim();
    if (t.isNotEmpty && t != displayWaybill) return t;
    return null;
  }

  factory TripLineModel.fromJson(Map<String, dynamic> json) {
    final nameStr = parseString(json['name']);
    final trackingStr = parseStringOrNull(json['tracking_number']) ?? nameStr;
    final merchantStr = parseString(json['merchant_tracking_number']);
    final isRet = json['is_return'] == true ||
        nameStr.toUpperCase().startsWith('RET-') ||
        trackingStr.toUpperCase().startsWith('RET-');
    return TripLineModel(
      lineId: json['line_id'] is int ? json['line_id'] : int.tryParse(json['line_id']?.toString() ?? '') ?? 0,
      shipmentId: json['shipment_id'] is int ? json['shipment_id'] : int.tryParse(json['shipment_id']?.toString() ?? '') ?? 0,
      trackingNumber: trackingStr,
      name: nameStr,
      merchantTrackingNumber: merchantStr,
      receiverName: parseString(json['receiver_name']),
      receiverPhone: parseString(json['receiver_phone']),
      destinationBranch: parseString(json['destination_branch']),
      weight: parseDouble(json['weight'], 0.0),
      piecesCount: parseInt(json['pieces_count'], 1),
      lineState: parseString(json['line_state'], 'loaded'),
      receivedConfirmed: json['received_confirmed'] == true,
      isReturn: isRet,
      loadedAt: parseStringOrNull(json['loaded_at']),
      unloadedAt: parseStringOrNull(json['unloaded_at']),
    );
  }
}

