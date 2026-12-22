import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/shared/widgets/category_image.dart';

/// Section heading used on Home: 28 top, 12 bottom, 16 sides, 18 / 700 title
/// and a 13 / 600 blue "See all" (Figma 03 Home).
class HomeSectionHeading extends StatelessWidget {
  final String title;
  final VoidCallback onSeeAll;
  final Key? seeAllKey;

  const HomeSectionHeading({
    super.key,
    required this.title,
    required this.onSeeAll,
    this.seeAllKey,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HomeDesignTokens.screenGutter.w,
        28.h,
        HomeDesignTokens.screenGutter.w,
        12.h,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 18.sp,
                height: 24 / 18,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : HomeDesignTokens.textPrimary,
              ),
            ),
          ),
          GestureDetector(
            key: seeAllKey,
            behavior: HitTestBehavior.opaque,
            onTap: onSeeAll,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 4.h),
              child: Text(
                'See all',
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: HomeDesignTokens.accentBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "What are you looking for?" 4x2 grid (Figma 03 Home): 80 wide tiles, a
/// 72x72 white card (22 radius, soft shadow) over a 12 / 600 label.
class HomeCategoryGrid extends StatelessWidget {
  static const int maxItems = 8;
  static const int columns = 4;

  final List<CategoryEntity> categories;
  final bool isLoading;
  final String? error;
  final void Function(CategoryEntity category, int index) onCategoryTap;
  final VoidCallback onSeeAll;
  final VoidCallback? onRetry;

  const HomeCategoryGrid({
    super.key,
    required this.categories,
    required this.onCategoryTap,
    required this.onSeeAll,
    this.isLoading = false,
    this.error,
    this.onRetry,
  });

  // Tile 80 wide (72 image + 6 gap + 16 label = 94 high); rows 14 apart.
  static const double _tileWidth = 80;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shown = categories.take(maxItems).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionHeading(
          title: 'What are you looking for?',
          onSeeAll: onSeeAll,
          seeAllKey: const Key('category_see_all'),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: HomeDesignTokens.screenGutter.w,
          ),
          child: isLoading && shown.isEmpty
              ? _skeleton(isDark)
              : error != null && shown.isEmpty
                  ? _error(isDark)
                  : shown.isEmpty
                      ? const SizedBox.shrink()
                      : _grid(shown, isDark),
        ),
      ],
    );
  }

  /// Rows of four 80-wide tiles spread across the 358 content width (about 12
  /// between them). Plain rows, not a fixed-ratio grid, so large text can grow
  /// a tile instead of overflowing it.
  Widget _rows(int count, Widget Function(int index) tile, {Key? key}) {
    final rows = <Widget>[];
    for (var start = 0; start < count; start += columns) {
      rows.add(Padding(
        padding: EdgeInsets.only(top: start == 0 ? 0 : 14.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = start; i < start + columns; i++)
              SizedBox(
                width: _tileWidth.w,
                child: i < count ? tile(i) : null,
              ),
          ],
        ),
      ));
    }
    return Column(key: key, children: rows);
  }

  Widget _grid(List<CategoryEntity> items, bool isDark) {
    return _rows(
      items.length,
      (i) {
        final c = items[i];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onCategoryTap(c, i),
          child: Column(
            key: Key('category_$i'),
            children: [
              Container(
                width: 72.w,
                height: 72.w,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.surfaceDark
                      : HomeDesignTokens.surface,
                  borderRadius:
                      BorderRadius.circular(HomeDesignTokens.tileRadius.r),
                  boxShadow: isDark ? null : HomeDesignTokens.cardShadow,
                ),
                child: CategoryImage(
                  categoryName: c.label,
                  imageUrl: c.imageUrl,
                  apiCategories: categories,
                  fit: BoxFit.cover,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                c.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  height: 16 / 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : HomeDesignTokens.textPrimary,
                ),
              ),
            ],
          ),
        );
      },
      key: const Key('category_grid'),
    );
  }

  Widget _skeleton(bool isDark) {
    return _rows(
      maxItems,
      (_) => Container(
        width: 72.w,
        height: 72.w,
        margin: EdgeInsets.symmetric(horizontal: 4.w),
        decoration: BoxDecoration(
          color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
          borderRadius: BorderRadius.circular(HomeDesignTokens.tileRadius.r),
        ),
      ),
      key: const Key('category_skeleton'),
    );
  }

  Widget _error(bool isDark) {
    return Row(
      key: const Key('category_error'),
      children: [
        Expanded(
          child: Text(
            "Couldn't load categories",
            style: GoogleFonts.inter(
              fontSize: 13.sp,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : HomeDesignTokens.textSecondary,
            ),
          ),
        ),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}
