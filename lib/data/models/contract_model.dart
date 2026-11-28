import 'safe_parser.dart';

class StoreContractModel {
  final int id;
  final String title;
  final String reference;
  final String status;
  final String dateStart;
  final String dateEnd;
  final List<ContractRuleModel> pricingRules;

  StoreContractModel({
    required this.id,
    required this.title,
    required this.reference,
    required this.status,
    required this.dateStart,
    required this.dateEnd,
    required this.pricingRules,
  });

  factory StoreContractModel.fromJson(Map<String, dynamic> json) {
    List<dynamic> rawRules = [];
    if (json['pricing_rules'] is List) {
      rawRules = json['pricing_rules'];
    } else if (json['pricing_terms'] is Map && json['pricing_terms']['rules'] is List) {
      rawRules = json['pricing_terms']['rules'];
    }

    return StoreContractModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: json['title'] is String ? json['title'] : 'عقد شحن تجاري',
      reference: (json['contract_reference'] ?? json['reference'])?.toString() ?? '',
      status: json['status']?.toString() ?? 'Running',
      dateStart: (json['start_date'] ?? json['date_start'])?.toString() ?? '',
      dateEnd: (json['end_date'] ?? json['date_end'])?.toString() ?? '',
      pricingRules: rawRules
          .whereType<Map>()
          .map((item) => ContractRuleModel.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }
}

class ContractRuleModel {
  final String destinationBranch;
  final String packageType;
  final double basePrice;
  final double extraKgPrice;
  final int estimatedDays;

  ContractRuleModel({
    required this.destinationBranch,
    required this.packageType,
    required this.basePrice,
    required this.extraKgPrice,
    required this.estimatedDays,
  });

  factory ContractRuleModel.fromJson(Map<String, dynamic> json) {
    int days = 1;
    final rawDays = json['estimated_days'];
    if (rawDays is num) {
      days = rawDays.toInt();
    } else if (rawDays is String) {
      final match = RegExp(r'\d+').firstMatch(rawDays);
      if (match != null) {
        days = int.tryParse(match.group(0)!) ?? 1;
      }
    }

    final extra = (json['extra_weight_price'] ?? json['extra_kg_price']);

    return ContractRuleModel(
      destinationBranch: json['destination_branch']?.toString() ?? '',
      packageType: json['package_type']?.toString() ?? '',
      basePrice: parseDouble(json['base_price']),
      extraKgPrice: parseDouble(extra),
      estimatedDays: days,
    );
  }
}
