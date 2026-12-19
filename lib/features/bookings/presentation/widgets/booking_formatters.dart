import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';

class BookingFormatters {
  BookingFormatters._();

  static final NumberFormat inr = NumberFormat('#,##,##0', 'en_IN');

  static String rupees(num value) => '₹${inr.format(value.round())}';

  /// Like [rupees] but keeps the paise ("₹495.95"), for balances that must
  /// read the same on every screen.
  static String rupeesExact(num value) {
    final cents = (value * 100).round();
    if (cents % 100 == 0) return rupees(cents ~/ 100);
    return '₹${NumberFormat('#,##,##0.00', 'en_IN').format(cents / 100)}';
  }

  static DateTime? parseDate(String raw) {
    if (raw.trim().isEmpty) return null;
    final clean = raw.split('T').first.trim();
    return DateTime.tryParse(clean);
  }

  static DateTime? appointmentStart(AppointmentEntity a) {
    final date = parseDate(a.bookingDate);
    if (date == null) return null;
    final parts = a.slotFrom.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, h, m);
  }

  static DateTime? appointmentEnd(AppointmentEntity a) {
    final start = appointmentStart(a);
    if (start == null) return null;
    final mins = a.totalDurationMinutes;
    if (mins > 0) return start.add(Duration(minutes: mins));
    final toParts = a.slotTo.split(':');
    if (toParts.length >= 2) {
      final h = int.tryParse(toParts[0]) ?? start.hour;
      final m = int.tryParse(toParts[1]) ?? start.minute;
      return DateTime(start.year, start.month, start.day, h, m);
    }
    return start.add(const Duration(minutes: 45));
  }

  /// "4:00 PM – 5:00 PM": the end uses the same length as the details page
  /// (the services' total), so every screen shows one length for a booking.
  static String timeRange(AppointmentEntity a) {
    final end = appointmentEnd(a);
    final to = end != null
        ? DateFormat('h:mm a').format(end)
        : formatTime(a.slotTo);
    return '${formatTime(a.slotFrom)} – $to';
  }

  static String formatTime(String time) {
    final raw = time.trim();
    if (raw.isEmpty) return '';
    if (raw.contains('AM') || raw.contains('PM')) return raw;
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return DateFormat('h:mm a').format(DateTime(2000, 1, 1, h, m));
  }

  static String shortDate(String raw) {
    final dt = parseDate(raw);
    return dt != null ? DateFormat('d MMM').format(dt) : raw;
  }

  static String weekdayDate(String raw) {
    final dt = parseDate(raw);
    return dt != null ? DateFormat('EEE, d MMM').format(dt) : raw;
  }

  static String monthYearUpper(String raw) {
    final dt = parseDate(raw);
    if (dt == null) return 'RECENT BOOKINGS';
    return DateFormat('MMMM yyyy').format(dt).toUpperCase();
  }

  static String monthAbbrev(String raw) {
    final dt = parseDate(raw);
    return dt != null ? DateFormat('MMM').format(dt).toUpperCase() : '--';
  }

  static String dayNumber(String raw) {
    final dt = parseDate(raw);
    return dt != null ? dt.day.toString() : '-';
  }

  static String weekdayAbbrev(String raw) {
    final dt = parseDate(raw);
    return dt != null ? DateFormat('EEE').format(dt) : '';
  }

  static String servicesSummary(AppointmentEntity a) {
    if (a.items.isEmpty) return 'Salon service';
    return a.items.map((e) => e.serviceName).join(', ');
  }

  static String startsInLabel(AppointmentEntity a) {
    final start = appointmentStart(a);
    if (start == null) return 'Upcoming';
    final now = DateTime.now();
    final diff = start.difference(now);
    final isSameDay =
        start.year == now.year && start.month == now.month && start.day == now.day;
    if (diff.isNegative) return isSameDay ? 'Today · in progress' : weekdayDate(a.bookingDate);
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes.clamp(1, 59);
      return isSameDay ? 'Today · in $mins min' : 'In $mins min';
    }
    if (diff.inHours < 24 && isSameDay) {
      final hrs = diff.inHours;
      final remMins = diff.inMinutes % 60;
      if (remMins == 0 || hrs >= 3) {
        return 'Today · in $hrs hrs';
      }
      return 'Today · in $hrs hrs $remMins min';
    }
    return weekdayDate(a.bookingDate);
  }

  static bool isTodayOrImminent(AppointmentEntity a) {
    final start = appointmentStart(a);
    if (start == null) return false;
    final now = DateTime.now();
    return start.year == now.year && start.month == now.month && start.day == now.day;
  }

  static double? distanceKm({
    required double? userLat,
    required double? userLng,
    required String salonLatStr,
    required String salonLngStr,
  }) {
    final sLat = double.tryParse(salonLatStr);
    final sLng = double.tryParse(salonLngStr);
    if (userLat == null ||
        userLng == null ||
        sLat == null ||
        sLng == null ||
        sLat == 0 ||
        sLng == 0) {
      return null;
    }
    return Geolocator.distanceBetween(userLat, userLng, sLat, sLng) / 1000.0;
  }

  /// Farther than this is another city, so no drive time is shown.
  static const double maxDriveKm = 60;

  static String leaveByLabel(AppointmentEntity a, {int driveMins = 0}) {
    final start = appointmentStart(a);
    if (start == null) return 'Arrive 15 min early';
    final leave = start.subtract(Duration(minutes: 15 + driveMins));
    return 'leave by ${DateFormat('h:mm a').format(leave)}';
  }
}
