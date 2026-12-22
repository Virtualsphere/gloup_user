import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/utils/category_image_resolver.dart';
import 'package:tressy/features/home/data/models/service_category_model.dart';
import 'package:tressy/features/home/presentation/widgets/home_category_grid.dart';
import 'package:tressy/shared/widgets/category_image.dart';

/// "Popular services nearby" rail (Figma 03 Home): 150x154 white cards, 18
/// radius, 10 padding, 130x90 image, name 13 / 600 and price 12 / 700 with
/// the struck-through MRP.
class PopularServicesRail extends StatelessWidget {
  final List<ServiceCategoryModel> services;
  final bool isLoading;
  final ValueChanged<ServiceCategoryModel> onServiceTap;
  final VoidCallback onSeeAll;

  const PopularServicesRail({
    super.key,
    required this.services,
    required this.onServiceTap,
    required this.onSeeAll,
    this.isLoading = false,
  });

  /// MRP to strike through, or null when there is no real discount.
  static int? struckPrice(ServiceCategoryModel s) {
    final mrp = s.amount;
    if (mrp == null || mrp <= s.discountedAmount) return null;
    return mrp;
  }

  @override
  Widget build(BuildContext context) {
    if (!isLoading && services.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionHeading(
          title: 'Popular services nearby',
          onSeeAll: onSeeAll,
          seeAllKey: const Key('services_see_all'),
        ),
        SizedBox(
          // 154 at normal text; grows with the user's text scale.
          height: 154.h +
              (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 1) *
                  40.h,
          child: isLoading && services.isEmpty
              ? _skeleton()
              : ListView.separated(
                  key: const Key('services_rail'),
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: EdgeInsets.symmetric(
                    horizontal: HomeDesignTokens.screenGutter.w,
                  ),
                  itemCount: services.length,
                  separatorBuilder: (_, __) => SizedBox(width: 12.w),
                  itemBuilder: (context, i) => _card(context, services[i], i),
                ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, ServiceCategoryModel s, int i) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mrp = struckPrice(s);
    final image = CategoryImageResolver.resolveImagePath(
      categoryName: s.name,
      imageUrl: s.imageUrl,
    );

    return GestureDetector(
      key: Key('service_$i'),
      onTap: () => onServiceTap(s),
      child: Container(
        width: 150.w,
        padding: EdgeInsets.all(10.w),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
          borderRadius: BorderRadius.circular(HomeDesignTokens.cardRadius.r),
          boxShadow: isDark ? null : HomeDesignTokens.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12.r),
              child: SizedBox(
                width: double.infinity,
                height: 90.h,
                child: ColoredBox(
                  color: isDark
                      ? AppColors.backgroundDark
                      : HomeDesignTokens.pageBackground,
                  child: CategoryImage(
                    categoryName: s.name,
                    imageUrl: image,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              s.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13.sp,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : HomeDesignTokens.textPrimary,
              ),
            ),
            SizedBox(height: 2.h),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                key: const Key('service_price'),
                children: [
                  Text(
                    BookingFormatters.rupees(s.discountedAmount),
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      height: 16 / 12,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : HomeDesignTokens.textPrimary,
                    ),
                  ),
                  if (mrp != null) ...[
                    SizedBox(width: 6.w),
                    Text(
                      BookingFormatters.rupees(mrp),
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        height: 16 / 12,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : HomeDesignTokens.textHint,
                        decoration: TextDecoration.lineThrough,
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

  Widget _skeleton() {
    return ListView.separated(
      key: const Key('services_skeleton'),
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding:
          EdgeInsets.symmetric(horizontal: HomeDesignTokens.screenGutter.w),
      itemCount: 3,
      separatorBuilder: (_, __) => SizedBox(width: 12.w),
      itemBuilder: (_, __) => Container(
        width: 150.w,
        decoration: BoxDecoration(
          color: HomeDesignTokens.border,
          borderRadius: BorderRadius.circular(HomeDesignTokens.cardRadius.r),
        ),
      ),
    );
  }
}
