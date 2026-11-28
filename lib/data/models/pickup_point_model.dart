class PickupPointModel {
  final int id;
  final String name;
  final int? branchId;
  final String? branchName;
  final String? address;
  final String? phone;

  PickupPointModel({
    required this.id,
    required this.name,
    this.branchId,
    this.branchName,
    this.address,
    this.phone,
  });

  factory PickupPointModel.fromJson(Map<String, dynamic> json) {
    return PickupPointModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      branchId: json['branch_id'] is int
          ? json['branch_id']
          : int.tryParse(json['branch_id']?.toString() ?? ''),
      branchName: json['branch_name'] is String ? json['branch_name'] : null,
      address: json['address'] is String ? json['address'] : null,
      phone: json['phone'] is String ? json['phone'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'branch_id': branchId,
    'branch_name': branchName,
    'address': address,
    'phone': phone,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PickupPointModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
