import 'shipment_model.dart';
import 'safe_parser.dart';

class DashboardSummaryModel {
  final DashboardMetricsModel metrics;
  final List<ShipmentModel> recentShipments;

  DashboardSummaryModel({
    required this.metrics,
    required this.recentShipments,
  });

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    return DashboardSummaryModel(
      metrics: json['metrics'] != null
          ? DashboardMetricsModel.fromJson(json['metrics'])
          : DashboardMetricsModel(),
      recentShipments: (json['recent_shipments'] as List<dynamic>? ?? [])
          .map((item) => ShipmentModel.fromJson(item))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'metrics': metrics.toJson(),
    'recent_shipments': recentShipments.map((s) => s.toJson()).toList(),
  };
}

class DashboardMetricsModel {
  final int totalShipments;
  final int draftShipments;
  final int inTransitShipments;
  final int deliveredShipments;
  final int returnedShipments;
  final double totalCodCollected;
  final double totalCodPending;

  DashboardMetricsModel({
    this.totalShipments = 0,
    this.draftShipments = 0,
    this.inTransitShipments = 0,
    this.deliveredShipments = 0,
    this.returnedShipments = 0,
    this.totalCodCollected = 0.0,
    this.totalCodPending = 0.0,
  });

  factory DashboardMetricsModel.fromJson(Map<String, dynamic> json) {
    return DashboardMetricsModel(
      totalShipments: json['total_shipments'] ?? 0,
      draftShipments: json['draft_shipments'] ?? 0,
      inTransitShipments: json['in_transit_shipments'] ?? 0,
      deliveredShipments: json['delivered_shipments'] ?? 0,
      returnedShipments: json['returned_shipments'] ?? 0,
      totalCodCollected: parseDouble(json['total_cod_collected']),
      totalCodPending: parseDouble(json['total_cod_pending']),
    );
  }

  Map<String, dynamic> toJson() => {
    'total_shipments': totalShipments,
    'draft_shipments': draftShipments,
    'in_transit_shipments': inTransitShipments,
    'delivered_shipments': deliveredShipments,
    'returned_shipments': returnedShipments,
    'total_cod_collected': totalCodCollected,
    'total_cod_pending': totalCodPending,
  };
}

