import 'package:flutter/material.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/features/bookings/data/pending_payment_store.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';

/// Figma 22 "Payment pending" card: paid at Razorpay, waiting for the server.
/// The PIN only appears once the payment is confirmed.
class PendingPaymentCard extends StatelessWidget {
  const PendingPaymentCard({
    super.key,
    required this.booking,
    required this.onCheckStatus,
  });

  final PendingPaymentBooking booking;
  final VoidCallback onCheckStatus;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final title = isDark ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final muted =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    return Container(
      key: Key('pending_payment_${booking.orderId}'),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: isDark ? const Color(0xFF2B2012) : const Color(0xFFFDF0DE),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    booking.slotLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Payment pending',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.salonName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: title,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${BookingFormatters.rupees(booking.amount)} paid · '
                  'waiting for the bank to confirm',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.lock_clock_outlined, size: 16, color: muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'PIN shows after payment',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('pending_payment_check_status'),
                      onPressed: onCheckStatus,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: title,
                        side: BorderSide(color: border),
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Check status'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
