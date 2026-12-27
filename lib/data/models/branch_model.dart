class BranchModel {
  final int id;
  final String name;
  final String? code;
  final String? city;

  BranchModel({
    required this.id,
    required this.name,
    this.code,
    this.city,
  });

  factory BranchModel.fromJson(Map<String, dynamic> json) {
    return BranchModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      code: json['code'] is String ? json['code'] : null,
      city: json['city'] is String ? json['city'] : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'code': code,
    'city': city,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BranchModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class AllowedBranchesModel {
  final BranchModel? defaultOrigin;
  final int? defaultImportOriginId;
  final BranchModel? defaultImportOrigin;
  final List<BranchModel> allowedDestinations;
  final List<BranchModel> allowedOrigins;

  AllowedBranchesModel({
    this.defaultOrigin,
    this.defaultImportOriginId,
    this.defaultImportOrigin,
    required this.allowedDestinations,
    this.allowedOrigins = const [],
  });

  factory AllowedBranchesModel.fromJson(Map<String, dynamic> json) {
    List<dynamic> rawDests = [];
    if (json['destinations'] is List) {
      rawDests = json['destinations'];
    } else if (json['allowed_destination_branches'] is List) {
      rawDests = json['allowed_destination_branches'];
    } else if (json['branches'] is List) {
      rawDests = json['branches'];
    }

    List<dynamic> rawOrigins = [];
    if (json['origins'] is List) {
      rawOrigins = json['origins'];
    } else if (json['allowed_origin_branches'] is List) {
      rawOrigins = json['allowed_origin_branches'];
    }

    BranchModel? origin;
    if (json['default_origin_branch'] != null && json['default_origin_branch'] is Map) {
      origin = BranchModel.fromJson(Map<String, dynamic>.from(json['default_origin_branch']));
    } else if (rawOrigins.isNotEmpty && rawOrigins.first is Map) {
      origin = BranchModel.fromJson(Map<String, dynamic>.from(rawOrigins.first));
    }

    final importOriginId = json['default_import_origin'] is int
        ? json['default_import_origin'] as int
        : int.tryParse(json['default_import_origin']?.toString() ?? '');
    BranchModel? importOriginBranch;
    if (json['default_import_origin_branch'] is Map) {
      importOriginBranch = BranchModel.fromJson(
        Map<String, dynamic>.from(json['default_import_origin_branch']),
      );
    }

    return AllowedBranchesModel(
      defaultOrigin: origin,
      defaultImportOriginId: importOriginBranch?.id ?? importOriginId,
      defaultImportOrigin: importOriginBranch,
      allowedDestinations: rawDests
          .whereType<Map>()
          .map((item) => BranchModel.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      allowedOrigins: rawOrigins
          .whereType<Map>()
          .map((item) => BranchModel.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'default_origin_branch': defaultOrigin?.toJson(),
    'default_import_origin': defaultImportOriginId,
    'default_import_origin_branch': defaultImportOrigin?.toJson(),
    'destinations': allowedDestinations.map((b) => b.toJson()).toList(),
    'origins': allowedOrigins.map((b) => b.toJson()).toList(),
  };
}
