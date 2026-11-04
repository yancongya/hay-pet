/// Backend timestamps without an offset represent UTC, not local wall time.
DateTime parseApiTimestamp(String value) {
  final parsed = DateTime.parse(value);
  if (parsed.isUtc) return parsed;
  return DateTime.parse('${value}Z');
}
