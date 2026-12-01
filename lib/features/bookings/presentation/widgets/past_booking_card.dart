import 'package:flutter/material.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// Card matching Figma "22b My bookings — Past".
class PastBookingCard extends StatelessWidget {
  final AppointmentEntity appointment;
  final double? overrideUserRating;
  final bool canRate;
  final ValueChanged<int> onRate;
  final VoidCallback onBookAgain;
  final VoidCallback onTapCard;

  const PastBookingCard({
    super.key,
    required this.appointment,
    this.overrideUserRating,
    required this.canRate,
    required this.onRate,
    required this.onBookAgain,
    required this.onTapCard,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF1B1E23);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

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

    final effectiveRating = overrideUserRating ?? appointment.userRating;
    final dateAndTime =
        '${BookingFormatters.shortDate(appointment.bookingDate)} · ${BookingFormatters.formatTime(appointment.slotFrom)} · Completed';

    return InkWell(
      onTap: onTapCard,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: hasImage
                      ? SizedBox(
                          width: 52,
                          height: 52,
                          child: SalonNetworkImage(
                            imageUrl: imageUrl,
                            height: 52,
                            logTag: 'PastBookingCard',
                          ),
                        )
                      : Container(
                          width: 52,
                          height: 52,
                          color: isDarkMode
                              ? AppColors.backgroundDark
                              : const Color(0xFFF4F5F7),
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
                          Text(
                            BookingFormatters.rupees(appointment.payableAmount),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        dateAndTime,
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
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 1, color: borderColor),
            const SizedBox(height: 10),
            Row(
              children: [
                if (effectiveRating > 0) ...[
                  Text(
                    'You rated',
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1E23),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${effectiveRating.round()} ★',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ] else if (canRate) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      5,
                      (index) => GestureDetector(
                        onTap: () => onRate(index + 1),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: Icon(
                            Icons.star_rounded,
                            size: 18,
                            color: isDarkMode
                                ? AppColors.borderDark
                                : const Color(0xFFD1D5DB),
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else
                  Text(
                    'Completed',
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                const Spacer(),
                if (effectiveRating <= 0 && canRate) ...[
                  GestureDetector(
                    onTap: () => onRate(0),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 2,
                        horizontal: 2,
                      ),
                      child: Text(
                        'Rate',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                GestureDetector(
                  onTap: onBookAgain,
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: Text(
                      'Book again',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
