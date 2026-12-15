/// Single source of truth for customer booking cancellation timing and refunds.
class CancellationPolicy {
  CancellationPolicy._();

  static const int hoursBeforeAppointment = 2;
  static const Duration refundWindow = Duration(hours: hoursBeforeAppointment);

  static String _hoursLabel(int hours) =>
      '$hours ${hours == 1 ? 'hour' : 'hours'}';

  static String get hoursLabel => _hoursLabel(hoursBeforeAppointment);

  static String get moreThanBeforeAppointmentTitle =>
      'More than $hoursLabel Before Appointment';

  static String get lessThanBeforeAppointmentTitle =>
      'Less than $hoursLabel Before Appointment';

  /// Shown when cancellation is blocked inside the minimum notice window.
  static String get cancellationDeadlineMessage =>
      'Bookings can only be canceled up to $hoursLabel before the scheduled time.';

  static bool isEligibleForRefund(DateTime? appointmentStart, {DateTime? now}) {
    if (appointmentStart == null) return false;
    return appointmentStart.difference(now ?? DateTime.now()) > refundWindow;
  }

  static String get checkoutSummary =>
      'Free cancellation with full refund up to $hoursLabel before your slot. Cancellations within $hoursLabel receive no refund.';

  static String get bookingDetailsLateNote =>
      'Cancelling within $hoursLabel of the slot is permitted without a refund.';
}
