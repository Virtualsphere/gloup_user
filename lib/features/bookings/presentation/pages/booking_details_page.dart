import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/directions/presentation/pages/salon_route_page.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/cancellation_policy.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/pages/cancel_booking_page.dart';
import 'package:tressy/features/bookings/presentation/pages/reschedule_booking_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full-screen "23 Booking details" matching Figma section 08 (`node-id=152-2`).
class BookingDetailsPage extends StatelessWidget {
  final AppointmentEntity appointment;
  final VoidCallback? onChanged;

  const BookingDetailsPage({
    super.key,
    required this.appointment,
    this.onChanged,
  });

  bool get _isCancelled =>
      appointment.status.toLowerCase() == 'cancelled' ||
      appointment.appointmentStatus.toLowerCase() == 'cancelled';

  bool get _isCompleted =>
      !_isCancelled &&
      (appointment.status.toLowerCase() == 'completed' ||
          appointment.appointmentStatus.toLowerCase() == 'completed');

  bool get _isUpcoming => !_isCancelled && !_isCompleted;

  Future<void> _openMaps(BuildContext context) async {
    final lat = double.tryParse(appointment.latitude);
    final lng = double.tryParse(appointment.longitude);
    final hasCoords = lat != null && lng != null && lat != 0 && lng != 0;
    // In-app route; the Maps search is only for a salon without a map pin.
    if (hasCoords) {
      await SalonRoutePage.open(
        context,
        salonName: appointment.salonName,
        salonLat: lat,
        salonLng: lng,
        address: appointment.shortAddress,
        phone: appointment.storePhone,
      );
      return;
    }
    final uri = hasCoords
        ? Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
          )
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${appointment.salonName} ${appointment.shortAddress}'.trim())}',
          );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _callSalon(BuildContext context) async {
    final phone = appointment.storePhone?.trim() ?? '';
    if (phone.isEmpty) {
      CustomToast.showInfo(context, 'Salon phone number is not available');
      return;
    }
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  void _bookAgain(BuildContext context) {
    GoRouter.of(context).push(
      RouteNames.salonDetails,
      extra: {
        'salonId': appointment.storeId.toString(),
        'salonName': appointment.salonName,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : const Color(0xFFF3F4F6);
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    final locationProvider = context.read<LocationProvider>();
    final distKm = BookingFormatters.distanceKm(
      userLat: locationProvider.latitude,
      userLng: locationProvider.longitude,
      salonLatStr: appointment.latitude,
      salonLngStr: appointment.longitude,
    );

    final start = BookingFormatters.appointmentStart(appointment);
    final end = BookingFormatters.appointmentEnd(appointment);
    final totalMins = appointment.totalDurationMinutes;
    final endTimeStr = end != null
        ? DateFormat('h:mm a').format(end)
        : BookingFormatters.formatTime(appointment.slotTo);
    final endsMeta =
        'Ends around $endTimeStr${totalMins > 0 ? ' · $totalMins min' : ''}';
    final freeCancelUntil = start != null
        ? DateFormat('h:mm a').format(start.subtract(const Duration(hours: 2)))
        : '2 hours before slot';

    final statusPillBg = _isCancelled
        ? const Color(0xFFFEE2E2)
        : (_isCompleted ? const Color(0xFFEAF4FE) : const Color(0xFFDCF5E6));
    final statusPillText = _isCancelled
        ? const Color(0xFFB91C1C)
        : (_isCompleted ? const Color(0xFF2E6FA6) : const Color(0xFF15803D));
    final statusLabel =
        _isCancelled ? 'Cancelled' : (_isCompleted ? 'Completed' : 'Confirmed');

    final imageUrl = appointment.images.isNotEmpty
        ? ImageUrlResolver.resolveStoreImage(
            path: appointment.images.first,
            storeId: appointment.storeId.toString(),
            imageBaseUrl: ApiRoutes.imageBaseUrl,
          )
        : null;
    final hasImage = imageUrl != null &&
        imageUrl.isNotEmpty &&
        ImageUrlResolver.isAbsoluteUrl(imageUrl);

    final addressMeta = [
      appointment.shortAddress,
      if (distKm != null) '${distKm.toStringAsFixed(1)} km',
    ].where((e) => e.isNotEmpty).join(' · ');

    final itemsSum =
        appointment.items.fold<double>(0, (sum, item) => sum + item.amount);
    final rawCouponDiscount = appointment.discountedAmount > 0
        ? appointment.discountedAmount
        : 0.0;
    // Detect coupon discount accurately: if subtotal + taxes - discountedAmount
    // matches totalAmount, treat discountedAmount as coupon discount; otherwise
    // derive missing discount/subtotal cleanly so lines always add up.
    final itemSubtotal = itemsSum > 0
        ? itemsSum
        : (appointment.totalAmount + rawCouponDiscount - appointment.gst - appointment.platformFee)
            .clamp(0.0, double.infinity);
    final couponDiscount = rawCouponDiscount > 0 &&
            (itemSubtotal + appointment.gst + appointment.platformFee - rawCouponDiscount - appointment.totalAmount)
                    .abs() <=
                2.0
        ? rawCouponDiscount
        : (itemSubtotal + appointment.gst + appointment.platformFee - appointment.totalAmount) > 1.0
            ? (itemSubtotal + appointment.gst + appointment.platformFee - appointment.totalAmount)
            : 0.0;
    final paid = appointment.payableAmount;
    final walletPaid = appointment.walletUsed > 0
        ? appointment.walletUsed.clamp(0.0, paid)
        : (appointment.isWallet ? paid : 0.0);
    final onlinePaid = (paid - walletPaid).clamp(0.0, double.infinity);
    final isSplitWallet = walletPaid > 0 && onlinePaid > 0.5;
    final pinDigits = appointment.effectiveServicePin.split('');

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.chevron_left_rounded, size: 28, color: titleColor),
        ),
        centerTitle: false,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Booking details',
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
            Text(
              'ID ${appointment.effectiveBookingCode}',
              style: TextStyle(fontSize: 11.5, color: mutedColor),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => GoRouter.of(context).pushNamed(RouteNames.support),
            child: const Text(
              'Help',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2E6FA6),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: borderColor),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          children: [
            // Card 1: Status + date + 4-step tracker
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusPillBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: statusPillText,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_isUpcoming)
                        Text(
                          BookingFormatters.startsInLabel(appointment),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2E6FA6),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${BookingFormatters.weekdayDate(appointment.bookingDate)} · ${BookingFormatters.formatTime(appointment.slotFrom)}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    endsMeta,
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _TrackerStep(
                          label: 'Booked',
                          active: true,
                          lineAfterActive: true,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                      ),
                      Expanded(
                        child: _TrackerStep(
                          label: _isCancelled ? 'Cancelled' : 'Confirmed',
                          active: true,
                          isCancelled: _isCancelled,
                          lineAfterActive: _isCompleted,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                      ),
                      Expanded(
                        child: _TrackerStep(
                          label: 'Checked in',
                          active: _isCompleted,
                          lineAfterActive: _isCompleted,
                          titleColor: titleColor,
                          mutedColor: mutedColor,
                        ),
                      ),
                      _TrackerStep(
                        label: 'Done',
                        active: _isCompleted,
                        isLast: true,
                        titleColor: titleColor,
                        mutedColor: mutedColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Service PIN banner: held back until the new partner app can check PINs.
            if (_isUpcoming && FeatureFlags.partnerV2Ready) ...[
              const SizedBox(height: 12),
              // Card 2: Service PIN Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF172536)
                      : const Color(0xFFEAF4FE),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDarkMode
                        ? const Color(0xFF284160)
                        : const Color(0xFFB3D4F5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Start your service with PIN',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        ...pinDigits.map(
                          (d) => Container(
                            width: 38,
                            height: 44,
                            margin: const EdgeInsets.only(right: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? AppColors.surfaceDark
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDarkMode
                                    ? AppColors.borderDark
                                    : const Color(0xFFD6E3F3),
                              ),
                            ),
                            child: Text(
                              d,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: titleColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Share this PIN at the salon reception when you arrive',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.35,
                              color: mutedColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Card 3: Salon info + Directions & Call
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: hasImage
                            ? SizedBox(
                                width: 48,
                                height: 48,
                                child: SalonNetworkImage(
                                  imageUrl: imageUrl,
                                  height: 48,
                                  logTag: 'BookingDetailsPage',
                                ),
                              )
                            : Container(
                                width: 48,
                                height: 48,
                                color: isDarkMode
                                    ? AppColors.backgroundDark
                                    : const Color(0xFFF3F4F6),
                                child: Icon(Icons.storefront_outlined,
                                    color: mutedColor),
                              ),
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
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            if (addressMeta.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                addressMeta,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    TextStyle(fontSize: 12, color: mutedColor),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (appointment.averageRating > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF262A30),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${appointment.averageRating.toStringAsFixed(1)} ★',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openMaps(context),
                          icon: const Icon(Icons.near_me_outlined, size: 16),
                          label: const Text('Directions'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: titleColor,
                            textStyle: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            side: BorderSide(color: borderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _callSalon(context),
                          icon: const Icon(Icons.phone_outlined, size: 16),
                          label: const Text('Call salon'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: titleColor,
                            textStyle: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            side: BorderSide(color: borderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Card 4: Services & Price breakdown
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Services',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...appointment.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            switch (item.serviceFor?.toLowerCase()) {
                              'female' => Icons.female_rounded,
                              'male' => Icons.male_rounded,
                              _ => Icons.person_outline_rounded,
                            },
                            size: 16,
                            color: const Color(0xFF2E6FA6),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.serviceName,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: titleColor,
                              ),
                            ),
                          ),
                          if ((item.listAmount ?? 0) > item.amount) ...[
                            Text(
                              BookingFormatters.rupees(item.listAmount!),
                              style: TextStyle(
                                fontSize: 12,
                                color: mutedColor,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            BookingFormatters.rupees(item.amount),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 20, thickness: 1, color: borderColor),
                  _PriceRow(
                    label: 'Item total',
                    value: BookingFormatters.rupees(itemSubtotal),
                    labelColor: mutedColor,
                    valueColor: titleColor,
                  ),
                  if (couponDiscount > 0) ...[
                    const SizedBox(height: 6),
                    _PriceRow(
                      label: (appointment.couponCode ?? '').isNotEmpty
                          ? 'Coupon discount (${appointment.couponCode})'
                          : 'Coupon discount',
                      value: '- ${BookingFormatters.rupees(couponDiscount)}',
                      labelColor: mutedColor,
                      valueColor: const Color(0xFF15803D),
                    ),
                  ],
                  if (appointment.gst > 0) ...[
                    const SizedBox(height: 6),
                    _PriceRow(
                      label: 'GST',
                      value: BookingFormatters.rupees(appointment.gst),
                      labelColor: mutedColor,
                      valueColor: titleColor,
                    ),
                  ],
                  if (appointment.platformFee > 0) ...[
                    const SizedBox(height: 6),
                    _PriceRow(
                      label: 'Convenience fee',
                      value: BookingFormatters.rupees(appointment.platformFee),
                      labelColor: mutedColor,
                      valueColor: titleColor,
                    ),
                  ],
                  if (isSplitWallet) ...[
                    const SizedBox(height: 6),
                    _PriceRow(
                      label: 'Paid via GloUp wallet',
                      value: '- ${BookingFormatters.rupees(walletPaid)}',
                      labelColor: mutedColor,
                      valueColor: const Color(0xFF2E6FA6),
                    ),
                  ],
                  Divider(height: 20, thickness: 1, color: borderColor),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isSplitWallet
                            ? 'Paid online'
                            : (walletPaid > 0
                                ? 'Paid via GloUp wallet'
                                : 'Paid online'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      Text(
                        BookingFormatters.rupees(
                          isSplitWallet ? onlinePaid : paid,
                        ),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                        ),
                      ),
                    ],
                  ),
                  if (_isCancelled) ...[
                    const SizedBox(height: 8),
                    _RefundRow(
                      appointment: appointment,
                      mutedColor: mutedColor,
                    ),
                  ],
                ],
              ),
            ),

            if (_isUpcoming) ...[
              const SizedBox(height: 12),
              // Card 5: Cancellation policy
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Free cancellation till $freeCancelUntil',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      CancellationPolicy.bookingDetailsLateNote,
                      style: TextStyle(fontSize: 12, color: mutedColor),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: cardBg,
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: SafeArea(
          top: false,
          child: _isUpcoming
              ? Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: AppSizes.buttonHeightMain,
                        child: OutlinedButton(
                          onPressed: () async {
                            final changed = await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CancelBookingPage(appointment: appointment),
                              ),
                            );
                            if (changed == true && context.mounted) {
                              onChanged?.call();
                              Navigator.of(context).pop(true);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: titleColor,
                            side: BorderSide(color: borderColor, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Cancel booking',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: AppSizes.buttonHeightMain,
                        child: ElevatedButton(
                          onPressed: () async {
                            final changed = await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) => RescheduleBookingPage(
                                    appointment: appointment),
                              ),
                            );
                            if (changed == true && context.mounted) {
                              onChanged?.call();
                              Navigator.of(context).pop(true);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF262A30),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Reschedule',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  width: double.infinity,
                  height: AppSizes.buttonHeightMain,
                  child: ElevatedButton(
                    onPressed: () => _bookAgain(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF262A30),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Book again',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// One step of the progress tracker: a dot with its label underneath, and a
/// line running on to the next dot so the track reads as one joined line.
class _TrackerStep extends StatelessWidget {
  final String label;
  final bool active;
  final bool isCancelled;
  final bool isLast;
  final bool lineAfterActive;
  final Color titleColor;
  final Color mutedColor;

  const _TrackerStep({
    required this.label,
    required this.active,
    this.isCancelled = false,
    this.isLast = false,
    this.lineAfterActive = false,
    required this.titleColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    final dotColor = !active
        ? const Color(0xFFD1D5DB)
        : (isCancelled ? const Color(0xFFC94B38) : const Color(0xFF15803D));
    final lineColor =
        lineAfterActive ? const Color(0xFF15803D) : const Color(0xFFE5E7EB);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 10,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (!isLast)
                Positioned(
                  left: 5,
                  right: 0,
                  top: 4,
                  child: Container(height: 2, color: lineColor),
                ),
              Container(
                width: 10,
                height: 10,
                decoration:
                    BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? titleColor : mutedColor,
          ),
        ),
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  const _PriceRow({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: labelColor)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

/// "Refund ₹1,851 to GloUp wallet · Pending" on a cancelled booking, with the
/// same rule as the Cancelled card in My bookings.
class _RefundRow extends StatelessWidget {
  final AppointmentEntity appointment;
  final Color mutedColor;

  const _RefundRow({required this.appointment, required this.mutedColor});

  @override
  Widget build(BuildContext context) {
    final amount = appointment.refundAmount ?? appointment.payableAmount;
    if (amount <= 0) return const SizedBox.shrink();
    final refunded = appointment.refundStatus?.toLowerCase() == 'approved' ||
        (appointment.refundAmount != null && appointment.refundAmount! > 0);
    final toWallet = appointment.refundToWallet == true ||
        appointment.refundMethod?.toLowerCase() == 'wallet';
    return Row(
      key: const Key('details_refund_row'),
      children: [
        Expanded(
          child: Text(
            'Refund ${BookingFormatters.rupees(amount)} to '
            '${toWallet ? 'GloUp wallet' : 'original method'}',
            style: TextStyle(fontSize: 13, color: mutedColor),
          ),
        ),
        Text(
          refunded ? 'Refunded' : (toWallet ? 'Pending' : 'In 3–5 days'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: refunded ? const Color(0xFF15803D) : const Color(0xFFB45309),
          ),
        ),
      ],
    );
  }
}
