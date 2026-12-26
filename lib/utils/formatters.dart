// Small pure-Dart helpers shared by models, UI and PDF export.

/// Parse almost any JSON value into an [int].
int asInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is bool) return v ? 1 : 0;
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty) return fallback;
    final i = int.tryParse(s);
    if (i != null) return i;
    final d = double.tryParse(s);
    if (d != null) return d.toInt();
  }
  return fallback;
}

int? asIntOrNull(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty) return null;
    final i = int.tryParse(s);
    if (i != null) return i;
    final d = double.tryParse(s);
    if (d != null) return d.toInt();
  }
  return null;
}

/// Parse almost any JSON value into a [double].
double asDouble(dynamic v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty) return fallback;
    return double.tryParse(s) ?? fallback;
  }
  return fallback;
}

double? asDoubleOrNull(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }
  return null;
}

/// Trimmed string form of a JSON value ('' for null).
String asString(dynamic v) => v == null ? '' : v.toString().trim();

/// Convert a map from `dart:convert` (dynamic values) to a typed string map.
Map<String, dynamic> asMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) {
    return v.map((key, value) => MapEntry(key.toString(), value));
  }
  return <String, dynamic>{};
}

/// Parse a timestamp that may be epoch milliseconds, epoch seconds or an ISO string.
int? parseTimeMs(dynamic v) {
  if (v == null) return null;
  if (v is num) {
    var n = v.toInt();
    if (n <= 0) return null;
    // Values below 1e11 are epoch seconds (heuristic, good until year 5138).
    if (n < 100000000000) n = n * 1000;
    return n;
  }
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  final n = int.tryParse(s);
  if (n != null) return parseTimeMs(n);
  final dt = DateTime.tryParse(s);
  return dt?.millisecondsSinceEpoch;
}

/// Returns the last non-empty string from a list of candidate JSON fields.
String firstString(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = asString(json[k]);
    if (v.isNotEmpty) return v;
  }
  return '';
}

/// Lightweight email sanity check for the Email & Password sign-in form.
bool isValidEmail(String input) {
  final s = input.trim();
  if (s.isEmpty || s.contains(' ') || s.contains('..')) return false;
  final at = s.indexOf('@');
  if (at <= 0 || at != s.lastIndexOf('@') || at == s.length - 1) return false;
  final domain = s.substring(at + 1);
  if (!domain.contains('.') ||
      domain.startsWith('.') ||
      domain.endsWith('.') ||
      domain.contains('@')) {
    return false;
  }
  return true;
}

// ── MAC address helpers ─────────────────────────────────────────────

/// Strip separators and return the 12 lowercase hex digits ('' when invalid).
String normalizeMac(String raw) {
  final hex = raw.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
  return hex.length == 12 ? hex : '';
}

/// `aa:bb:cc:dd:ee:ff`
String formatMacColon(String raw) {
  final hex = normalizeMac(raw);
  if (hex.isEmpty) return raw;
  final parts = <String>[];
  for (var i = 0; i < 12; i += 2) {
    parts.add(hex.substring(i, i + 2));
  }
  return parts.join(':');
}

/// `AA:BB:CC:DD:EE:FF` for display.
String formatMacDisplay(String raw) {
  final colon = formatMacColon(raw);
  return normalizeMac(raw).isEmpty
      ? raw.trim().toUpperCase()
      : colon.toUpperCase();
}

/// `aabb.ccdd.eeff` (Ruijie dotted form used by portal envelopes).
String formatMacDotted(String raw) {
  final hex = normalizeMac(raw);
  if (hex.isEmpty) return raw.toLowerCase();
  return '${hex.substring(0, 4)}.${hex.substring(4, 8)}.${hex.substring(8, 12)}';
}

// ── Human friendly formatters ───────────────────────────────────────

String formatBytes(double bytes) {
  if (bytes.isNaN || bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes;
  var idx = 0;
  while (value >= 1024 && idx < units.length - 1) {
    value /= 1024;
    idx++;
  }
  if (idx == 0) return '${value.toStringAsFixed(0)} ${units[idx]}';
  final digits = value >= 100 ? 0 : (value >= 10 ? 1 : 2);
  return '${value.toStringAsFixed(digits)} ${units[idx]}';
}

/// Format a number with thousands separators, e.g. 12000 -> "12,000".
String formatNumber(num value) {
  final negative = value < 0;
  var s = value.abs().toStringAsFixed(value == value.roundToDouble() ? 0 : 2);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  final parts = s.split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  final out = parts.length > 1
      ? '${buf.toString()}.${parts[1]}'
      : buf.toString();
  return negative ? '-$out' : out;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "2026-12-23 14:05" in local time.
String formatDateTimeMs(int? ms) {
  if (ms == null) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

String formatClock(DateTime dt) =>
    '${_two(dt.hour)}:${_two(dt.minute)}:${_two(dt.second)}';

String formatDurationSeconds(int seconds) {
  if (seconds <= 0) return '0m';
  final days = seconds ~/ 86400;
  final hours = (seconds % 86400) ~/ 3600;
  final mins = (seconds % 3600) ~/ 60;
  if (days > 0) return '${days}d ${hours}h';
  if (hours > 0) return '${hours}h ${mins}m';
  if (mins > 0) return '${mins}m';
  return '${seconds}s';
}

/// English validity label used in the PDF (e.g. "1 Day", "2 Hours", "30 Min").
String formatValidityEn(int minutes) {
  if (minutes <= 0) return 'Unlimited';
  if (minutes % 1440 == 0) {
    final d = minutes ~/ 1440;
    return '$d ${d == 1 ? 'Day' : 'Days'}';
  }
  if (minutes % 60 == 0) {
    final h = minutes ~/ 60;
    return '$h ${h == 1 ? 'Hour' : 'Hours'}';
  }
  return '$minutes Min';
}
