import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// Vertical compact deal card matching `Kutz & Kurls` / `Bloom Beauty Lounge`
/// in Figma `node-id=2268-245`.
class OfferSalonRowCard extends StatelessWidget {
  const OfferSalonRowCard({
    super.key,
    required this.salon,
    required this.onTap,
  });

  final BannerOfferSalonEntity salon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final deal = salon.highlightDeal;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: HomeDesignTokens.cardShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12.r),
              child: SizedBox(
                width: 96.w,
                height: 96.w,
                child: SalonNetworkImage(
                  imageUrl: salon.salonImage,
                  height: 96.w,
                  showErrorLabel: false,
                  logTag: 'OfferSalonRowCard',
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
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
                            fontSize: 15.5.sp,
                            fontWeight: FontWeight.w700,
                            color: HomeDesignTokens.textPrimary,
                          ),
                        ),
                      ),
                      if (salon.rating > 0) ...[
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 7.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: HomeDesignTokens.textPrimary,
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
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 2.w),
                              Icon(
                                Icons.star_rounded,
                                size: 11.w,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    salon.metadataLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      color: HomeDesignTokens.textSecondary,
                    ),
                  ),
                  if (deal != null) ...[
                    SizedBox(height: 8.h),
                    _GreenDealBox(deal: deal),
                  ],
                  if (salon.moreDealsLabel != null &&
                      salon.moreDealsLabel!.isNotEmpty) ...[
                    SizedBox(height: 6.h),
                    Text(
                      salon.moreDealsLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5.sp,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GreenDealBox extends StatelessWidget {
  const _GreenDealBox({required this.deal});

  final BannerHighlightDealEntity deal;

  @override
  Widget build(BuildContext context) {
    final bool hasMrp =
        deal.originalPrice != null && deal.originalPrice! > deal.discountedPrice;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: const Color(0xFF86EFAC)),
      ),
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              deal.badgeText,
              style: GoogleFonts.inter(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF15803D),
              ),
            ),
            Container(
              width: 1,
              margin: EdgeInsets.symmetric(horizontal: 9.w),
              color: const Color(0xFFBBF7D0),
            ),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    deal.serviceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: HomeDesignTokens.textPrimary,
                    ),
                  ),
                  SizedBox(height: 1.h),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!deal.isFlatPrice) ...[
                        Text(
                          BookingFormatters.rupees(deal.discountedPrice),
                          style: GoogleFonts.inter(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                            color: HomeDesignTokens.textPrimary,
                          ),
                        ),
                        if (hasMrp) SizedBox(width: 5.w),
                      ],
                      if (hasMrp)
                        Text(
                          BookingFormatters.rupees(deal.originalPrice!),
                          style: GoogleFonts.inter(
                            fontSize: 11.5.sp,
                            color: HomeDesignTokens.textHint,
                            decoration: TextDecoration.lineThrough,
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
