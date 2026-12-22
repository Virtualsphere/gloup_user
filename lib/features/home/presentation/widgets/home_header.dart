import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/home/domain/entities/home_gender.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

/// Top of the Home screen (Figma 3-2): location pill, wallet chip, avatar,
/// search with the UNI SEX switch, and the Male / Female tabs.
class HomeHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isLoadingLocation;
  final VoidCallback onLocationTap;

  /// Formatted wallet amount, e.g. "₹250". Null hides the chip (guests).
  final String? walletLabel;
  final VoidCallback? onWalletTap;

  /// Profile avatar, kept as a slot so the header stays free of bloc wiring.
  final Widget avatar;

  final VoidCallback onSearchTap;

  /// Tapped on the mic: voice search. Null shows the mic as part of the box.
  final VoidCallback? onMicTap;
  final HomeGender gender;
  final ValueChanged<HomeGender> onGenderChanged;

  /// Extra row under the location line, e.g. the "location blocked" banner.
  final Widget? banner;

  const HomeHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isLoadingLocation,
    required this.onLocationTap,
    required this.avatar,
    required this.onSearchTap,
    this.onMicTap,
    required this.gender,
    required this.onGenderChanged,
    this.walletLabel,
    this.onWalletTap,
    this.banner,
  });

  /// "250.00" -> "₹250", "99.5" -> "₹99.50". Null for missing or invalid input.
  static String? formatWallet(String? raw) {
    final value = double.tryParse(raw?.trim() ?? '');
    if (value == null) return null;
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
    return '₹$text';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    // Figma 03 Home: white block, 24 bottom radius, 14 bottom padding.
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(HomeDesignTokens.headerBottomRadius.r),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: 14.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  HomeDesignTokens.screenGutter.w,
                  8.h,
                  HomeDesignTokens.screenGutter.w,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _LocationPill(
                        title: title,
                        subtitle: subtitle,
                        isLoading: isLoadingLocation,
                        onTap: onLocationTap,
                      ),
                    ),
                    if (walletLabel != null) ...[
                      _WalletChip(label: walletLabel!, onTap: onWalletTap),
                      SizedBox(width: 10.w),
                    ],
                    avatar,
                  ],
                ),
              ),
              if (banner != null)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: HomeDesignTokens.screenGutter.w,
                  ),
                  child: banner!,
                ),
              // Search row: 58 high, 8 top, 16 sides, 10 gap (box is 50).
              Padding(
                padding: EdgeInsets.fromLTRB(
                  HomeDesignTokens.screenGutter.w,
                  8.h,
                  HomeDesignTokens.screenGutter.w,
                  0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: _SearchField(onTap: onSearchTap, onMicTap: onMicTap)),
                    SizedBox(width: 10.w),
                    _UniSexSwitch(
                      value: gender.includeUnisex,
                      onChanged: (v) =>
                          onGenderChanged(gender.copyWith(includeUnisex: v)),
                    ),
                  ],
                ),
              ),
              // Tabs row: 12 top, 16 sides.
              Padding(
                padding: EdgeInsets.fromLTRB(
                  HomeDesignTokens.screenGutter.w,
                  12.h,
                  HomeDesignTokens.screenGutter.w,
                  0,
                ),
                child: _GenderTabs(
                  selected: gender.tab,
                  onChanged: (t) => onGenderChanged(gender.copyWith(tab: t)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationPill extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isLoading;
  final VoidCallback onTap;

  const _LocationPill({
    required this.title,
    required this.subtitle,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final primary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final secondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 4.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 2.h),
              child:
                  Icon(Icons.location_on_outlined, size: 18.w, color: primary),
            ),
            SizedBox(width: 6.w),
            Expanded(
              child: isLoading
                  ? Text(
                      'Getting location...',
                      style: GoogleFonts.inter(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        color: secondary,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 15.sp,
                                  height: 21 / 15,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),
                            SizedBox(width: 2.w),
                            Icon(Icons.keyboard_arrow_down_rounded,
                                size: 16.w, color: primary),
                          ],
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.sp,
                              height: 16 / 12,
                              color: secondary,
                            ),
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

/// Wallet chip: 36 high, 12 radius, 1px border, 12 padding, 5 gap, 13 / 500.
class _WalletChip extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _WalletChip({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final color =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    return Semantics(
      button: true,
      label: 'Wallet balance $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          height: 36.h,
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined,
                  size: 16.w, color: color),
              SizedBox(width: 5.w),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  height: 1,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Search box: 50 high, 14 radius, 1px border, 14 padding, 10 gap.
class _SearchField extends StatelessWidget {
  final VoidCallback onTap;

  final VoidCallback? onMicTap;

  const _SearchField({required this.onTap, this.onMicTap});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final hint = isDark ? AppColors.textHintDark : HomeDesignTokens.textHint;
    final hintStyle =
        GoogleFonts.inter(fontSize: 14.sp, height: 1, color: hint);
    return Semantics(
      button: true,
      label: 'Search salons and services',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          height: 50.h,
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 20.w, color: hint),
              SizedBox(width: 10.w),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: hintStyle,
                    children: [
                      const TextSpan(text: 'Search "'),
                      TextSpan(
                        text: 'hair spa',
                        style: hintStyle.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const TextSpan(text: '"'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 1,
                height: 20.h,
                margin: EdgeInsets.symmetric(horizontal: 10.w),
                color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
              ),
              GestureDetector(
              key: const Key('home_search_mic'),
              behavior: HitTestBehavior.opaque,
              onTap: onMicTap ?? onTap,
              child: Padding(
                padding: EdgeInsets.all(4.w),
                child: Icon(Icons.mic_none_rounded, size: 20.w, color: hint),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "UNI SEX" label (10 / 800, +0.4 tracking) over a 40x22 switch with a dark
/// track and a light-blue knob.
class _UniSexSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _UniSexSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final color =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    return Semantics(
      label: 'Include unisex salons',
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'UNI\nSEX',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 10.sp,
                height: 11 / 10,
                letterSpacing: 0.4,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            SizedBox(height: 4.h),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 40.w,
              height: 22.h,
              padding: EdgeInsets.all(2.w),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: value
                    ? HomeDesignTokens.textPrimary
                    : HomeDesignTokens.border,
                borderRadius: BorderRadius.circular(11.r),
              ),
              child: Container(
                width: 18.w,
                height: 18.w,
                decoration: BoxDecoration(
                  color: value
                      ? HomeDesignTokens.accentBlueBorder
                      : HomeDesignTokens.surface,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Male / Female control: 42 high track (12 radius, 3 padding), 36 high tabs
/// with a 9 radius; the selected tab is white with a soft shadow.
class _GenderTabs extends StatelessWidget {
  final HomeGenderTab selected;
  final ValueChanged<HomeGenderTab> onChanged;

  const _GenderTabs({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color:
            isDark ? AppColors.backgroundDark : HomeDesignTokens.segmentTrack,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          _tab(context, HomeGenderTab.male, 'Male', Icons.male_rounded),
          SizedBox(width: 6.w),
          _tab(context, HomeGenderTab.female, 'Female', Icons.female_rounded),
        ],
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    HomeGenderTab tab,
    String label,
    IconData icon,
  ) {
    final isDark = context.isDarkMode;
    final isSelected = tab == selected;
    final textColor = isSelected
        ? (isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary)
        : (isDark
            ? AppColors.textSecondaryDark
            : HomeDesignTokens.textSecondary);
    final iconColor = isSelected
        ? textColor
        : (isDark ? AppColors.textSecondaryDark : HomeDesignTokens.accentBlue);

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(tab),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 36.h,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // Fade from the selected colour at zero alpha: Colors.transparent
              // is transparent black and flashed dark while animating.
              color: (isDark ? AppColors.surfaceDark : HomeDesignTokens.surface)
                  .withValues(alpha: isSelected ? 1 : 0),
              borderRadius: BorderRadius.circular(9.r),
              boxShadow: isSelected ? HomeDesignTokens.segmentShadow : const [],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16.w, color: iconColor),
                SizedBox(width: 6.w),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
