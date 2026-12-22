import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';

/// Card matching Figma "22c My bookings — Cancelled".
class CancelledBookingCard extends StatelessWidget {
  final AppointmentEntity appointment;
  final VoidCallback onViewDetails;
  final VoidCallback onBookAgain;

  const CancelledBookingCard({
    super.key,
    required this.appointment,
    required this.onViewDetails,
    required this.onBookAgain,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final chipBg =
        isDarkMode ? AppColors.backgroundDark : const Color(0xFFF3F4F6);

    final refundAmt = appointment.refundAmount ?? appointment.payableAmount;
    final isRefunded = appointment.refundStatus?.toLowerCase() == 'approved' ||
        (appointment.refundAmount != null && appointment.refundAmount! > 0);
    final toWallet = appointment.refundToWallet == true ||
        appointment.refundMethod?.toLowerCase() == 'wallet' ||
        appointment.isWallet;
    final refundDest = toWallet ? 'GloUp wallet' : 'original method';

    final timeAndServices =
        '${BookingFormatters.formatTime(appointment.slotFrom)} · ${BookingFormatters.servicesSummary(appointment)}';

    final isCancelledBySalon =
        (appointment.cancelReason ?? '').toLowerCase().contains('salon');
    final cancelChipText =
        isCancelledBySalon ? 'Cancelled by salon' : 'Cancelled by you';

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: isDarkMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        BookingFormatters.monthAbbrev(appointment.bookingDate),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: mutedColor,
                        ),
                      ),
                      Text(
                        BookingFormatters.dayNumber(appointment.bookingDate),
                        // Cancelled dates read as struck out (Figma 22c).
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: mutedColor.withValues(alpha: 0.7),
                          decoration: TextDecoration.lineThrough,
                          decorationColor: mutedColor,
                        ),
                      ),
                      Text(
                        BookingFormatters.weekdayAbbrev(
                            appointment.bookingDate),
                        style: TextStyle(fontSize: 10, color: mutedColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              appointment.salonName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: chipBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              cancelChipText,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: mutedColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        timeAndServices,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: mutedColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          _DottedDivider(color: borderColor),

          // Refund status row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Refund ${BookingFormatters.rupees(refundAmt)} to $refundDest',
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  // "Refunded" only once the refund is really paid: a wallet
                  // refund that is still open isn't in the wallet yet.
                  isRefunded
                      ? 'Refunded'
                      : (toWallet ? 'Pending' : 'In 3–5 days'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isRefunded
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, thickness: 1, color: borderColor),

          // 2-column footer
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onViewDetails,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: Text(
                          'View details',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: titleColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: borderColor),
                Expanded(
                  child: InkWell(
                    onTap: onBookAgain,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: Text(
                          'Book again',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2E6FA6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dotted 1px line above the refund row (Figma 22c).
class _DottedDivider extends StatelessWidget {
  final Color color;

  const _DottedDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DottedLinePainter(color)),
    );
  }
}

class _DottedLinePainter extends CustomPainter {
  final Color color;

  _DottedLinePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 5) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 2, 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_DottedLinePainter old) => old.color != color;
}
