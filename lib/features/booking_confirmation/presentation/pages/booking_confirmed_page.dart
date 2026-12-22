import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/features/booking_confirmation/domain/utils/booking_price_calculator.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/booking_confirmed_route_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_booking_summary_card.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:url_launcher/url_launcher.dart';

/// Args passed to [BookingConfirmedPage] after backend payment verification.
class BookingConfirmedArgs {
  final String bookingCode;
  final String servicePin;
  final String salonName;
  final String? salonImage;
  final String? salonAddress;
  final String? salonPhone;
  final double? salonLat;
  final double? salonLng;
  final double? userLat;
  final double? userLng;
  final String? selectedDate;
  final String? selectedTime;
  final String? selectedTimeSlot;
  final String? stylistName;
  final String? customerName;
  final String? customerPhone;
  final List<Map<String, dynamic>> services;
  final List<Map<String, dynamic>> optionalServices;
  final double salonDiscount;
  final double couponDiscount;
  final String? couponCode;
  final double gstAmount;
  final double platformFee;
  final double totalPaid;
  final String paymentMethodLabel;
  final DateTime paidAt;

  const BookingConfirmedArgs({
    required this.bookingCode,
    required this.servicePin,
    required this.salonName,
    this.salonImage,
    this.salonAddress,
    this.salonPhone,
    this.salonLat,
    this.salonLng,
    this.userLat,
    this.userLng,
    this.selectedDate,
    this.selectedTime,
    this.selectedTimeSlot,
    this.stylistName,
    this.customerName,
    this.customerPhone,
    required this.services,
    this.optionalServices = const [],
    this.salonDiscount = 0,
    this.couponDiscount = 0,
    this.couponCode,
    this.gstAmount = 0,
    this.platformFee = 3,
    required this.totalPaid,
    this.paymentMethodLabel = 'Razorpay · UPI / Card',
    required this.paidAt,
  });
}

/// Full-screen "Booking confirmed" screen matching Figma section 07 (node 71-2).
class BookingConfirmedPage extends StatelessWidget {
  final BookingConfirmedArgs args;
  final VoidCallback onViewMyBooking;
  final VoidCallback onBackToHome;

  const BookingConfirmedPage({
    super.key,
    required this.args,
    required this.onViewMyBooking,
    required this.onBackToHome,
  });

  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  static String _rupees(num value) => '₹${_inrFormat.format(value.round())}';

  String _maskedPhone(String? phone) {
    final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      final ten = digits.substring(digits.length - 10);
      return '+91 ${ten.substring(0, 2)}xxxxxxx${ten.substring(8)}';
    }
    return 'your registered number';
  }

  String _formattedDateTime() {
    String dateLabel = args.selectedDate ?? '';
    if (args.selectedDate != null && args.selectedDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(args.selectedDate!);
      if (parsed != null) {
        dateLabel = DateFormat('EEE, d MMM').format(parsed);
      }
    }
    String timeLabel = args.selectedTime?.trim() ?? '';
    if (timeLabel.isEmpty &&
        args.selectedTimeSlot != null &&
        args.selectedTimeSlot!.isNotEmpty) {
      timeLabel = args.selectedTimeSlot!.split('-').first.trim();
    }
    if (dateLabel.isNotEmpty && timeLabel.isNotEmpty) {
      return '$dateLabel · $timeLabel';
    }
    return dateLabel.isNotEmpty ? dateLabel : timeLabel;
  }

  String _salonAddressWithDistance() {
    final base = args.salonAddress?.trim() ?? '';
    if (args.userLat != null &&
        args.userLng != null &&
        args.salonLat != null &&
        args.salonLng != null &&
        args.salonLat != 0 &&
        args.salonLng != 0) {
      final km = Geolocator.distanceBetween(
            args.userLat!,
            args.userLng!,
            args.salonLat!,
            args.salonLng!,
          ) /
          1000.0;
      final distStr = '${km.toStringAsFixed(1)} km';
      return base.isNotEmpty ? '$base · $distStr' : distStr;
    }
    return base;
  }

  Future<void> _callSalon() async {
    final phone = args.salonPhone?.trim() ?? '';
    if (phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : const Color(0xFFF4F7FA);
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE6EBF0);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF1C2329);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    const blueText = Color(0xFF1D6FD6);
    const greenText = Color(0xFF1D8348);
    const greenBg = Color(0xFFD9F2E4);

    final digits = args.servicePin.padRight(4, '0').substring(0, 4).split('');
    final totalMins = ReviewBookingSummaryCard.totalDurationMinutes(args.services);
    final totalSavings = args.salonDiscount + args.couponDiscount;
    final paidStamp = DateFormat('d MMM, h:mm a').format(args.paidAt.toLocal());
    final addressWithDist = _salonAddressWithDistance();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBackToHome();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Top close button + hero checkmark
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, right: 12),
                    child: IconButton(
                      onPressed: onBackToHome,
                      icon: Icon(Icons.close_rounded,
                          color: titleColor, size: 24),
                      tooltip: 'Back to home',
                    ),
                  ),
                ),
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE5F0FB),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Color(0xFF1C2329),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Booking confirmed',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    "Your appointment is all set. We've sent the details to ${_maskedPhone(args.customerPhone)}",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: mutedColor,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Service PIN: held back until the new partner app can check PINs.
                if (FeatureFlags.partnerV2Ready) ...[
                // Start your service with PIN box
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? const Color(0xFF172536)
                        : const Color(0xFFEBF3FA),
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
                          ...digits.map(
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
                const SizedBox(height: 14),

                ],
                // Booking ID, Date, Salon, Services & Payment summary card
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(16),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // BOOKING ID + Confirmed pill
                      Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BOOKING ID',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: mutedColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Text(
                                    args.bookingCode,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: titleColor,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () {
                                      Clipboard.setData(
                                          ClipboardData(text: args.bookingCode));
                                      CustomToast.showSuccess(
                                        context,
                                        'Booking ID copied',
                                      );
                                    },
                                    child: Icon(
                                      Icons.copy_outlined,
                                      size: 15,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: greenBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Confirmed',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: greenText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Date & Time row
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBF3FA),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.calendar_today_outlined,
                              size: 17,
                              color: blueText,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _formattedDateTime(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  totalMins > 0
                                      ? '$totalMins min · please arrive 10 min early'
                                      : 'Please arrive 10 min early',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Salon location & call button row
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? AppColors.backgroundDark
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: mutedColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  args.salonName,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: titleColor,
                                  ),
                                ),
                                if (addressWithDist.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    addressWithDist,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (args.salonPhone != null &&
                              args.salonPhone!.trim().isNotEmpty) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _callSalon,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? AppColors.backgroundDark
                                      : const Color(0xFFF1F5F9),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.phone_outlined,
                                  size: 17,
                                  color: titleColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1, color: borderColor),
                      ),

                      // SERVICES BOOKED · N
                      Text(
                        'SERVICES BOOKED · ${args.services.length}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...args.services.map((service) {
                        final name = service['name'] as String? ?? 'Service';
                        final duration = (service['duration'] as String?) ?? '';
                        final price =
                            BookingPriceCalculator.sellingPriceOf(service);
                        final subParts = <String>[
                          if (duration.isNotEmpty) duration,
                          if (args.stylistName != null &&
                              args.stylistName!.trim().isNotEmpty)
                            args.stylistName!.trim(),
                        ];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: titleColor,
                                      ),
                                    ),
                                    if (subParts.isNotEmpty)
                                      Text(
                                        subParts.join(' · '),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: mutedColor,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _rupees(price),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: titleColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      if (args.couponDiscount > 0) ...[
                        _MiniPriceRow(
                          label: args.couponCode != null &&
                                  args.couponCode!.isNotEmpty
                              ? 'Coupon ${args.couponCode}'
                              : 'Coupon discount',
                          value: '−${_rupees(args.couponDiscount)}',
                          labelColor: mutedColor,
                          valueColor: greenText,
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (args.gstAmount > 0) ...[
                        _MiniPriceRow(
                          label: 'GST (5%)',
                          value: _rupees(args.gstAmount),
                          labelColor: mutedColor,
                          valueColor: mutedColor,
                        ),
                        const SizedBox(height: 6),
                      ],
                      _MiniPriceRow(
                        label: 'Platform fee',
                        value: _rupees(args.platformFee),
                        labelColor: mutedColor,
                        valueColor: mutedColor,
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: borderColor),
                      ),

                      // Payment footer
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_rupees(args.totalPaid)} paid',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    args.paymentMethodLabel,
                                    paidStamp,
                                    if (totalSavings > 0)
                                      'saved ${_rupees(totalSavings)}',
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: greenBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Payment successful',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: greenText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Getting there / Route preview card
                BookingConfirmedRouteCard(
                  salonName: args.salonName,
                  salonAddress: args.salonAddress,
                  selectedDate: args.selectedDate,
                  selectedTime: args.selectedTime ?? args.selectedTimeSlot,
                  userLat: args.userLat,
                  userLng: args.userLng,
                  salonLat: args.salonLat,
                  salonLng: args.salonLng,
                ),
                if (args.optionalServices.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _BeforeYourVisitSection(
                    salonName: args.salonName,
                    salonImage: args.salonImage,
                    services: args.optionalServices,
                    titleColor: titleColor,
                    mutedColor: mutedColor,
                    cardBg: cardBg,
                    borderColor: borderColor,
                    onCallSalon: args.salonPhone != null &&
                            args.salonPhone!.trim().isNotEmpty
                        ? _callSalon
                        : null,
                  ),
                ],
                const SizedBox(height: 22),

                // Primary & secondary actions
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: onViewMyBooking,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1C2329),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'View my booking',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: onBackToHome,
                        child: Text(
                          'Back to home',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: mutedColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BeforeYourVisitSection extends StatelessWidget {
  final String salonName;
  final String? salonImage;
  final List<Map<String, dynamic>> services;
  final Color titleColor;
  final Color mutedColor;
  final Color cardBg;
  final Color borderColor;
  final VoidCallback? onCallSalon;

  const _BeforeYourVisitSection({
    required this.salonName,
    this.salonImage,
    required this.services,
    required this.titleColor,
    required this.mutedColor,
    required this.cardBg,
    required this.borderColor,
    this.onCallSalon,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'Before your visit',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  'At salon',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 108,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: services.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final service = services[index];
              final name = service['name'] as String? ?? 'Service';
              final duration = (service['duration'] as String?) ?? '';
              final discount = (service['discountPercentage'] as String?) ?? '';
              final price = BookingPriceCalculator.sellingPriceOf(service);
              final priceStr = BookingConfirmedPage._rupees(price);

              return GestureDetector(
                onTap: onCallSalon,
                child: Container(
                  width: 274,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                    boxShadow: isDarkMode
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x080F172A),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: salonImage != null && salonImage!.isNotEmpty
                            ? Image.network(
                                salonImage!,
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _AddonThumb(
                                    mutedColor: mutedColor,
                                    isDarkMode: isDarkMode),
                              )
                            : _AddonThumb(
                                mutedColor: mutedColor, isDarkMode: isDarkMode),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              discount.isNotEmpty
                                  ? '$salonName · $discount OFF'
                                  : salonName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10.5, color: mutedColor),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$name · $priceStr',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              duration.isNotEmpty
                                  ? 'Ask reception to add ($duration)'
                                  : 'Available to add at reception',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: mutedColor),
                            ),
                            const SizedBox(height: 4),
                            if (onCallSalon != null)
                              const Text(
                                'Ask salon',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1D6FD6),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AddonThumb extends StatelessWidget {
  final Color mutedColor;
  final bool isDarkMode;

  const _AddonThumb({required this.mutedColor, required this.isDarkMode});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      color: isDarkMode ? AppColors.backgroundDark : const Color(0xFFEAF2FC),
      child: Icon(Icons.spa_outlined, size: 24, color: mutedColor),
    );
  }
}

class _MiniPriceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  const _MiniPriceRow({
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
        Text(label, style: TextStyle(fontSize: 12.5, color: labelColor)),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
