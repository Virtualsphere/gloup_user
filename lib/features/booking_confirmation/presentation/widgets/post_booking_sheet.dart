import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/directions/presentation/pages/salon_route_page.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

/// Data shown once in [PostBookingBottomSheet] when returning Home after booking.
class PostBookingBannerData {
  final String bookingCode;
  final String servicePin;
  final String? customerName;
  final String salonName;
  final String? salonImage;
  final String? salonAddress;
  final double? salonLat;
  final double? salonLng;
  final String? selectedDate;
  final String? selectedTime;
  final String primaryServiceName;
  final int totalServicesCount;

  const PostBookingBannerData({
    required this.bookingCode,
    required this.servicePin,
    this.customerName,
    required this.salonName,
    this.salonImage,
    this.salonAddress,
    this.salonLat,
    this.salonLng,
    this.selectedDate,
    this.selectedTime,
    required this.primaryServiceName,
    required this.totalServicesCount,
  });
}

/// Holds a single one-time post-booking sheet payload so [HomePage] can present
/// it cleanly once when returning from checkout.
class PostBookingStore {
  PostBookingStore._();

  static final ValueNotifier<PostBookingBannerData?> pending =
      ValueNotifier<PostBookingBannerData?>(null);
  static final Set<String> _shownBookingCodes = <String>{};

  static void queue(PostBookingBannerData data) {
    if (_shownBookingCodes.contains(data.bookingCode)) return;
    pending.value = data;
  }

  static PostBookingBannerData? consumeIfPending() {
    final current = pending.value;
    if (current == null) return null;
    pending.value = null;
    if (_shownBookingCodes.contains(current.bookingCode)) return null;
    _shownBookingCodes.add(current.bookingCode);
    return current;
  }
}

/// Modal bottom sheet matching Figma "03c Home — post-booking sheet".
Future<void> showPostBookingBottomSheet(
  BuildContext context, {
  required PostBookingBannerData data,
  required VoidCallback onViewBooking,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) => _PostBookingSheetBody(
      data: data,
      onViewBooking: () {
        Navigator.pop(sheetCtx);
        onViewBooking();
      },
    ),
  );
}

class _PostBookingSheetBody extends StatelessWidget {
  final PostBookingBannerData data;
  final VoidCallback onViewBooking;

  const _PostBookingSheetBody({
    required this.data,
    required this.onViewBooking,
  });

  String _greetingHeadline() {
    String weekday = '';
    if (data.selectedDate != null && data.selectedDate!.isNotEmpty) {
      final dt = DateTime.tryParse(data.selectedDate!);
      if (dt != null) {
        weekday = DateFormat('EEEE').format(dt);
      }
    }
    final firstName = (data.customerName ?? '').trim().split(' ').first;
    if (weekday.isNotEmpty && firstName.isNotEmpty) {
      return 'See you $weekday, $firstName';
    }
    if (weekday.isNotEmpty) {
      return 'See you $weekday';
    }
    if (firstName.isNotEmpty) {
      return 'See you soon, $firstName';
    }
    return 'Booking confirmed';
  }

  String _formattedDateTime() {
    String dateLabel = data.selectedDate ?? '';
    if (data.selectedDate != null && data.selectedDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(data.selectedDate!);
      if (parsed != null) {
        dateLabel = DateFormat('EEE, d MMM').format(parsed);
      }
    }
    final timeLabel = data.selectedTime?.trim() ?? '';
    if (dateLabel.isNotEmpty && timeLabel.isNotEmpty) {
      return '$dateLabel · $timeLabel';
    }
    return dateLabel.isNotEmpty ? dateLabel : timeLabel;
  }

  String _servicesSummary() {
    if (data.totalServicesCount <= 1) return data.primaryServiceName;
    final extra = data.totalServicesCount - 1;
    return '${data.primaryServiceName} + $extra more';
  }

  Future<void> _openDirections(BuildContext context) async {
    final hasCoords = data.salonLat != null &&
        data.salonLng != null &&
        data.salonLat != 0 &&
        data.salonLng != 0;
    // In-app route; the Maps search is only for a salon without a map pin.
    if (hasCoords) {
      await SalonRoutePage.open(
        context,
        salonName: data.salonName,
        salonLat: data.salonLat,
        salonLng: data.salonLng,
        address: data.salonAddress,
      );
      return;
    }
    final uri = hasCoords
        ? Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=${data.salonLat},${data.salonLng}&travelmode=driving',
          )
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${data.salonName} ${data.salonAddress ?? ''}'.trim())}',
          );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF1C2329);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE6EBF0);
    const greenText = Color(0xFF1D8348);
    const greenBg = Color(0xFFD9F2E4);

    final spacedPin =
        data.servicePin.padRight(4, '0').substring(0, 4).split('').join(' ');

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? AppColors.borderDark
                        : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Status badge + circular close button
              Row(
                children: [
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
                      'Booking confirmed',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: greenText,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? AppColors.backgroundDark
                            : const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: titleColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Greeting headline
              Text(
                _greetingHeadline(),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 14),

              // Salon summary card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: sheetBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: data.salonImage != null &&
                              data.salonImage!.isNotEmpty
                          ? Image.network(
                              data.salonImage!,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 48,
                                height: 48,
                                color: const Color(0xFFF1F5F9),
                                child: Icon(
                                  Icons.storefront_outlined,
                                  color: mutedColor,
                                ),
                              ),
                            )
                          : Container(
                              width: 48,
                              height: 48,
                              color: const Color(0xFFF1F5F9),
                              child: Icon(
                                Icons.storefront_outlined,
                                color: mutedColor,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data.salonName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _servicesSummary(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: mutedColor),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formattedDateTime(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: titleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Service PIN: held back until the new partner app can check PINs.
              if (FeatureFlags.partnerV2Ready) ...[
              // Soft-blue Service PIN strip
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF172536)
                      : const Color(0xFFEBF3FA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Service PIN',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    Text(
                      spacedPin,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              ],
              // Directions + View booking buttons
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: () => _openDirections(context),
                        icon: const Icon(Icons.near_me_outlined, size: 16),
                        label: const Text(
                          'Directions',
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
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        onPressed: onViewBooking,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1C2329),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'View booking',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  'Swipe down to dismiss · shows once per booking',
                  style: TextStyle(fontSize: 11.5, color: mutedColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
