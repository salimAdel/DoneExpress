import 'safe_parser.dart';

class PricingCalculationResult {
  final double basePrice;
  final double extraWeightFee;
  final double codFee;
  final double vatAmount;
  final double totalPrice;
  final int estimatedDays;

  PricingCalculationResult({
    required this.basePrice,
    this.extraWeightFee = 0.0,
    this.codFee = 0.0,
    this.vatAmount = 0.0,
    required this.totalPrice,
    this.estimatedDays = 1,
  });

  factory PricingCalculationResult.fromJson(Map<String, dynamic> json) {
    final base = parseDouble(json['base_price'], parseDouble(json['shipping_fee'], 0.0));
    final total = parseDouble(json['total_price'], parseDouble(json['shipping_fee'], base));

    int days = 1;
    final rawDays = json['estimated_days'] ?? json['estimated_delivery_days'];
    if (rawDays is num) {
      days = rawDays.toInt();
    } else if (rawDays is String) {
      final match = RegExp(r'\d+').firstMatch(rawDays);
      if (match != null) {
        days = int.tryParse(match.group(0) ?? '') ?? 1;
      }
    }

    return PricingCalculationResult(
      basePrice: base,
      extraWeightFee: parseDouble(json['extra_weight_fee']),
      codFee: parseDouble(json['cod_fee']),
      vatAmount: parseDouble(json['vat_amount']),
      totalPrice: total,
      estimatedDays: days,
    );
  }
}

