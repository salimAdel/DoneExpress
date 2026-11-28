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

  bool get isDraft => state == 'draft';
  bool get isLoaded => state == 'loaded';
  bool get isInTransit => state == 'in_transit';
  bool get isArrived => state == 'arrived';
  bool get isClosed => state == 'closed';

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
      name: json['name'] ?? '',
      state: json['state'] ?? 'draft',
      stateLabel: json['state_label'] ?? _mapStateLabel(json['state'] ?? 'draft'),
      originBranchId: originBranch['id'] is int ? originBranch['id'] : int.tryParse(originBranch['id']?.toString() ?? '') ?? 0,
      originBranchName: originBranch['name'] ?? '',
      originBranchCode: originBranch['code'] ?? '',
      destinationBranchId: destBranch['id'] is int ? destBranch['id'] : int.tryParse(destBranch['id']?.toString() ?? '') ?? 0,
      destinationBranchName: destBranch['name'] ?? '',
      destinationBranchCode: destBranch['code'] ?? '',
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

  static String _mapStateLabel(String state) {
    switch (state) {
      case 'draft':
        return 'قيد التحميل والإنشاء';
      case 'loaded':
        return 'تم التحميل / جاهزة للانطلاق';
      case 'in_transit':
        return 'في الطريق إلى الفرع الوجهة';
      case 'arrived':
        return 'وصلت إلى الفرع الوجهة / قيد التفكيك';
      case 'closed':
        return 'مغلقة ومكتملة';
      case 'cancelled':
        return 'ملغية';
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
  final String receiverName;
  final String receiverPhone;
  final String destinationBranch;
  final double weight;
  final int piecesCount;
  final String lineState;
  final bool receivedConfirmed;
  final String? loadedAt;
  final String? unloadedAt;

  TripLineModel({
    required this.lineId,
    required this.shipmentId,
    required this.trackingNumber,
    required this.name,
    this.receiverName = '',
    this.receiverPhone = '',
    this.destinationBranch = '',
    this.weight = 0.0,
    this.piecesCount = 1,
    this.lineState = 'loaded',
    this.receivedConfirmed = false,
    this.loadedAt,
    this.unloadedAt,
  });

  bool get isUnloaded => receivedConfirmed || lineState == 'unloaded';

  factory TripLineModel.fromJson(Map<String, dynamic> json) {
    return TripLineModel(
      lineId: json['line_id'] is int ? json['line_id'] : int.tryParse(json['line_id']?.toString() ?? '') ?? 0,
      shipmentId: json['shipment_id'] is int ? json['shipment_id'] : int.tryParse(json['shipment_id']?.toString() ?? '') ?? 0,
      trackingNumber: json['tracking_number'] ?? json['name'] ?? '',
      name: json['name'] ?? '',
      receiverName: json['receiver_name'] ?? '',
      receiverPhone: json['receiver_phone'] ?? '',
      destinationBranch: json['destination_branch'] ?? '',
      weight: parseDouble(json['weight'], 0.0),
      piecesCount: parseInt(json['pieces_count'], 1),
      lineState: json['line_state'] ?? 'loaded',
      receivedConfirmed: json['received_confirmed'] == true,
      loadedAt: json['loaded_at'],
      unloadedAt: json['unloaded_at'],
    );
  }
}

