import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';

/// Floating post-visit rating prompt shown above the Home bottom navigation bar
/// (Figma section `09 · After the service` — `03b Home — rate prompt`).
class HomeRatePromptBanner extends StatelessWidget {
  final PendingReview pendingReview;
  final VoidCallback onRate;
  final VoidCallback onDismiss;

  const HomeRatePromptBanner({
    super.key,
    required this.pendingReview,
    required this.onRate,
    required this.onDismiss,
  });

  String _subtitleText() {
    final name = pendingReview.storeName.trim().isNotEmpty
        ? pendingReview.storeName.trim()
        : 'Recent salon visit';
    final count = pendingReview.serviceCount;
    if (count > 0) {
      return '$name · $count ${count == 1 ? 'service' : 'services'}';
    }
    final rawDate = pendingReview.bookingDate?.trim() ?? '';
    if (rawDate.isNotEmpty) {
      return '$name · ${BookingFormatters.shortDate(rawDate)}';
    }
    return name;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg =
        isDark ? const Color(0xFF1D2632) : const Color(0xFFEDF5FC);
    final borderColor =
        isDark ? const Color(0xFF314459) : const Color(0xFFD0E3F5);
    final titleColor =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final subColor =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final buttonBg =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final buttonFg =
        isDark ? HomeDesignTokens.textPrimary : Colors.white;

    final imageUrl = ImageUrlResolver.resolveStoreImage(
      path: pendingReview.primaryImagePath,
      storeId: pendingReview.storeId.toString(),
      imageBaseUrl: ApiRoutes.imageBaseUrl,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: surfaceBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: HomeDesignTokens.salonCardShadow,
      ),
      child: Row(
        children: [
          _SalonThumbnail(imageUrl: imageUrl, isDark: isDark),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How was your visit?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _subtitleText(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: subColor,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: buttonBg,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: onRate,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Text(
                  'RATE',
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
            onTap: onDismiss,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: subColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SalonThumbnail extends StatelessWidget {
  final String imageUrl;
  final bool isDark;

  const _SalonThumbnail({required this.imageUrl, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final fallbackBg = isDark ? AppColors.surfaceDark : Colors.white;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 40,
        height: 40,
        color: fallbackBg,
        child: imageUrl.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _placeholder(),
                placeholder: (_, __) => _placeholder(),
              )
            : _placeholder(),
      ),
    );
  }

  Widget _placeholder() {
    return Icon(
      Icons.storefront_rounded,
      size: 20,
      color: isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textHint,
    );
  }
}
