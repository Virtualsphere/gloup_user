/// Shared duration and clock-time parsing/formatting helpers so slot totals,
/// service cards, search cards, and checkout sheets agree on every format.
class DurationUtils {
  DurationUtils._();

  /// Parses duration strings like `"30:00"`, `"1:00:00"`, `"20:00:00"`,
  /// `"30:00 min"`, `"1:00:00 hrs"`, `"45 min"`, `"1 hr 30 mins"`, or `"30"`
  /// into total minutes.
  static int parseMinutes(String raw, {int fallback = 30}) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'\s*(hours|hour|hrs|hr|minutes|minute|mins|min)\b'), '')
        .trim();
    if (cleaned.isEmpty) return fallback;

    final parts = cleaned.split(':').map((p) => p.trim()).toList();
    if (parts.length == 3) {
      int a = int.tryParse(parts[0]) ?? 0;
      final b = int.tryParse(parts[1]) ?? 0;
      // Backend legacy TIME values stored minutes in the hour slot ("20:00:00",
      // "30:00:00", "45:00:00") whenever a >= 5 and b == 0.
      if (a >= 5 && b == 0) {
        return a > 0 ? a : fallback;
      }
      final total = a * 60 + b;
      return total > 0 ? total : fallback;
    }

    if (parts.length == 2) {
      final a = int.tryParse(parts[0]) ?? 0;
      final b = int.tryParse(parts[1]) ?? 0;
      // Two-part values like "30:00" with b == 0 and a >= 5 are MM:SS (30 mins),
      // while "01:30" or "02:00" represent H:MM.
      if (b == 0 && a >= 5) {
        return a;
      }
      final total = a * 60 + b;
      return total > 0 ? total : fallback;
    }

    final lower = raw.toLowerCase().trim();
    var mins = 0;
    final hrMatch = RegExp(r'(\d+)\s*(?:hours?|hrs?|h)\b').firstMatch(lower);
    if (hrMatch != null) {
      mins += (int.tryParse(hrMatch.group(1) ?? '') ?? 0) * 60;
    }
    final minMatch = RegExp(r'(\d+)\s*(?:minutes?|mins?|m)\b').firstMatch(lower);
    if (minMatch != null) {
      mins += int.tryParse(minMatch.group(1) ?? '') ?? 0;
    }
    if (mins == 0) {
      final anyNum = RegExp(r'\d+').firstMatch(lower);
      mins = int.tryParse(anyNum?.group(0) ?? '') ?? 0;
    }
    return mins > 0 ? mins : fallback;
  }

  /// Formats [totalMinutes] as `"30 mins"`, `"1 hr"`, or `"1 hr 30 mins"`.
  static String formatMinutes(int totalMinutes) {
    if (totalMinutes <= 0) return '0 mins';
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    if (h > 0 && m == 0) {
      return h == 1 ? '1 hr' : '$h hrs';
    }
    if (h > 0) {
      final hPart = h == 1 ? '1 hr' : '$h hrs';
      final mPart = m == 1 ? '1 min' : '$m mins';
      return '$hPart $mPart';
    }
    return m == 1 ? '1 min' : '$m mins';
  }

  /// Parses [raw] and formats it cleanly (e.g. `"30:00 min"` -> `"30 mins"`,
  /// `"1:00:00 hrs"` -> `"1 hr"`). Returns [raw] when nothing numeric is found.
  static String formatRaw(String raw) {
    if (raw.trim().isEmpty) return raw;
    if (!RegExp(r'\d').hasMatch(raw)) return raw;
    final mins = parseMinutes(raw, fallback: 0);
    if (mins <= 0) return raw;
    return formatMinutes(mins);
  }

  /// Parses a clock string (`"21:00"`, `"21:00:00"`, `"9:00 PM"`, `"09:30 AM"`)
  /// into minutes since midnight `[0..1439]`, or `null` when invalid.
  static int? parseTimeOfDayMinutes(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim().toUpperCase();
    if (cleaned.isEmpty) return null;

    final match12 =
        RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*(AM|PM)$').firstMatch(cleaned);
    if (match12 != null) {
      var h = int.tryParse(match12.group(1) ?? '') ?? -1;
      final m = int.tryParse(match12.group(2) ?? '') ?? -1;
      final period = match12.group(3);
      if (h < 1 || h > 12 || m < 0 || m > 59) return null;
      if (period == 'AM') {
        if (h == 12) h = 0;
      } else {
        if (h != 12) h += 12;
      }
      return h * 60 + m;
    }

    final match24 =
        RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(cleaned);
    if (match24 != null) {
      final h = int.tryParse(match24.group(1) ?? '') ?? -1;
      final m = int.tryParse(match24.group(2) ?? '') ?? -1;
      if (h < 0 || h > 23 || m < 0 || m > 59) return null;
      return h * 60 + m;
    }

    return null;
  }
}
