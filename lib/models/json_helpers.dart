/// Defensive JSON parsing helpers used across all immutable models so that
/// corrupted or older save payloads degrade gracefully without throwing.
library;

/// Reads a string from [json] at [key], falling back to [fallback].
String readString(
  Map<String, dynamic> json,
  String key, [
  String fallback = '',
]) {
  final value = json[key];
  if (value is String) return value;
  if (value == null) return fallback;
  return value.toString();
}

/// Reads a nullable string from [json] at [key].
String? readNullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

/// Reads an int from [json] at [key], accepting int, double, or numeric string.
int readInt(Map<String, dynamic> json, String key, [int fallback = 0]) {
  final value = json[key];
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

/// Reads a nullable int from [json] at [key].
int? readNullableInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

/// Reads a double from [json] at [key], accepting num or numeric string.
double readDouble(
  Map<String, dynamic> json,
  String key, [
  double fallback = 0.0,
]) {
  final value = json[key];
  if (value is double) return value.isFinite ? value : fallback;
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : fallback;
  }
  if (value is String) {
    final parsed = double.tryParse(value);
    return (parsed != null && parsed.isFinite) ? parsed : fallback;
  }
  return fallback;
}

/// Reads a bool from [json] at [key], falling back to [fallback].
bool readBool(Map<String, dynamic> json, String key, [bool fallback = false]) {
  final value = json[key];
  if (value is bool) return value;
  if (value is String) {
    if (value.toLowerCase() == 'true') return true;
    if (value.toLowerCase() == 'false') return false;
  }
  if (value is num) return value != 0;
  return fallback;
}

/// Reads an enum value by name from [values], falling back to [fallback].
T readEnum<T extends Enum>(
  List<T> values,
  Object? raw,
  T fallback,
) {
  if (raw is String) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
  }
  if (raw is int && raw >= 0 && raw < values.length) {
    return values[raw];
  }
  return fallback;
}

/// Reads a `Map<String, int>` defensively from [json] at [key].
Map<String, int> readStringIntMap(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw is! Map) return const {};
  final result = <String, int>{};
  raw.forEach((k, v) {
    final mapKey = k.toString();
    if (v is int) {
      result[mapKey] = v;
    } else if (v is num) {
      result[mapKey] = v.toInt();
    } else if (v is String) {
      final parsed = int.tryParse(v);
      if (parsed != null) result[mapKey] = parsed;
    }
  });
  return result;
}

/// Reads a `List<String>` defensively from [json] at [key].
List<String> readStringList(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw is! List) return const [];
  return raw.where((e) => e != null).map((e) => e.toString()).toList();
}

/// Reads a `List<Map<String, dynamic>>` defensively from [json] at [key].
List<Map<String, dynamic>> readObjectList(
  Map<String, dynamic> json,
  String key,
) {
  final raw = json[key];
  if (raw is! List) return const [];
  final result = <Map<String, dynamic>>[];
  for (final item in raw) {
    if (item is Map<String, dynamic>) {
      result.add(item);
    } else if (item is Map) {
      result.add(item.map((k, v) => MapEntry(k.toString(), v)));
    }
  }
  return result;
}

/// Reads a nested map defensively from [json] at [key].
Map<String, dynamic>? readMap(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
  return null;
}

/// Compares two lists element-wise for value equality.
bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Compares two maps for value equality.
bool mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) return false;
  }
  return true;
}
