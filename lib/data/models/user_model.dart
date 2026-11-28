class UserModel {
  final int id;
  final String name;
  final String login;
  final String? email;
  final String? phone;
  final String userType;
  final PartnerModel? partner;

  UserModel({
    required this.id,
    required this.name,
    required this.login,
    this.email,
    this.phone,
    this.userType = 'customer',
    this.partner,
  });

  bool get isEmployee =>
      userType == 'employee' ||
      userType == 'courier' ||
      userType == 'driver' ||
      userType == 'admin' ||
      userType == 'operations';
  bool get isCustomer => !isEmployee;

  factory UserModel.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return UserModel(id: 0, name: '', login: '');
    }
    final json = Map<String, dynamic>.from(rawJson);
    final userMap = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'])
        : json;
    final partnerMap = json['partner'] is Map
        ? Map<String, dynamic>.from(json['partner'])
        : (userMap['partner'] is Map ? Map<String, dynamic>.from(userMap['partner']) : null);

    final id = userMap['id'] is int
        ? userMap['id']
        : int.tryParse(userMap['id']?.toString() ?? '') ?? 0;

    final rawType = (userMap['user_type'] ?? userMap['type'] ?? partnerMap?['user_type'] ?? '')
        .toString()
        .toLowerCase();

    return UserModel(
      id: id,
      name: userMap['name']?.toString() ?? '',
      login: userMap['login']?.toString() ?? '',
      email: userMap['email'] is String ? userMap['email'] : null,
      phone: userMap['phone'] is String ? userMap['phone'] : null,
      userType: rawType.isNotEmpty ? rawType : 'customer',
      partner: partnerMap != null ? PartnerModel.fromJson(partnerMap) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'login': login,
    'email': email,
    'phone': phone,
    'user_type': userType,
    'partner': partner?.toJson(),
  };
}

class PartnerModel {
  final int id;
  final String name;
  final int? branchId;
  final String? branchName;
  final String? branchCode;
  final bool hasActiveContract;
  final String? phone;
  final String? userType;

  PartnerModel({
    required this.id,
    required this.name,
    this.branchId,
    this.branchName,
    this.branchCode,
    this.hasActiveContract = true,
    this.phone,
    this.userType,
  });

  factory PartnerModel.fromJson(dynamic rawJson) {
    if (rawJson is! Map) {
      return PartnerModel(id: 0, name: '');
    }
    final json = Map<String, dynamic>.from(rawJson);

    String? bName;
    if (json['branch_name'] is String) {
      bName = json['branch_name'];
    } else if (json['branch'] is Map && json['branch']['name'] is String) {
      bName = json['branch']['name'];
    }

    String? bCode;
    if (json['branch_code'] is String) {
      bCode = json['branch_code'];
    } else if (json['branch'] is Map && json['branch']['code'] is String) {
      bCode = json['branch']['code'];
    }

    return PartnerModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      branchId: json['branch_id'] is int
          ? json['branch_id']
          : int.tryParse(json['branch_id']?.toString() ?? ''),
      branchName: bName,
      branchCode: bCode,
      hasActiveContract: json['has_active_contract'] == true || json['has_active_contract'] == null,
      phone: json['phone'] is String ? json['phone'] : null,
      userType: json['user_type'] is String ? json['user_type'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'branch_id': branchId,
    'branch_name': branchName,
    'branch_code': branchCode,
    'has_active_contract': hasActiveContract,
    'phone': phone,
    'user_type': userType,
  };
}
