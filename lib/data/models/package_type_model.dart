import 'safe_parser.dart';

class PackageTypeModel {
  final int id;
  final String name;
  final String? code;
  final double? maxWeight;

  PackageTypeModel({
    required this.id,
    required this.name,
    this.code,
    this.maxWeight,
  });

  factory PackageTypeModel.fromJson(Map<String, dynamic> json) {
    return PackageTypeModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      code: json['code'] is String ? json['code'] : null,
      maxWeight: parseDoubleOrNull(json['max_weight']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'code': code,
    'max_weight': maxWeight,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PackageTypeModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
