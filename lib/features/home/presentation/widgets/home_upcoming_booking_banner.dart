import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';

/// Floating card above the bottom menu: how long is left until the next
/// booking. It ticks every 30 seconds and goes away once the visit starts.
class HomeUpcomingBookingBanner extends StatefulWidget {
  final AppointmentEntity appointment;
  final VoidCallback onView;
  final VoidCallback onDismiss;

  const HomeUpcomingBookingBanner({
    super.key,
    required this.appointment,
    required this.onView,
    required this.onDismiss,
  });

  /// The time left as short text, or null when the visit is over a day away
  /// or has already started (nothing useful to count down).
  static String? timeLeft(AppointmentEntity a, {DateTime? now}) {
    final start = BookingFormatters.appointmentStart(a);
    if (start == null) return null;
    final diff = start.difference(now ?? DateTime.now());
    if (diff.isNegative || diff.inHours >= 24) return null;
    if (diff.inMinutes < 1) return 'any moment now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min';
    final hrs = diff.inHours;
    final mins = diff.inMinutes % 60;
    final hrText = hrs == 1 ? '1 hr' : '$hrs hrs';
    return mins == 0 ? hrText : '$hrText $mins min';
  }

  @override
  State<HomeUpcomingBookingBanner> createState() =>
      _HomeUpcomingBookingBannerState();
}

class _HomeUpcomingBookingBannerState extends State<HomeUpcomingBookingBanner> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = HomeUpcomingBookingBanner.timeLeft(widget.appointment);
    if (left == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF172536) : const Color(0xFFEAF4FE);
    final border = isDark ? const Color(0xFF314459) : const Color(0xFFD0E3F5);
    final title =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final sub =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final buttonBg = isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final buttonFg = isDark ? HomeDesignTokens.textPrimary : Colors.white;
    final soon = left.endsWith('min') && !left.contains('hr');

    return Container(
      key: const Key('home_upcoming_booking_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 22,
            color: soon ? const Color(0xFFB45309) : const Color(0xFF2E6FA6),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  left == 'any moment now'
                      ? 'Your booking starts any moment now'
                      : 'Your booking starts in $left',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: title,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.appointment.salonName} · '
                  '${BookingFormatters.timeRange(widget.appointment)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: sub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: buttonBg,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: widget.onView,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                child: Text(
                  'VIEW',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: buttonFg,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: widget.onDismiss,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.close_rounded, size: 18, color: sub),
            ),
          ),
        ],
      ),
    );
  }
}
