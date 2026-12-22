import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_event.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/shared/widgets/login_bottom_sheet.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// Featured horizontal Signature salon card matching Figma `node-id=2268-245`.
class SignatureSalonCard extends StatelessWidget {
  const SignatureSalonCard({
    super.key,
    required this.salon,
    required this.onTap,
  });

  final BannerOfferSalonEntity salon;
  final VoidCallback onTap;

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
    final int storeId = int.tryParse(salon.id) ?? 0;
    final String footerText = [
      if (salon.dealsCount > 0)
        '${salon.dealsCount} ${salon.dealsCount == 1 ? 'festive deal' : 'festive deals'}',
      if (salon.nextSlotShort != null && salon.nextSlotShort!.isNotEmpty)
        'next slot ${salon.nextSlotShort}',
    ].join(' · ');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 296.w,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          boxShadow: HomeDesignTokens.salonCardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 158.h,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SalonNetworkImage(
                    imageUrl: salon.salonImage,
                    height: 158.h,
                    showErrorLabel: false,
                    logTag: 'SignatureSalonCard',
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.35, 1.0],
                        colors: [
                          Colors.transparent,
                          Color(0xC2111827),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12.h,
                    left: 12.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 5.h,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xD9111827),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6.w,
                            height: 6.w,
                            decoration: const BoxDecoration(
                              color: Color(0xFF38BDF8),
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            'SIGNATURE',
                            style: GoogleFonts.inter(
                              fontSize: 10.sp,
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10.h,
                    right: 10.w,
                    child: BlocBuilder<FavoritesBloc, FavoritesState>(
                      builder: (context, favState) {
                        final isFav = favState.isFavorite(
                          storeId,
                          salon.isFavorite,
                        );
                        return GestureDetector(
                          onTap: () => _toggleFavorite(context, isFav),
                          child: Container(
                            width: 34.w,
                            height: 34.w,
                            decoration: const BoxDecoration(
                              color: Color(0xF0FFFFFF),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18.w,
                              color: isFav
                                  ? Colors.red
                                  : HomeDesignTokens.textPrimary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    left: 12.w,
                    right: 12.w,
                    bottom: 12.h,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                salon.salonName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                salon.metadataLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12.sp,
                                  color: const Color(0xFFE5E7EB),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (salon.rating > 0) ...[
                          SizedBox(width: 8.w),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 4.h,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  salon.rating.toStringAsFixed(1),
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: HomeDesignTokens.textPrimary,
                                  ),
                                ),
                                SizedBox(width: 2.w),
                                Icon(
                                  Icons.star_rounded,
                                  size: 12.w,
                                  color: HomeDesignTokens.textPrimary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (salon.featuredDeals.isNotEmpty)
                    Row(
                      children: [
                        for (int i = 0; i < salon.featuredDeals.length; i++) ...[
                          if (i > 0) SizedBox(width: 8.w),
                          Expanded(
                            child: _DealMiniBox(deal: salon.featuredDeals[i]),
                          ),
                        ],
                      ],
                    ),
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          footerText.isNotEmpty
                              ? footerText
                              : 'Festive deals available',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5.sp,
                            height: 1.3,
                            color: HomeDesignTokens.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      FilledButton(
                        onPressed: onTap,
                        style: FilledButton.styleFrom(
                          backgroundColor: HomeDesignTokens.textPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 9.h,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          textStyle: GoogleFonts.inter(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Book offer'),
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

class _DealMiniBox extends StatelessWidget {
  const _DealMiniBox({required this.deal});

  final BannerSalonDealEntity deal;

  @override
  Widget build(BuildContext context) {
    final bool hasMrp =
        deal.originalPrice != null && deal.originalPrice! > deal.discountedPrice;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: HomeDesignTokens.segmentTrack,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            deal.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 3.h),
          Row(
            children: [
              Text(
                BookingFormatters.rupees(deal.discountedPrice),
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              if (hasMrp) ...[
                SizedBox(width: 5.w),
                Flexible(
                  child: Text(
                    BookingFormatters.rupees(deal.originalPrice!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5.sp,
                      color: HomeDesignTokens.textHint,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
