double parseDouble(dynamic value, [double defaultValue = 0.0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? defaultValue;
  return defaultValue;
}

double? parseDoubleOrNull(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int parseInt(dynamic value, [int defaultValue = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? defaultValue;
  return defaultValue;
}

int? parseIntOrNull(dynamic value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String parseString(dynamic value, [String defaultValue = '']) {
  if (value == null || value == false) return defaultValue;
  return value.toString().trim();
}

String? parseStringOrNull(dynamic value) {
  if (value == null || value == false) return null;
  final str = value.toString().trim();
  return str.isEmpty ? null : str;
}
