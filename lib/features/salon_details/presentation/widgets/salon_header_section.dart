import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/constants/salon_detail_design_tokens.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_state.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_shimmers.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class SalonHeaderSection extends StatelessWidget {
  final bool isDarkMode;
  final SalonDetailState state;
  final int activeTabIndex;
  final List<String> tabs;
  final ValueChanged<int> onTabChanged;

  const SalonHeaderSection({
    super.key,
    required this.isDarkMode,
    required this.state,
    required this.activeTabIndex,
    required this.tabs,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _buildInfoSheet(
        context: context, isDarkMode: isDarkMode, state: state);
  }

  /// Floating white Salon Info Card (for overlapping hero gallery cleanly).
  Widget buildFloatingCard(BuildContext context) {
    final sheetColor = isDarkMode
        ? AppColors.surfaceDark
        : HomeDesignTokens.pageBackground;
    return Stack(
      children: [
        Positioned(
          top: 24,
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(color: sheetColor),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: state.isLoading || state.salonDetail == null
              ? SalonDetailsShimmers.buildHeaderShimmer(context, isDarkMode)
              : Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDarkMode ? AppColors.surfaceDark : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDarkMode
                          ? AppColors.borderDark
                          : const Color(0xFFE5E7EB),
                    ),
                    boxShadow: isDarkMode
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 16,
                              offset: Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTitleAndCrownSection(
                        context,
                        isDarkMode,
                        state.salonDetail!,
                      ),
                      Divider(
                        height: 18,
                        thickness: 1,
                        color: isDarkMode
                            ? AppColors.borderDark
                            : const Color(0xFFF1F5F9),
                      ),
                      _buildInfoSection(
                        context,
                        isDarkMode,
                        state.salonDetail!,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// Pinned tab bar widget.
  Widget buildPinnedTabBar(BuildContext context, {Widget? trailing}) =>
      _buildTabBar(context, isDarkMode, trailing: trailing);

  Widget _buildInfoSheet({
    required BuildContext context,
    required bool isDarkMode,
    required SalonDetailState state,
  }) {
    final sheetColor = isDarkMode
        ? AppColors.surfaceDark
        : HomeDesignTokens.pageBackground;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: ColoredBox(color: sheetColor),
        ),
        Column(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Transform.translate(
                offset: const Offset(0, -24),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: state.isLoading || state.salonDetail == null
                      ? Padding(
                          padding: EdgeInsets.fromLTRB(
                            AppSizes.padding,
                            AppSizes.paddingS,
                            AppSizes.padding,
                            0,
                          ),
                          child: SalonDetailsShimmers.buildHeaderShimmer(
                            context,
                            isDarkMode,
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? AppColors.surfaceDark
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isDarkMode
                                    ? AppColors.borderDark
                                    : const Color(0xFFE5E7EB),
                              ),
                              boxShadow: isDarkMode
                                  ? null
                                  : const [
                                      BoxShadow(
                                        color: Color(0x14000000),
                                        blurRadius: 16,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTitleAndCrownSection(
                                  context,
                                  isDarkMode,
                                  state.salonDetail!,
                                ),
                                Divider(
                                  height: 18,
                                  thickness: 1,
                                  color: isDarkMode
                                      ? AppColors.borderDark
                                      : const Color(0xFFF1F5F9),
                                ),
                                _buildInfoSection(
                                  context,
                                  isDarkMode,
                                  state.salonDetail!,
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
            _buildTabBar(context, isDarkMode),
          ],
        ),
      ],
    );
  }

  Widget _buildTitleAndCrownSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    final categoriesLine = salonDetail.services
        .map((s) => s.category.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .take(5)
        .join(' · ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      salonDetail.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        height: 26 / 20,
                        color: isDarkMode
                            ? AppColors.textPrimaryDark
                            : const Color(0xFF111827),
                      ),
                    ),
                  ),
                  if (salonDetail.isNew) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C8CE9),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        'NEW',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                          height: 15 / 10,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (categoriesLine.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  categoriesLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : const Color(0xFF6B7280),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  if (salonDetail.isPremium) ...[
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFFFC02E),
                            Color(0xFFC88C00),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          'assets/icons/ic_crown.svg',
                          width: 12,
                          height: 12,
                          colorFilter: const ColorFilter.mode(
                            Colors.white,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _buildSalonGenderTag(salonDetail.gender, isDarkMode),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _buildStackedRatingBadge(salonDetail, isDarkMode),
      ],
    );
  }

  Widget _buildStackedRatingBadge(
      SalonDetailEntity salonDetail, bool isDarkMode) {
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            color: const Color(0xFF1E293B),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  salonDetail.rating.toStringAsFixed(1),
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(
                  Icons.star_rounded,
                  color: Colors.white,
                  size: 13,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              children: [
                Text(
                  '${salonDetail.reviewCount}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: isDarkMode
                        ? AppColors.textPrimaryDark
                        : const Color(0xFF111827),
                  ),
                ),
                Text(
                  salonDetail.reviewCount == 1 ? 'rating' : 'ratings',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w400,
                    fontSize: 9,
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : const Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalonGenderTag(String gender, bool isDarkMode) {
    final normalized = gender.toLowerCase().trim();
    final labelColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF727272);

    final List<Widget> icons;
    if (normalized.contains('unisex')) {
      icons = [
        SvgPicture.asset(AppIcons.icMale,
            width: 20, height: 20, fit: BoxFit.fitHeight),
        SvgPicture.asset(AppIcons.icFemale,
            width: 20, height: 20, fit: BoxFit.fitHeight),
      ];
    } else if ((normalized.contains('male') || normalized.contains('men')) &&
        !normalized.contains('women') &&
        !normalized.contains('female')) {
      icons = [
        SvgPicture.asset(AppIcons.icMale,
            width: 20, height: 20, fit: BoxFit.fitHeight),
      ];
    } else if (normalized.contains('women') || normalized.contains('female')) {
      icons = [
        SvgPicture.asset(AppIcons.icFemale,
            width: 20, height: 20, fit: BoxFit.fitHeight),
      ];
    } else {
      icons = [
        Icon(Icons.wc, size: 20, color: labelColor),
      ];
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...icons,
        const SizedBox(width: 6),
        Text(
          normalized.contains('unisex')
              ? 'Unisex salon'
              : (normalized.contains('women') || normalized.contains('female'))
                  ? "Women's salon"
                  : (normalized.contains('men') || normalized.contains('male'))
                      ? "Men's salon"
                      : gender,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: labelColor,
            height: 20 / 12,
          ),
        ),
      ],
    );
  }

  String? _computeDistanceLabel(
      BuildContext context, SalonDetailEntity salonDetail) {
    try {
      final loc = context.read<LocationProvider?>();
      if (loc == null ||
          (salonDetail.location.latitude == 0 &&
              salonDetail.location.longitude == 0)) {
        return null;
      }
      final meters = Geolocator.distanceBetween(
        loc.latitude,
        loc.longitude,
        salonDetail.location.latitude,
        salonDetail.location.longitude,
      );
      final km = meters / 1000.0;
      if (km > 500) return null;
      final mins = (km * 4).round().clamp(2, 90);
      return '${km.toStringAsFixed(1)} km · $mins min';
    } catch (_) {
      return null;
    }
  }

  Widget _buildInfoSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    final distanceLabel = _computeDistanceLabel(context, salonDetail);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/icons/ic_location.svg',
              width: 16,
              height: 16,
              colorFilter: ColorFilter.mode(
                isDarkMode
                    ? AppColors.textSecondaryDark
                    : const Color(0xFF737373),
                BlendMode.srcIn,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                salonDetail.address,
                style: GoogleFonts.inter(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF737373),
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  height: 18 / 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (distanceLabel != null) ...[
              const SizedBox(width: 8),
              Text(
                distanceLabel,
                style: GoogleFonts.inter(
                  color: isDarkMode
                      ? AppColors.textPrimaryDark
                      : const Color(0xFF111827),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/icons/ic_clock.svg',
              width: 16,
              height: 16,
              colorFilter: ColorFilter.mode(
                isDarkMode
                    ? AppColors.textSecondaryDark
                    : const Color(0xFF737373),
                BlendMode.srcIn,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: (salonDetail.openingTime.isNotEmpty &&
                      salonDetail.closingTime.isNotEmpty)
                  ? Text(
                      '${salonDetail.isOpen ? 'Open now' : 'Closed'} · ${salonDetail.openingTime} - ${salonDetail.closingTime}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: salonDetail.isOpen
                            ? const Color(0xFF15803D)
                            : AppColors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 16 / 12,
                      ),
                    )
                  : Text(
                      'Hours not set',
                      style: GoogleFonts.inter(
                        color: isDarkMode
                            ? AppColors.textSecondaryDark
                            : const Color(0xFF737373),
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        height: 16 / 12,
                      ),
                    ),
            ),
            if (tabs.contains('Opening Hours'))
              GestureDetector(
                onTap: () => onTabChanged(tabs.indexOf('Opening Hours')),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hours',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2563EB),
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: Color(0xFF2563EB),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 36,
          child: OutlinedButton.icon(
            onPressed: () async {
              final lat = salonDetail.location.latitude;
              final lng = salonDetail.location.longitude;
              final uri = Uri.parse(
                'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
              );
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: Icon(
              Icons.near_me_outlined,
              size: 15,
              color: isDarkMode
                  ? AppColors.textPrimaryDark
                  : const Color(0xFF111827),
            ),
            label: Text(
              'Directions',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDarkMode
                    ? AppColors.textPrimaryDark
                    : const Color(0xFF111827),
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: isDarkMode
                    ? AppColors.borderDark
                    : const Color(0xFFCBD5E1),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
        if (salonDetail.languages.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SvgPicture.asset(
                'assets/icons/ic_translate.svg',
                width: 16,
                height: 16,
                colorFilter: ColorFilter.mode(
                  isDarkMode
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF737373),
                  BlendMode.srcIn,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: salonDetail.languages
                      .map((lang) => _buildLanguageBadge(lang, isDarkMode))
                      .toList(),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildLanguageBadge(String language, bool isDarkMode) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: isDarkMode
            ? const Color(0xFFEDEDED).withValues(alpha: 0.2)
            : const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        language,
        style: GoogleFonts.inter(
          color: isDarkMode
              ? AppColors.textSecondaryDark
              : const Color(0xFF737373),
          fontSize: 10,
          fontWeight: FontWeight.w500,
          height: 15 / 10,
        ),
      ),
    );
  }

  Widget _buildTabBar(BuildContext context, bool isDarkMode, {Widget? trailing}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDarkMode
            ? AppColors.surfaceDark
            : SalonDetailDesignTokens.pageBackground,
        border: const Border(
          bottom: BorderSide(
            color: SalonDetailDesignTokens.tabBarDivider,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: AppSizes.paddingM),
              child: Row(
                children: tabs.asMap().entries.map((entry) {
                  final index = entry.key;
                  final tab = entry.value;
                  final isActive = activeTabIndex == index;

                  return GestureDetector(
                    onTap: () => onTabChanged(index),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSizes.paddingL,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: isActive
                                ? (isDarkMode
                                    ? AppColors.primaryDark
                                    : AppColors.primary)
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(
                        tab,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: isActive
                              ? (isDarkMode
                                  ? AppColors.primaryDark
                                  : AppColors.primary)
                              : (isDarkMode
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondary),
                          fontWeight:
                              isActive ? FontWeight.bold : FontWeight.normal,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          if (trailing != null)
            Padding(
              padding: EdgeInsets.only(right: AppSizes.paddingM, left: 6),
              child: trailing,
            ),
        ],
      ),
    );
  }
}

class SalonStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double extent;

  SalonStickyHeaderDelegate({
    required this.child,
    required this.extent,
  });

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox(
      height: extent,
      width: double.infinity,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant SalonStickyHeaderDelegate oldDelegate) {
    return extent != oldDelegate.extent || child != oldDelegate.child;
  }
}
