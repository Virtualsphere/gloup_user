import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/home/presentation/widgets/home_salon_card.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// Favorites list card (Figma 67-2): rounded thumbnail, name, dark rating pill
/// with compact rating count, "services · distance", area/offer footer, and a
/// circular pale-blue heart button to remove.
///
/// Collapses with an animation once [removed] flips to true, so removing a
/// favourite does not make the list jump.
class FavoriteSalonCard extends StatelessWidget {
  final SalonEntity salon;
  final bool removed;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const FavoriteSalonCard({
    super.key,
    required this.salon,
    required this.onTap,
    required this.onRemove,
    this.removed = false,
  });

  /// "Hair · Skin · Spa · 1.2 km", dropping parts that are unknown.
  static String detailLine(SalonEntity salon) {
    var services = HomeSalonCard.servicesLine(salon);
    if (services.isEmpty && salon.categories.isNotEmpty) {
      services = salon.categories
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .take(HomeSalonCard.maxServicesShown)
          .join(' · ');
    }
    final km =
        salon.distance > 0 ? '${salon.distance.toStringAsFixed(1)} km' : '';
    return [services, km].where((p) => p.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final image =
        salon.images.isNotEmpty ? salon.images.first : salon.salonImage;
    final detail = detailLine(salon);
    final area = salon.displayAddress.trim();

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: removed ? 0 : 1,
        child: removed
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: GestureDetector(
                  onTap: onTap,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: HomeDesignTokens.surface,
                      borderRadius: BorderRadius.circular(16.r),
                      boxShadow: HomeDesignTokens.salonCardShadow,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12.r),
                          child: Container(
                            width: 90.w,
                            height: 96.h,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xFFEEF5FC), Color(0xFFDCEBFA)],
                              ),
                            ),
                            child: SalonNetworkImage(
                              imageUrl: image,
                              width: 90.w,
                              height: 96.h,
                              showErrorLabel: false,
                              logTag: 'FavoriteSalonCard',
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(top: 2.h),
                                      child: Text(
                                        salon.salonName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 15.sp,
                                          fontWeight: FontWeight.w700,
                                          color: HomeDesignTokens.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  GestureDetector(
                                    key: const Key('fav_heart'),
                                    onTap: onRemove,
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      width: 32.w,
                                      height: 32.w,
                                      decoration: const BoxDecoration(
                                        color: HomeDesignTokens.accentBlueBg,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.favorite_rounded,
                                        size: 17.w,
                                        color: HomeDesignTokens.accentBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (salon.reviewCount > 0) ...[
                                SizedBox(height: 4.h),
                                Row(
                                  children: [
                                    Container(
                                      key: const Key('fav_rating_pill'),
                                      padding: EdgeInsets.symmetric(
                                          horizontal: 6.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: HomeDesignTokens.ratingPillBg,
                                        borderRadius:
                                            BorderRadius.circular(6.r),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            salon.rating.toStringAsFixed(1),
                                            style: GoogleFonts.inter(
                                              fontSize: 11.sp,
                                              fontWeight: FontWeight.w700,
                                              color: HomeDesignTokens
                                                  .ratingPillText,
                                            ),
                                          ),
                                          SizedBox(width: 2.w),
                                          Icon(Icons.star_rounded,
                                              size: 11.w, color: Colors.white),
                                        ],
                                      ),
                                    ),
                                    SizedBox(width: 6.w),
                                    Flexible(
                                      child: Text(
                                        '${HomeSalonCard.compactCount(salon.reviewCount)} ratings',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12.sp,
                                          color: HomeDesignTokens.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (detail.isNotEmpty) ...[
                                SizedBox(height: 6.h),
                                Text(
                                  detail,
                                  key: const Key('fav_detail'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.sp,
                                    color: HomeDesignTokens.textSecondary,
                                  ),
                                ),
                              ],
                              if (area.isNotEmpty ||
                                  salon.offerBadge != null) ...[
                                SizedBox(height: 6.h),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (area.isNotEmpty)
                                      Expanded(
                                        child: Text(
                                          area,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.w500,
                                            color: HomeDesignTokens.accentBlue,
                                          ),
                                        ),
                                      )
                                    else
                                      const Spacer(),
                                    if (salon.offerBadge != null) ...[
                                      SizedBox(width: 8.w),
                                      Flexible(
                                        child: Text(
                                          salon.offerBadge!.label,
                                          key: const Key('fav_offer'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.end,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.w600,
                                            color: HomeDesignTokens.offerGreen,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                              if (salon.nextSlot?.trim().isNotEmpty ??
                                  false) ...[
                                SizedBox(height: 6.h),
                                Row(
                                  key: const Key('fav_next_slot'),
                                  children: [
                                    Icon(
                                      Icons.bolt_rounded,
                                      size: 13.w,
                                      color: HomeDesignTokens.accentBlue,
                                    ),
                                    SizedBox(width: 4.w),
                                    Expanded(
                                      child: Text(
                                        'Next slot ${salon.nextSlot!.trim()}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12.sp,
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
              ),
      ),
    );
  }
}
