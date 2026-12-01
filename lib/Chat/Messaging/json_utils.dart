/// Case-insensitive key lookup: works for "MetaKey", "metaKey", "UTCTimestamp", "utcTimestamp" ...
dynamic readKey(Map<String, dynamic> json, String key) {
  if (json.containsKey(key)) return json[key];
  final lower = key.toLowerCase();
  for (final e in json.entries) {
    if (e.key.toLowerCase() == lower) return e.value;
  }
  return null;
}

/// Parses an ISO-8601 string. A string without an offset is treated as UTC.
DateTime? parseUtc(dynamic value) {
  if (value == null) return null;
  final d = DateTime.tryParse(value as String);
  if (d == null) return null;
  return d.isUtc
      ? d
      : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second,
          d.millisecond, d.microsecond);
}

Map<String, dynamic>? asMap(dynamic value) =>
    value == null ? null : Map<String, dynamic>.from(value as Map);
