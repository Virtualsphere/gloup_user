import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/directions/presentation/pages/salon_route_page.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Getting there / Route preview" section matching Figma Booking Confirmed screen.
class BookingConfirmedRouteCard extends StatelessWidget {
  final String salonName;
  final String? salonAddress;
  final String? selectedDate;
  final String? selectedTime;
  final double? userLat;
  final double? userLng;
  final double? salonLat;
  final double? salonLng;

  const BookingConfirmedRouteCard({
    super.key,
    required this.salonName,
    this.salonAddress,
    this.selectedDate,
    this.selectedTime,
    this.userLat,
    this.userLng,
    this.salonLat,
    this.salonLng,
  });

  double? _distanceKm() {
    if (userLat == null ||
        userLng == null ||
        salonLat == null ||
        salonLng == null) {
      return null;
    }
    if (salonLat == 0 || salonLng == 0) return null;
    final meters =
        Geolocator.distanceBetween(userLat!, userLng!, salonLat!, salonLng!);
    return meters / 1000.0;
  }

  /// Start of the slot from "16:00", "4:00 PM" or "4:00 PM - 4:30 PM" (the
  /// range used to fail to parse, so the calendar event landed at 11 AM).
  DateTime? _slotStart() {
    final m = RegExp(r'(\d{1,2}):(\d{2})\s*([AaPp][Mm])?')
        .firstMatch(selectedTime ?? '');
    if (m == null) return null;
    var hour = int.parse(m.group(1)!);
    final minute = int.parse(m.group(2)!);
    final meridiem = m.group(3)?.toUpperCase();
    if (meridiem == 'PM' && hour < 12) hour += 12;
    if (meridiem == 'AM' && hour == 12) hour = 0;
    return DateTime(2000, 1, 1, hour, minute);
  }

  String _leaveByLabel() {
    final start = _slotStart();
    if (start == null) return '15 min before';
    final leaveAt = start.subtract(const Duration(minutes: 15));
    return 'Leave by\n${DateFormat('h:mm a').format(leaveAt)}';
  }

  Future<void> _openMapsDirections(BuildContext context) async {
    final hasCoords =
        salonLat != null && salonLng != null && salonLat != 0 && salonLng != 0;
    // In-app route; the Maps search is only for a salon without a map pin.
    if (hasCoords) {
      await SalonRoutePage.open(
        context,
        salonName: salonName,
        salonLat: salonLat,
        salonLng: salonLng,
        address: salonAddress,
      );
      return;
    }
    final Uri uri = hasCoords
        ? Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=$salonLat,$salonLng&travelmode=driving',
          )
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$salonName ${salonAddress ?? ''}'.trim())}',
          );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openAddToCalendar() async {
    var start = DateTime.now().add(const Duration(days: 1));
    final date = selectedDate != null ? DateTime.tryParse(selectedDate!) : null;
    final time = _slotStart();
    if (date != null) {
      start = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 11,
        time?.minute ?? 0,
      );
    }

    final end = start.add(const Duration(minutes: 60));
    // The phone's own calendar app (new-event screen), not a web page.
    final added = await Add2Calendar.addEvent2Cal(Event(
      title: 'GloUp appointment at $salonName',
      location: salonAddress ?? salonName,
      startDate: start,
      endDate: end,
      iosParams: const IOSParams(reminder: Duration(hours: 1)),
      androidParams: const AndroidParams(emailInvites: []),
    ));
    if (added) return;
    // No calendar app: fall back to Google Calendar on the web.
    final fmt = DateFormat("yyyyMMdd'T'HHmmss");
    final uri = Uri.parse(
      'https://calendar.google.com/calendar/render?action=TEMPLATE'
      '&text=${Uri.encodeComponent('GloUp appointment at $salonName')}'
      '&dates=${fmt.format(start)}/${fmt.format(end)}'
      '&location=${Uri.encodeComponent(salonAddress ?? salonName)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE6EBF0);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF1C2329);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    final noteBg =
        isDarkMode ? AppColors.backgroundDark : const Color(0xFFF1F5F9);

    final distKm = _distanceKm();
    final driveMins = distKm != null ? (distKm * 3.2).round().clamp(3, 90) : null;
    final firstSegment = (salonAddress ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .firstOrNull;
    final etaTitle = driveMins != null ? '≈ $driveMins min drive' : 'Salon route';
    final etaSub = distKm != null
        ? '${distKm.toStringAsFixed(1)} km${firstSegment != null ? ' via $firstSegment' : ''}'
        : (firstSegment ?? salonName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'Getting there',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const Spacer(),
              Text(
                'Route preview',
                style: TextStyle(
                  fontSize: 12.5,
                  color: mutedColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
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
            children: [
              // Stylized route preview illustration
              SizedBox(
                height: 148,
                width: double.infinity,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RoutePreviewPainter(isDarkMode: isDarkMode),
                      ),
                    ),
                    // Top-left ETA pill
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? AppColors.surfaceDark
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 8,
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Destination marker & salon label (top-right)
                    Positioned(
                      right: 16,
                      top: 14,
                      child: Column(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: Color(0xFF1C2329),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            constraints: const BoxConstraints(maxWidth: 130),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1C2329),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              salonName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // "You" label near origin dot (bottom-left)
                    Positioned(
                      left: 104,
                      bottom: 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: const Text(
                          'You',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1C2329),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  children: [
                    // 4-step milestone stepper
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MilestoneNode(
                          label: 'Booked',
                          isActive: true,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                        const _MilestoneDash(isGreen: true),
                        _MilestoneNode(
                          label: _leaveByLabel(),
                          isActive: false,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                        const _MilestoneDash(isGreen: false),
                        _MilestoneNode(
                          label: FeatureFlags.partnerV2Ready
                              ? 'Share PIN\nat salon'
                              : 'Arrive at\nsalon',
                          isActive: false,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                        const _MilestoneDash(isGreen: false),
                        _MilestoneNode(
                          label: 'Service\nstarts',
                          isActive: false,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Disclaimer note
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: noteBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Estimated from your current location. Start navigation shows the live route in the app.',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: mutedColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Start navigation + Calendar buttons
                    Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () => _openMapsDirections(context),
                              icon: const Icon(Icons.near_me_outlined, size: 17),
                              label: const Text(
                                'Start navigation',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryButton,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: _openAddToCalendar,
                              icon: const Icon(Icons.calendar_today_outlined,
                                  size: 16),
                              label: const Text(
                                'Calendar',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: titleColor,
                                side: BorderSide(color: borderColor, width: 1.2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MilestoneNode extends StatelessWidget {
  final String label;
  final bool isActive;
  final Color titleColor;
  final Color mutedColor;

  const _MilestoneNode({
    required this.label,
    required this.isActive,
    required this.titleColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: isActive ? const Color(0xFF1D8348) : const Color(0xFFCBD5E1),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.25,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: isActive ? titleColor : mutedColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneDash extends StatelessWidget {
  final bool isGreen;

  const _MilestoneDash({required this.isGreen});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Container(
        width: 14,
        height: 2,
        color: isGreen ? const Color(0xFF1D8348) : const Color(0xFFDCE3EC),
      ),
    );
  }
}

class _RoutePreviewPainter extends CustomPainter {
  final bool isDarkMode;

  _RoutePreviewPainter({required this.isDarkMode});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDarkMode ? const Color(0xFF1A222E) : const Color(0xFFEAF0F6);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Subtle horizontal & vertical street grid
    final roadPaint = Paint()
      ..color = isDarkMode ? const Color(0xFF273244) : Colors.white
      ..strokeWidth = 9;
    canvas.drawLine(
        Offset(0, size.height * 0.45), Offset(size.width, size.height * 0.45), roadPaint);
    canvas.drawLine(
        Offset(0, size.height * 0.78), Offset(size.width, size.height * 0.78), roadPaint);
    canvas.drawLine(
        Offset(size.width * 0.25, 0), Offset(size.width * 0.25, size.height), roadPaint);
    canvas.drawLine(
        Offset(size.width * 0.7, 0), Offset(size.width * 0.7, size.height), roadPaint);

    // Block highlights
    final blockPaint = Paint()
      ..color = isDarkMode ? const Color(0xFF222B3A) : const Color(0xFFDDE5EE);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.37, size.height * 0.14, 34, 24),
        const Radius.circular(6),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.74, size.height * 0.56, 38, 22),
        const Radius.circular(6),
      ),
      blockPaint,
    );

    // Route polyline
    final routePaint = Paint()
      ..color = const Color(0xFF1D6FD6)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final startPt = Offset(size.width * 0.22, size.height * 0.78);
    final mid1 = Offset(size.width * 0.50, size.height * 0.78);
    final mid2 = Offset(size.width * 0.50, size.height * 0.24);
    final endPt = Offset(size.width * 0.80, size.height * 0.24);

    final path = Path()
      ..moveTo(startPt.dx, startPt.dy)
      ..lineTo(mid1.dx, mid1.dy)
      ..lineTo(mid2.dx, mid2.dy)
      ..lineTo(endPt.dx, endPt.dy);
    canvas.drawPath(path, routePaint);

    // Origin white ring + blue center dot
    canvas.drawCircle(startPt, 8.5, Paint()..color = Colors.white);
    canvas.drawCircle(startPt, 4.5, Paint()..color = const Color(0xFF1D6FD6));
  }

  @override
  bool shouldRepaint(covariant _RoutePreviewPainter oldDelegate) =>
      oldDelegate.isDarkMode != isDarkMode;
}
