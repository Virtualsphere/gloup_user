import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// Price of the category's service at a salon: "Haircut from ₹99 ~~₹149~~".
class CategoryServicePrice {
  final String name;
  final num price;

  /// List price, only when higher than [price].
  final num? mrp;

  const CategoryServicePrice(this.name, this.price, this.mrp);

  static const Map<String, List<String>> _categoryAliases = {
    'haircut': ['haircut', 'haircuts', 'hair cut', 'hair cutting', 'trim'],
    'beard': ['beard', 'shave', 'trim'],
    'facial': ['facial', 'facials', 'skin', 'cleanup', 'clean up', 'detan'],
    'nails': ['nail', 'nails', 'manicure', 'pedicure'],
    'massage': ['massage', 'spa', 'head massage'],
    'makeup': ['makeup', 'bridal', 'glam'],
    'styling': ['styling', 'hair spa', 'hair color', 'hair colour', 'keratin', 'botox'],
    'threading': ['threading', 'eyebrow', 'wax', 'waxing'],
  };

  /// 2 when the service name itself is the category ("Men's haircut"), 1 when
  /// only its partner category matches ("Hair wash" filed under Haircut), 0
  /// when unrelated.
  static int _matchScore(
    String serviceName,
    String serviceCatName,
    String wanted,
  ) {
    if (wanted.isEmpty || wanted == 'all') return 2;
    final cleanSvc = serviceName.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final cleanCat = serviceCatName.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final aliases = _categoryAliases[wanted] ?? const <String>[];
    final rawSvc = serviceName.toLowerCase();
    if (cleanSvc.contains(wanted) || aliases.any(rawSvc.contains)) return 2;
    final rawCat = serviceCatName.toLowerCase();
    if (cleanCat.isNotEmpty &&
            (cleanCat.contains(wanted) || wanted.contains(cleanCat)) ||
        aliases.any(rawCat.contains)) {
      return 1;
    }
    return 0;
  }

  /// Finds the salon's service matching [categoryName]; falls back to the
  /// headline service only when none matches. Null when the salon lists no price.
  static CategoryServicePrice? forSalon(
    SalonEntity salon,
    String categoryName,
  ) {
    final wanted = categoryName.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    num? asNum(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

    // Cheapest service that is the category itself; only if there is none,
    // the cheapest filed under it.
    CategoryServicePrice? best;
    var bestScore = 0;
    for (final s in salon.dynamicServices ?? const <Map<String, dynamic>>[]) {
      final name = (s['name']?.toString() ?? '').trim();
      final catName = s['categoryName']?.toString() ?? '';
      final score = _matchScore(name, catName, wanted);
      if (score == 0 || score < bestScore) continue;
      final list = asNum(s['price']);
      final offer = asNum(s['discountedPrice']) ?? list;
      if (offer == null) continue;
      if (best == null || score > bestScore || offer < best.price) {
        bestScore = score;
        best = CategoryServicePrice(
          name,
          offer,
          list != null && list > offer ? list : null,
        );
      }
    }
    if (best != null) return best;

    if (salon.servicePrice != null && (salon.serviceName ?? '').isNotEmpty) {
      return CategoryServicePrice(
          salon.serviceName!, salon.servicePrice!, null);
    }
    return null;
  }
}

/// Category page row matching Figma `5-2` (`05 Category page`):
/// square photo with bottom-left offer badge, name, inline dark pill rating
/// + compact count/distance, neighborhood · gender, dotted divider, two-line
/// price stack, and Book CTA.
class CategorySalonRow extends StatelessWidget {
  final SalonEntity salon;
  final String categoryName;
  final VoidCallback onTap;
  final VoidCallback onBook;

  const CategorySalonRow({
    super.key,
    required this.salon,
    required this.categoryName,
    required this.onTap,
    required this.onBook,
  });

  static String _rupees(num v) => BookingFormatters.rupees(v);

  static String _compactReviews(int count) {
    if (count >= 1000) {
      final k = count / 1000.0;
      final s = k.toStringAsFixed(1);
      return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}k';
    }
    return '$count';
  }

  static String? _formatGender(String? raw) {
    final g = (raw ?? '').trim().toLowerCase();
    if (g.isEmpty) return null;
    if (g.contains('male') && !g.contains('female')) return 'Men';
    if (g.contains('female')) return 'Women';
    if (g.contains('unisex')) return 'Unisex';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : HomeDesignTokens.surface;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final textHint =
        isDark ? AppColors.textHintDark : HomeDesignTokens.textHint;
    final dividerColor =
        isDark ? AppColors.borderDark : HomeDesignTokens.border;

    final image =
        salon.images.isNotEmpty ? salon.images.first : salon.salonImage;
    final price = CategoryServicePrice.forSalon(salon, categoryName);
    final meta = <String>[
      if (salon.reviewCount > 0) _compactReviews(salon.reviewCount),
      if (salon.distance > 0) '${salon.distance.toStringAsFixed(1)} km',
    ].join(' · ');

    final genderLabel = _formatGender(salon.salonType);
    final neighborhood = salon.displayAddress.trim();
    final locationGender = [
      if (neighborhood.isNotEmpty) neighborhood,
      if (genderLabel != null) genderLabel,
    ].join(' · ');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: isDark ? null : HomeDesignTokens.salonCardShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: SizedBox(
                    width: 104.w,
                    height: 104.w,
                    child: SalonNetworkImage(
                      imageUrl: image,
                      width: 104.w,
                      height: 104.w,
                      showErrorLabel: false,
                      logTag: 'CategorySalonRow',
                    ),
                  ),
                ),
                if (salon.offerBadge != null)
                  Positioned(
                    left: 6.w,
                    bottom: 6.h,
                    child: Container(
                      key: const Key('row_offer_badge'),
                      padding:
                          EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: HomeDesignTokens.offerBadgeBg,
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text(
                        salon.offerBadge!.label,
                        style: GoogleFonts.inter(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w700,
                          color: HomeDesignTokens.offerBadgeText,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    salon.salonName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 15.5.sp,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  if (salon.reviewCount > 0 || meta.isNotEmpty) ...[
                    SizedBox(height: 5.h),
                    Row(
                      children: [
                        if (salon.reviewCount > 0) ...[
                          Container(
                            key: const Key('row_rating_pill'),
                            padding: EdgeInsets.symmetric(
                                horizontal: 7.w, vertical: 2.5.h),
                            decoration: BoxDecoration(
                              color: HomeDesignTokens.ratingPillBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  salon.rating.toStringAsFixed(1),
                                  style: GoogleFonts.inter(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w700,
                                    color: HomeDesignTokens.ratingPillText,
                                  ),
                                ),
                                SizedBox(width: 2.w),
                                Icon(Icons.star_rounded,
                                    size: 11.w, color: Colors.white),
                              ],
                            ),
                          ),
                          if (meta.isNotEmpty) SizedBox(width: 6.w),
                        ],
                        if (meta.isNotEmpty)
                          Expanded(
                            child: Text(
                              meta,
                              key: const Key('row_meta'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.sp,
                                color: textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (locationGender.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      locationGender,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        color: textSecondary,
                      ),
                    ),
                  ],
                  SizedBox(height: 8.h),
                  _DottedDivider(color: dividerColor),
                  SizedBox(height: 8.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: price == null
                            ? const SizedBox.shrink()
                            : Column(
                                key: const Key('row_price'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    // Figma 05: "Haircut from", the category,
                                    // not the partner's long service name.
                                    '${categoryName.trim().isEmpty || categoryName.toLowerCase() == 'all' ? price.name : categoryName.trim()} from',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.sp,
                                      color: textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text.rich(
                                    TextSpan(children: [
                                      TextSpan(
                                        text: _rupees(price.price),
                                        style: GoogleFonts.inter(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      if (price.mrp != null)
                                        TextSpan(
                                          text: '  ${_rupees(price.mrp!)}',
                                          style: GoogleFonts.inter(
                                            fontSize: 12.sp,
                                            color: textHint,
                                            decoration:
                                                TextDecoration.lineThrough,
                                          ),
                                        ),
                                    ]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                      ),
                      SizedBox(width: 8.w),
                      SizedBox(
                        height: 36.h,
                        child: ElevatedButton(
                          key: const Key('row_book'),
                          onPressed: onBook,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark
                                ? AppColors.primaryDarkTheme
                                : HomeDesignTokens.textPrimary,
                            foregroundColor: isDark
                                ? AppColors.onPrimaryDarkTheme
                                : Colors.white,
                            elevation: 0,
                            padding: EdgeInsets.symmetric(horizontal: 18.w),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            textStyle: GoogleFonts.inter(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Book'),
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
    );
  }
}

class _DottedDivider extends StatelessWidget {
  final Color color;

  const _DottedDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        if (!width.isFinite || width <= 0) return const SizedBox.shrink();
        const dashWidth = 3.0;
        const dashGap = 3.0;
        final count = (width / (dashWidth + dashGap)).floor().clamp(1, 120);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(width: dashWidth, height: 1, color: color),
          ),
        );
      },
    );
  }
}
