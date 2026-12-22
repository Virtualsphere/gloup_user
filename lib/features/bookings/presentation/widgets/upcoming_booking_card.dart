import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';

/// Card matching Figma "22 My bookings — Upcoming" (`node-id=152-2`).
class UpcomingBookingCard extends StatelessWidget {
  final AppointmentEntity appointment;
  final double? userLat;
  final double? userLng;
  final VoidCallback onGetDirections;
  final VoidCallback onCallSalon;
  final VoidCallback onReschedule;
  final VoidCallback onViewDetails;

  const UpcomingBookingCard({
    super.key,
    required this.appointment,
    this.userLat,
    this.userLng,
    required this.onGetDirections,
    required this.onCallSalon,
    required this.onReschedule,
    required this.onViewDetails,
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

    final isImminent = BookingFormatters.isTodayOrImminent(appointment);
    final stripBg = isImminent
        ? (isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF4FE))
        : (isDarkMode ? const Color(0xFF2B2012) : const Color(0xFFFDF0DE));
    final stripTextColor =
        isImminent ? const Color(0xFF2E6FA6) : const Color(0xFF92400E);

    final distKm = BookingFormatters.distanceKm(
      userLat: userLat,
      userLng: userLng,
      salonLatStr: appointment.latitude,
      salonLngStr: appointment.longitude,
    );
    // A salon in another city is not a drive: no minutes, no distance.
    final nearby = distKm != null && distKm <= BookingFormatters.maxDriveKm;
    final driveMins = nearby ? (distKm * 3.2).round().clamp(3, 90) : null;
    final etaTitle = driveMins != null ? '≈ $driveMins min drive' : 'Directions ready';
    final etaSub = [
      if (nearby) '${distKm.toStringAsFixed(1)} km',
      BookingFormatters.leaveByLabel(appointment, driveMins: driveMins ?? 0),
    ].join(' · ');

    final area = appointment.district.isNotEmpty
        ? appointment.district
        : appointment.city;
    final timeSpan = BookingFormatters.timeRange(appointment);
    final timeAndArea = area.isNotEmpty ? '$timeSpan · $area' : timeSpan;
    final pinDigits = appointment.effectiveServicePin.split('');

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
                  blurRadius: 12,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top countdown banner strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: stripBg,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    BookingFormatters.startsInLabel(appointment),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: stripTextColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCF5E6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Confirmed',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Date chip + Salon info
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DateChipBox(
                  month: BookingFormatters.monthAbbrev(appointment.bookingDate),
                  day: BookingFormatters.dayNumber(appointment.bookingDate),
                  weekday:
                      BookingFormatters.weekdayAbbrev(appointment.bookingDate),
                  isDarkMode: isDarkMode,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.salonName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        timeAndArea,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: mutedColor),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        BookingFormatters.servicesSummary(appointment),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: mutedColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Embedded route map preview
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 124,
                width: double.infinity,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _MiniRoutePainter(isDarkMode: isDarkMode),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isDarkMode ? AppColors.surfaceDark : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              etaTitle,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            Text(
                              etaSub,
                              style: TextStyle(fontSize: 10.5, color: mutedColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 16,
                      child: Column(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: Color(0xFF262A30),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            constraints: const BoxConstraints(maxWidth: 112),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF262A30),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              appointment.salonName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 88,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [
                            BoxShadow(color: Color(0x140F172A), blurRadius: 4),
                          ],
                        ),
                        child: const Text(
                          'You',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF262A30),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Get directions CTA + caption
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton.icon(
                onPressed: onGetDirections,
                icon: const Icon(Icons.near_me_outlined, size: 16),
                label: const Text(
                  'Get directions',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF262A30),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              'Route preview from your location · opens in your maps app',
              style: TextStyle(fontSize: 10.5, color: mutedColor),
            ),
          ),
          const SizedBox(height: 12),

          Divider(height: 1, thickness: 1, color: borderColor),

          // Service PIN row (held back until the new partner app can check PINs)
          if (FeatureFlags.partnerV2Ready) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Text(
                  'Service PIN',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                  ),
                ),
                const Spacer(),
                ...pinDigits.map(
                  (d) => Container(
                    width: 28,
                    height: 30,
                    margin: const EdgeInsets.only(left: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isDarkMode ? AppColors.backgroundDark : Colors.white,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: borderColor),
                    ),
                    child: Text(
                      d,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: borderColor),
          ],

          Divider(height: 1, thickness: 1, color: borderColor),

          // 3-action footer
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _FooterActionButton(
                    label: 'Call salon',
                    color: titleColor,
                    onTap: onCallSalon,
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: borderColor),
                Expanded(
                  child: _FooterActionButton(
                    label: 'Reschedule',
                    color: titleColor,
                    onTap: onReschedule,
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: borderColor),
                Expanded(
                  child: _FooterActionButton(
                    label: 'View details',
                    color: const Color(0xFF2E6FA6),
                    isBold: true,
                    onTap: onViewDetails,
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

class _DateChipBox extends StatelessWidget {
  final String month;
  final String day;
  final String weekday;
  final bool isDarkMode;

  const _DateChipBox({
    required this.month,
    required this.day,
    required this.weekday,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.backgroundDark : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            month,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDarkMode
                  ? AppColors.textSecondaryDark
                  : const Color(0xFF6B7280),
            ),
          ),
          Text(
            day,
            style: TextStyle(
              fontSize: 17,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: isDarkMode
                  ? AppColors.textPrimaryDark
                  : const Color(0xFF262A30),
            ),
          ),
          Text(
            weekday,
            style: TextStyle(
              fontSize: 10,
              color: isDarkMode
                  ? AppColors.textSecondaryDark
                  : const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool isBold;
  final VoidCallback onTap;

  const _FooterActionButton({
    required this.label,
    required this.color,
    this.isBold = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniRoutePainter extends CustomPainter {
  final bool isDarkMode;

  _MiniRoutePainter({required this.isDarkMode});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDarkMode ? const Color(0xFF1A222E) : const Color(0xFFEAEEF3);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final roadPaint = Paint()
      ..color = isDarkMode ? const Color(0xFF273244) : Colors.white
      ..strokeWidth = 8;
    canvas.drawLine(
        Offset(0, size.height * 0.45), Offset(size.width, size.height * 0.45), roadPaint);
    canvas.drawLine(
        Offset(0, size.height * 0.78), Offset(size.width, size.height * 0.78), roadPaint);
    canvas.drawLine(
        Offset(size.width * 0.25, 0), Offset(size.width * 0.25, size.height), roadPaint);
    canvas.drawLine(
        Offset(size.width * 0.68, 0), Offset(size.width * 0.68, size.height), roadPaint);

    final start = Offset(size.width * 0.22, size.height * 0.78);
    final mid1 = Offset(size.width * 0.50, size.height * 0.78);
    final mid2 = Offset(size.width * 0.50, size.height * 0.28);
    final end = Offset(size.width * 0.80, size.height * 0.28);

    final routePaint = Paint()
      ..color = const Color(0xFF2E6FA6)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(
      Path()
        ..moveTo(start.dx, start.dy)
        ..lineTo(mid1.dx, mid1.dy)
        ..lineTo(mid2.dx, mid2.dy)
        ..lineTo(end.dx, end.dy),
      routePaint,
    );

    canvas.drawCircle(start, 7.5, Paint()..color = Colors.white);
    canvas.drawCircle(start, 4.0, Paint()..color = const Color(0xFF2E6FA6));
  }

  @override
  bool shouldRepaint(covariant _MiniRoutePainter oldDelegate) =>
      oldDelegate.isDarkMode != isDarkMode;
}
