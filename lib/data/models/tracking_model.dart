class TrackingTimelineModel {
  final String trackingNumber;
  final String currentState;
  final String currentStateLabel;
  final String originBranch;
  final String destinationBranch;
  final String? pickupPoint;
  final List<TrackingEventModel> events;

  TrackingTimelineModel({
    required this.trackingNumber,
    required this.currentState,
    required this.currentStateLabel,
    required this.originBranch,
    required this.destinationBranch,
    this.pickupPoint,
    required this.events,
  });

  String get status => currentState;
  String get statusLabel => currentStateLabel;

  String localizedStatusLabel(bool isArabic) {
    if (!isArabic) return currentStateLabel.isNotEmpty ? currentStateLabel : currentState;
    return _mapShipmentStateAr(currentState, fallback: currentStateLabel);
  }

  factory TrackingTimelineModel.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return TrackingTimelineModel(
        trackingNumber: '',
        currentState: '',
        currentStateLabel: '',
        originBranch: '',
        destinationBranch: '',
        events: [],
      );
    }
    final json = Map<String, dynamic>.from(rawJson);

    final eventsRaw = json['events'] ?? json['tracking_events'];
    final eventsList = <TrackingEventModel>[];
    if (eventsRaw is List) {
      for (var item in eventsRaw) {
        if (item is Map) {
          eventsList.add(TrackingEventModel.fromJson(item));
        }
      }
    }

    String extractName(dynamic val) {
      if (val is Map) return (val['name'] ?? '').toString();
      return (val ?? '').toString();
    }

    return TrackingTimelineModel(
      trackingNumber: (json['tracking_number'] ?? json['name'] ?? '').toString(),
      currentState: (json['current_status'] ?? json['current_state'] ?? json['status'] ?? json['state'] ?? '').toString(),
      currentStateLabel: (json['current_status_label'] ?? json['current_state_label'] ?? json['status_label'] ?? json['state_label'] ?? '').toString(),
      originBranch: extractName(json['origin_branch']),
      destinationBranch: extractName(json['destination_branch']),
      pickupPoint: json['pickup_point'] != null ? extractName(json['pickup_point']) : null,
      events: eventsList,
    );
  }
}

class TrackingEventModel {
  final String state;
  final String label;
  final String? branchName;
  final String date;
  final String? notes;
  final String? eventType;
  final String? eventTypeLabel;
  final String? location;

  TrackingEventModel({
    required this.state,
    required this.label,
    this.branchName,
    required this.date,
    this.notes,
    this.eventType,
    this.eventTypeLabel,
    this.location,
  });

  String get status => state;
  String get statusLabel => label.isNotEmpty ? label : (state.isNotEmpty ? state : 'تحديث مسار');
  String get timestamp => date;

  factory TrackingEventModel.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return TrackingEventModel(state: '', label: '', date: '');
    }
    final json = Map<String, dynamic>.from(rawJson);

    final st = (json['status'] ?? json['state'] ?? json['new_state'] ?? json['customer_state'] ?? json['event_type'] ?? '').toString();
    final lb = (json['status_label'] ?? json['label'] ?? json['state_label'] ?? json['event_type_label'] ?? _mapShipmentStateAr(st, fallback: st)).toString();
    final dt = (json['timestamp'] ?? json['date'] ?? json['event_datetime'] ?? '').toString();
    final loc = (json['location'] ?? json['branch_name'] ?? json['branch'] ?? '').toString();
    final n = json['notes'] is String ? json['notes'] : (json['description'] is String ? json['description'] : null);

    return TrackingEventModel(
      state: st,
      label: lb,
      branchName: loc.isNotEmpty ? loc : null,
      location: loc.isNotEmpty ? loc : null,
      date: dt,
      notes: n,
      eventType: json['event_type']?.toString(),
      eventTypeLabel: json['event_type_label']?.toString(),
    );
  }
}

String _mapShipmentStateAr(String rawState, {String fallback = ''}) {
  switch (rawState.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_')) {
    case 'created':
    case 'draft':
    case 'order_created':
      return 'تم إنشاء الطلب';
    case 'received':
    case 'received_branch':
    case 'warehouse':
    case 'warehouse_received':
      return 'تم الاستلام في المستودع';
    case 'in_transit':
    case 'departed':
      return 'قيد النقل';
    case 'arrived':
      return 'وصلت للفرع';
    case 'ready_for_pickup':
      return 'جاهزة للاستلام';
    case 'ready_for_consolidation':
      return 'جاهزة للتجميع';
    case 'delivered':
      return 'تم التسليم';
    case 'cancelled':
      return 'ملغاة';
    case 'returned':
      return 'مرتجعة';
    case 'consolidated':
      return 'تم التجميع';
    default:
      return fallback.isNotEmpty ? fallback : rawState;
  }
}

