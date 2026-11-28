class CustomerAddressModel {
  final int id;
  final String name;
  final String? street;
  final String? city;
  final String? phone;
  final bool isDefault;
  final int? branchId;
  final String? branchName;
  final int? pickupPointId;
  final String? pickupPointName;

  CustomerAddressModel({
    required this.id,
    required this.name,
    this.street,
    this.city,
    this.phone,
    this.isDefault = false,
    this.branchId,
    this.branchName,
    this.pickupPointId,
    this.pickupPointName,
  });

  factory CustomerAddressModel.fromJson(Map<String, dynamic> json) {
    return CustomerAddressModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      street: json['street'] is String ? json['street'] : null,
      city: json['city'] is String ? json['city'] : null,
      phone: json['phone'] is String ? json['phone'] : null,
      isDefault: json['is_default'] == true,
      branchId: json['branch_id'] is int
          ? json['branch_id']
          : int.tryParse(json['branch_id']?.toString() ?? ''),
      branchName: json['branch_name'] is String ? json['branch_name'] : null,
      pickupPointId: json['pickup_point_id'] is int
          ? json['pickup_point_id']
          : int.tryParse(json['pickup_point_id']?.toString() ?? ''),
      pickupPointName: json['pickup_point_name'] is String ? json['pickup_point_name'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'street': street,
    'city': city,
    'phone': phone,
    'is_default': isDefault,
    'branch_id': branchId,
    'pickup_point_id': pickupPointId,
  };
}
