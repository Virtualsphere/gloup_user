import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_event.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/widgets/login_bottom_sheet.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// Salon card for the Home list (Figma 03 Home): 18 radius white card with a
/// soft shadow, a 180 high image carrying the promoted tag, offer badge and
/// heart, and a text block (12 / 14 / 14 / 14 padding) with name, rating pill,
/// services, ratings count and distance.
class HomeSalonCard extends StatelessWidget {
  final SalonEntity salon;
  final VoidCallback onTap;

  const HomeSalonCard({super.key, required this.salon, required this.onTap});

  static const int maxServicesShown = 3;

  /// 950 -> "950", 2100 -> "2.1k", 12000 -> "12k".
  static String compactCount(int n) {
    if (n < 1000) return '$n';
    final k = n / 1000;
    return k >= 10 || k == k.roundToDouble()
        ? '${k.round()}k'
        : '${k.toStringAsFixed(1)}k';
  }

  /// Main type for a partner category or service name ("Hair cut -M" -> Hair),
  /// or null for things that are not a type ("Combo Offers", "Featured").
  static String? salonType(String raw) {
    final n = raw.toLowerCase();
    bool has(List<String> words) => words.any(n.contains);
    if (has(['makeup', 'make-up', 'bridal'])) return 'Makeup';
    if (has(['nail', 'manicure', 'pedicure'])) return 'Nails';
    if (has(['massage', 'spa'])) {
      // "Hair spa" is a hair service.
      return n.contains('hair') ? 'Hair' : 'Spa';
    }
    if (has(['facial', 'clean', 'bleach', 'tan', 'skin', 'glow'])) {
      return 'Skin';
    }
    if (has(['shave', 'beard', 'trim'])) return 'Beard';
    if (has(['wax', 'thread'])) return 'Waxing';
    if (has(['hair', 'cut', 'styl', 'colour', 'color', 'keratin'])) {
      return 'Hair';
    }
    return null;
  }

  /// Fixed order, so a salon reads the same on Home, Search and its own page.
  static const List<String> typeOrder = [
    'Hair',
    'Beard',
    'Skin',
    'Spa',
    'Makeup',
    'Nails',
    'Waxing',
  ];

  /// "Hair · Skin · Spa" from partner category or service names, in
  /// [typeOrder]; anything that is not a type is dropped.
  static String typesLine(Iterable<String> raw, {int max = maxServicesShown}) {
    final found = raw.map(salonType).whereType<String>().toSet();
    return typeOrder.where(found.contains).take(max).join(' · ');
  }

  /// "Hair · Skin · Spa": the salon's main types, never long service names.
  /// Empty when the salon lists nothing recognisable.
  static String servicesLine(SalonEntity salon) {
    var line = typesLine(salon.categories);
    if (line.isEmpty) {
      line = typesLine([
        for (final s in salon.dynamicServices ?? const <Map<String, dynamic>>[])
          ...[s['categoryName']?.toString() ?? '', s['name']?.toString() ?? ''],
      ]);
    }
    if (line.isEmpty) line = typesLine([salon.serviceName ?? '']);
    return line;
  }

  /// Formats raw backend `store_type` values (`Male only`, `female`, etc.).
  static String? formatGenderLabel(String? raw) {
    final normalized = raw?.toLowerCase().trim() ?? '';
    if (normalized.isEmpty) return null;
    if (normalized.contains('unisex')) return 'Unisex';
    if (normalized.contains('female') || normalized == 'women') return 'Women';
    if (normalized.contains('male') || normalized == 'men') return 'Men';
    return null;
  }

  /// "1.2 km · Anna Nagar · Unisex"; parts are dropped when unknown.
  static String distanceLine(SalonEntity salon) {
    final gender = formatGenderLabel(salon.salonType);
    final parts = <String>[
      if (salon.distance > 0) '${salon.distance.toStringAsFixed(1)} km',
      if (salon.displayAddress.trim().isNotEmpty) salon.displayAddress.trim(),
      if (gender != null) gender,
    ];
    return parts.join(' · ');
  }

  void _toggleFavorite(BuildContext context, bool isFavorite) {
    if (!LocalStorageService.isLoggedIn) {
      LoginBottomSheet.show(context);
      return;
    }
    context.read<FavoritesBloc>().add(
          ToggleFavoriteEvent(int.tryParse(salon.id) ?? 0, isFavorite),
        );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final storeId = int.tryParse(salon.id) ?? 0;
    final image =
        salon.images.isNotEmpty ? salon.images.first : salon.salonImage;
    final services = servicesLine(salon);
    final distance = distanceLine(salon);
    final radius = BorderRadius.circular(HomeDesignTokens.cardRadius.r);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
          borderRadius: radius,
          boxShadow: isDark ? null : HomeDesignTokens.salonCardShadow,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 180.h,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFEEF5FC), Color(0xFFCFE2F3)],
                        ),
                      ),
                    ),
                    SalonNetworkImage(
                      imageUrl: image,
                      height: 180.h,
                      showErrorLabel: false,
                      logTag: 'HomeSalonCard',
                    ),
                    if (salon.isPremium)
                      Positioned(
                        top: 12.h,
                        left: 12.w,
                        child: _PromotedTag(key: const Key('promoted_tag')),
                      ),
                    if (salon.offerBadge != null)
                      Positioned(
                        left: 0,
                        bottom: 14.h,
                        child: _OfferBadge(
                          key: const Key('offer_badge'),
                          label: salon.offerBadge!.label,
                        ),
                      ),
                    Positioned(
                      top: 12.h,
                      right: 12.w,
                      child: BlocBuilder<FavoritesBloc, FavoritesState>(
                        builder: (context, favorites) {
                          final isFavorite =
                              favorites.isFavorite(storeId, salon.isFavorite);
                          return GestureDetector(
                            key: const Key('favorite_button'),
                            onTap: () => _toggleFavorite(context, isFavorite),
                            child: Container(
                              width: 34.w,
                              height: 34.w,
                              decoration: const BoxDecoration(
                                color: Color(0xEBFFFFFF),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 18.w,
                                color: isFavorite
                                    ? Colors.red
                                    : HomeDesignTokens.textPrimary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 14.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            salon.salonName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 16.sp,
                              height: 22 / 16,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : HomeDesignTokens.textPrimary,
                            ),
                          ),
                        ),
                        if (salon.reviewCount > 0) ...[
                          SizedBox(width: 8.w),
                          _RatingPill(rating: salon.rating),
                        ],
                      ],
                    ),
                    if (services.isNotEmpty || salon.reviewCount > 0)
                      Padding(
                        padding: EdgeInsets.only(top: 3.h),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                services,
                                key: const Key('services_line'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _meta(isDark),
                              ),
                            ),
                            if (salon.reviewCount > 0) ...[
                              SizedBox(width: 8.w),
                              Text(
                                salon.reviewCount == 1
                                    ? '1 rating'
                                    : '${compactCount(salon.reviewCount)} ratings',
                                key: const Key('rating_count'),
                                style: _meta(isDark),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (distance.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 3.h),
                        child: Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                size: 13.w,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : HomeDesignTokens.textSecondary),
                            SizedBox(width: 4.w),
                            Expanded(
                              child: Text(
                                distance,
                                key: const Key('distance_line'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _meta(isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (salon.nextSlot?.trim().isNotEmpty ?? false) ...[
                      SizedBox(height: 10.h),
                      _DashedDivider(
                        color: isDark
                            ? AppColors.borderDark
                            : HomeDesignTokens.border,
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        key: const Key('next_slot_row'),
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 13.w,
                            color: HomeDesignTokens.accentBlue,
                          ),
                          SizedBox(width: 5.w),
                          Expanded(
                            child: Text(
                              'Next slot ${salon.nextSlot!.trim()}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.sp,
                                height: 16 / 12,
                                fontWeight: FontWeight.w600,
                                color: HomeDesignTokens.accentBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 13 / 400, line height 18, secondary grey: services, ratings, distance.
  static TextStyle _meta(bool isDark) => GoogleFonts.inter(
        fontSize: 13.sp,
        height: 18 / 13,
        color: isDark
            ? AppColors.textSecondaryDark
            : HomeDesignTokens.textSecondary,
      );
}

/// White 92% tag, 6 radius, 8 horizontal padding, 11 / 600 grey text.
class _PromotedTag extends StatelessWidget {
  const _PromotedTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22.h,
      padding: EdgeInsets.symmetric(horizontal: 8.w),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xEBFFFFFF),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        'Promoted',
        style: GoogleFonts.inter(
          fontSize: 11.sp,
          height: 1,
          fontWeight: FontWeight.w600,
          color: HomeDesignTokens.textSecondary,
        ),
      ),
    );
  }
}

/// Dashed horizontal divider matching Figma `1px dashed #E4E7EB`.
class _DashedDivider extends StatelessWidget {
  final Color color;

  const _DashedDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedLinePainter(color: color),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashSpace = 3.0;
    var x = 0.0;
    while (x < size.width) {
      final end = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, 0.5), Offset(end, 0.5), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) => oldDelegate.color != color;
}

/// Dark badge flush with the image's left edge: 26 high, 8 radius on the right,
/// 12 / 10 padding, 5 gap, 12 / 700 white text.
class _OfferBadge extends StatelessWidget {
  final String label;

  const _OfferBadge({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26.h,
      padding: EdgeInsets.only(left: 12.w, right: 10.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.offerBadgeBg,
        borderRadius: BorderRadius.horizontal(right: Radius.circular(8.r)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_offer_outlined,
              size: 13.w, color: HomeDesignTokens.offerBadgeText),
          SizedBox(width: 5.w),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12.sp,
              height: 1,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.offerBadgeText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark pill: 22 high, 7 radius, 7 padding, 3 gap, "4.7" 12 / 700 and a star.
class _RatingPill extends StatelessWidget {
  final double rating;

  const _RatingPill({required this.rating});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('rating_pill'),
      height: 22.h,
      padding: EdgeInsets.symmetric(horizontal: 7.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.ratingPillBg,
        borderRadius: BorderRadius.circular(7.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            rating.toStringAsFixed(1),
            style: GoogleFonts.inter(
              fontSize: 12.sp,
              height: 1,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.ratingPillText,
            ),
          ),
          SizedBox(width: 3.w),
          Icon(Icons.star_rounded,
              size: 12.w, color: HomeDesignTokens.ratingPillText),
        ],
      ),
    );
  }
}
