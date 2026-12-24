import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';

/// "N salons around you" plus the Filters / Sort / quick-pick chips.
class SalonListHeader extends StatelessWidget {
  /// Total matches from `pagination.totalRecords`; null hides the count.
  final int? totalRecords;
  final FilterState filters;
  final ValueChanged<FilterState> onChanged;

  /// Opens the full Filters sheet. The chip is hidden until this is provided.
  final VoidCallback? onFiltersTap;
  final VoidCallback onSortTap;

  /// Hide the "N salons" heading when the page shows the count elsewhere.
  final bool showHeading;

  /// Offers quick pick; Figma's Home shows only Filters, Sort, Nearest and
  /// Rating, so it is off by default.
  final bool showOffersChip;

  /// Nearest quick pick (shown on Home by default).
  final bool showNearestChip;

  /// Gender quick pick (Figma 5-2 Category page shows Gender next to Sort).
  final bool showGenderChip;

  /// Open now quick pick (Search and Category lists).
  final bool showOpenNowChip;

  /// Optional custom handler for the Gender chip; cycles when omitted.
  final VoidCallback? onGenderTap;

  /// Home's extra quick picks: High offers, Premium, Under 5 / 3 km on the
  /// top row and Men's / Women's / Unisex on a second row.
  final bool showQuickPicks;

  const SalonListHeader({
    super.key,
    required this.totalRecords,
    required this.filters,
    required this.onChanged,
    required this.onSortTap,
    this.onFiltersTap,
    this.showHeading = true,
    this.showOffersChip = false,
    this.showNearestChip = true,
    this.showGenderChip = false,
    this.showOpenNowChip = false,
    this.onGenderTap,
    this.showQuickPicks = false,
  });

  static const double ratingQuickPick = 4.0;

  static String _genderLabel(GenderFilter? g) => switch (g) {
        GenderFilter.male => 'Male',
        GenderFilter.female => 'Female',
        GenderFilter.unisex => 'Unisex',
        null => 'Gender',
      };

  /// The chip has a chevron, so it opens a list instead of silently cycling.
  Future<void> _pickGender(BuildContext context) async {
    const any = Object();
    final picked = await showModalBottomSheet<Object>(
      context: context,
      useRootNavigator: true,
      backgroundColor: HomeDesignTokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(HomeDesignTokens.sheetTopRadius.r),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Salons for',
                style: GoogleFonts.inter(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              SizedBox(height: 8.h),
              for (final option in <(String, Object)>[
                ('Everyone', any),
                for (final g in GenderFilter.values) (_genderLabel(g), g),
              ])
                ListTile(
                  key: Key(
                      'gender_option_${option.$2 == any ? 'any' : (option.$2 as GenderFilter).name}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    option.$1,
                    style: GoogleFonts.inter(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w500,
                      color: HomeDesignTokens.textPrimary,
                    ),
                  ),
                  trailing: (option.$2 == any
                          ? filters.gender == null
                          : filters.gender == option.$2)
                      ? const Icon(Icons.check_rounded,
                          color: HomeDesignTokens.accentBlue)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(option.$2),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    onChanged(picked == any
        ? filters.copyWith(clearGender: true)
        : filters.copyWith(gender: picked as GenderFilter));
  }

  static String countLabel(int total) =>
      total == 1 ? '1 salon around you' : '$total salons around you';

  /// Relevance already orders by distance, so Nearest reads as selected by
  /// default (Figma) and only a different sort deselects it.
  bool get _nearest =>
      filters.sort == SalonSort.relevance || filters.sort == SalonSort.distance;
  bool get _topRated => filters.minRating == ratingQuickPick;

  String get _sortLabel {
    switch (filters.sort) {
      case SalonSort.relevance:
        // Without a separate Nearest chip (Category / Search) the button names the
        // active sort: relevance is already ordered nearest-first.
        return showNearestChip ? 'Sort' : 'Sort: Nearest';
      case SalonSort.distance:
        return 'Sort: Nearest';
      case SalonSort.rating:
        return 'Sort: Rating';
      case SalonSort.priceLowToHigh:
        return 'Sort: Price ↑';
      case SalonSort.priceHighToLow:
        return 'Sort: Price ↓';
      case SalonSort.earliestSlot:
        return 'Sort: Earliest';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeading) ...[
          SizedBox(height: 28.h),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: HomeDesignTokens.screenGutter.w,
            ),
            child: Text(
              totalRecords == null
                  ? 'Salons around you'
                  : countLabel(totalRecords!),
              key: const Key('salon_count'),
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
          SizedBox(height: 12.h),
        ],
        SizedBox(
          height: 34.h,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(
              horizontal: HomeDesignTokens.screenGutter.w,
            ),
            child: Row(children: [
              if (onFiltersTap != null)
                _Chip(
                  key: const Key('chip_filters'),
                  label: 'Filters',
                  badgeCount:
                      filters.activeCount > 0 ? filters.activeCount : null,
                  icon: Icons.tune_rounded,
                  selected: false,
                  onTap: onFiltersTap!,
                ),
              _Chip(
                key: const Key('chip_sort'),
                label: _sortLabel,
                trailingIcon: Icons.keyboard_arrow_down_rounded,
                selected: !_nearest,
                onTap: onSortTap,
              ),
              if (showGenderChip)
                _Chip(
                  key: const Key('chip_gender'),
                  label: _genderLabel(filters.gender),
                  trailingIcon: Icons.keyboard_arrow_down_rounded,
                  selected: filters.gender != null,
                  onTap: onGenderTap ?? () => _pickGender(context),
                ),
              if (showNearestChip)
                _Chip(
                  key: const Key('chip_nearest'),
                  label: 'Nearest',
                  selected: _nearest,
                  onTap: () => onChanged(filters.copyWith(
                    sort: SalonSort.distance,
                  )),
                ),
              _Chip(
                key: const Key('chip_rating'),
                label: showQuickPicks ? 'High ratings' : 'Rating 4.0+',
                selected: _topRated,
                onTap: () => onChanged(
                  _topRated
                      ? filters.copyWith(clearMinRating: true)
                      : filters.copyWith(minRating: ratingQuickPick),
                ),
              ),
              if (showOpenNowChip)
                _Chip(
                  key: const Key('chip_open_now'),
                  label: 'Open now',
                  selected: filters.openNow,
                  onTap: () => onChanged(
                    filters.copyWith(openNow: !filters.openNow),
                  ),
                ),
              if (showOffersChip || showQuickPicks)
                _Chip(
                  key: const Key('chip_offers'),
                  label: showQuickPicks ? 'High offers' : 'Offers',
                  selected: filters.hasOffers,
                  onTap: () => onChanged(
                    filters.copyWith(hasOffers: !filters.hasOffers),
                  ),
                ),
              if (showQuickPicks) ...[
                _Chip(
                  key: const Key('chip_premium'),
                  label: 'Premium salons',
                  selected: filters.premium,
                  onTap: () => onChanged(
                    filters.copyWith(premium: !filters.premium),
                  ),
                ),
                for (final km in const [5, 3])
                  _Chip(
                    key: Key('chip_under_${km}km'),
                    label: 'Under $km km',
                    selected: filters.maxDistanceKm == km.toDouble(),
                    onTap: () => onChanged(
                      filters.maxDistanceKm == km.toDouble()
                          ? filters.copyWith(clearMaxDistance: true)
                          : filters.copyWith(maxDistanceKm: km.toDouble()),
                    ),
                  ),
                _Chip(
                  key: const Key('chip_nearby'),
                  label: 'Nearby',
                  selected: filters.sort == SalonSort.distance,
                  onTap: () => onChanged(filters.copyWith(
                    sort: filters.sort == SalonSort.distance
                        ? SalonSort.relevance
                        : SalonSort.distance,
                  )),
                ),
              ],
            ]),
          ),
        ),
        if (showQuickPicks) ...[
          SizedBox(height: 8.h),
          SizedBox(
            height: 34.h,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(
                horizontal: HomeDesignTokens.screenGutter.w,
              ),
              child: Row(children: [
                for (final option in const [
                  (GenderFilter.male, "Men's salon"),
                  (GenderFilter.female, "Women's salon"),
                  (GenderFilter.unisex, 'Unisex salon'),
                ])
                  _Chip(
                    key: Key('chip_salon_${option.$1.name}'),
                    label: option.$2,
                    selected: filters.gender == option.$1,
                    onTap: () => onChanged(
                      filters.gender == option.$1
                          ? filters.copyWith(clearGender: true)
                          : filters.copyWith(gender: option.$1),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final int? badgeCount;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount,
    this.icon,
    this.trailingIcon,
  });

  // Figma 3-2 / 5-2 chips: 34 high, radius 10, 1px border, Inter 13 / 600.
  static const _selectedFill = Color(0xFFE8F3FC);
  static const _selectedBorder = Color(0xFFA9D2F3);
  static const _selectedText = Color(0xFF2E6FA6);
  static const _border = Color(0xFFE4E7EB);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chipBg = isDark ? AppColors.surfaceDark : HomeDesignTokens.surface;
    final chipBorder = isDark ? AppColors.borderDark : _border;
    final chipText =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final selectedBg = isDark ? const Color(0xFF1E3A5F) : _selectedFill;
    final selectedBorder = isDark ? const Color(0xFF60A5FA) : _selectedBorder;
    final selectedText = isDark ? const Color(0xFF93C5FD) : _selectedText;
    final fg = selected ? selectedText : chipText;
    return Padding(
      padding: EdgeInsets.only(right: 8.w),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34.h,
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? selectedBg : chipBg,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: selected ? selectedBorder : chipBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15.w, color: fg),
                SizedBox(width: 6.w),
              ],
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              if (badgeCount != null) ...[
                SizedBox(width: 6.w),
                Container(
                  width: 18.w,
                  height: 18.w,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: HomeDesignTokens.textPrimary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$badgeCount',
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
              if (trailingIcon != null) ...[
                SizedBox(width: 6.w),
                Icon(trailingIcon, size: 15.w, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
