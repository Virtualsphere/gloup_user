/// Helpers for parsing JSON values that may arrive as either a `num` or a
/// numeric `String` (for example MySQL `DECIMAL` columns serialized as strings).
class JsonParse {
  JsonParse._();

  static double? toDoubleOrNull(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().trim());
  }

  static double toDouble(dynamic value, {double fallback = 0}) {
    return toDoubleOrNull(value) ?? fallback;
  }

  static int? toIntOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final trimmed = value.toString().trim();
    return int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt();
  }

  static int toInt(dynamic value, {int fallback = 0}) {
    return toIntOrNull(value) ?? fallback;
  }
}
