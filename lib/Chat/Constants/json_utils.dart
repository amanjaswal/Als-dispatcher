/// Reads a key whether the server sent camelCase ("metaKey") or PascalCase ("MetaKey").
dynamic readKey(Map<String, dynamic> json, String key) {
  if (json.containsKey(key)) return json[key];
  final pascal = key[0].toUpperCase() + key.substring(1);
  return json[pascal];
}

/// Parses an ISO-8601 string. Strings without an offset are treated as UTC.
DateTime? parseUtc(dynamic value) {
  if (value == null) return null;
  final d = DateTime.tryParse(value as String);
  if (d == null) return null;
  return d.isUtc
      ? d
      : DateTime.utc(
          d.year,
          d.month,
          d.day,
          d.hour,
          d.minute,
          d.second,
          d.millisecond,
          d.microsecond,
        );
}

Map<String, dynamic>? asMap(dynamic value) =>
    value == null ? null : Map<String, dynamic>.from(value as Map);
