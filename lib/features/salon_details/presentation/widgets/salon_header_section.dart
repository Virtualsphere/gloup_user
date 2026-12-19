import 'package:flutter/material.dart';
import 'package:tressy/features/home/presentation/widgets/home_salon_card.dart';
import 'package:intl/intl.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_state.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_shimmers.dart';

class SalonHeaderSection extends StatelessWidget {
  final bool isDarkMode;
  final SalonDetailState state;
  final int activeTabIndex;
  final List<String> tabs;
  final ValueChanged<int> onTabChanged;
  final VoidCallback? onHoursTap;

  const SalonHeaderSection({
    super.key,
    required this.isDarkMode,
    required this.state,
    required this.activeTabIndex,
    required this.tabs,
    required this.onTabChanged,
    this.onHoursTap,
  });

  @override
  Widget build(BuildContext context) {
    return _buildInfoSheet(
        context: context, isDarkMode: isDarkMode, state: state);
  }

  /// Floating white Salon Info Card overlapping the hero carousel (Figma 116-2).
  Widget buildFloatingCard(BuildContext context) {
    final sheetColor = isDarkMode
        ? AppColors.surfaceDark
        : HomeDesignTokens.pageBackground;
    return Stack(
      children: [
        Positioned(
          top: 28,
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(color: sheetColor),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: state.isLoading || state.salonDetail == null
              ? SalonDetailsShimmers.buildHeaderShimmer(context, isDarkMode)
              : _buildInfoCard(context, state.salonDetail!),
        ),
      ],
    );
  }

  /// Pinned tab bar widget.
  Widget buildPinnedTabBar(BuildContext context, {Widget? trailing}) =>
      _buildTabBar(context, isDarkMode, trailing: trailing);

  Widget _buildInfoCard(BuildContext context, SalonDetailEntity salonDetail) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: isDarkMode
            ? Border.all(color: AppColors.borderDark)
            : null,
        boxShadow: isDarkMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0F14181E),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
                BoxShadow(
                  color: Color(0x0D14181E),
                  blurRadius: 18,
                  offset: Offset(0, 6),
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
            salonDetail,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 1,
            child: CustomPaint(
              painter: _DashedLinePainter(
                color: isDarkMode
                    ? AppColors.borderDark
                    : HomeDesignTokens.border,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildInfoSection(
            context,
            isDarkMode,
            salonDetail,
          ),
        ],
      ),
    );
  }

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
                offset: const Offset(0, -28),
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
                          child: _buildInfoCard(context, state.salonDetail!),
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
    // Same types and order as the Home card, never "Featured" or "Mens".
    var categoriesLine = HomeSalonCard.typesLine(
      salonDetail.services.map((s) => s.category),
      max: 5,
    );
    if (categoriesLine.isEmpty) {
      categoriesLine = HomeSalonCard.typesLine(
        salonDetail.services.map((s) => s.name),
        max: 5,
      );
    }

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
                        fontSize: 22,
                        height: 30 / 22,
                        letterSpacing: -0.4,
                        color: isDarkMode
                            ? AppColors.textPrimaryDark
                            : HomeDesignTokens.textPrimary,
                      ),
                    ),
                  ),
                  if (salonDetail.isNew && salonDetail.reviewCount == 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: HomeDesignTokens.accentBlue,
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
                const SizedBox(height: 3),
                Text(
                  categoriesLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    height: 18 / 13,
                    fontWeight: FontWeight.w400,
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : HomeDesignTokens.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              _buildSalonGenderTag(salonDetail.gender, isDarkMode),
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
      width: 68,
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            height: 30,
            color: HomeDesignTokens.ratingPillBg,
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  salonDetail.rating.toStringAsFixed(1),
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 20 / 14,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(
                  Icons.star_rounded,
                  color: Colors.white,
                  size: 12,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 5),
            child: Column(
              children: [
                Text(
                  '${salonDetail.reviewCount}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    height: 14 / 11,
                    color: isDarkMode
                        ? AppColors.textPrimaryDark
                        : HomeDesignTokens.textPrimary,
                  ),
                ),
                Text(
                  salonDetail.reviewCount == 1 ? 'rating' : 'ratings',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w400,
                    fontSize: 11,
                    height: 14 / 11,
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : HomeDesignTokens.textSecondary,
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
    final labelColor = isDarkMode
        ? AppColors.textSecondaryDark
        : HomeDesignTokens.textSecondary;

    final List<Widget> icons;
    if (normalized.contains('unisex')) {
      icons = [
        Icon(Icons.male_rounded, size: 14, color: labelColor),
        Transform.translate(
          offset: const Offset(-2, 0),
          child: const Icon(
            Icons.female_rounded,
            size: 14,
            color: HomeDesignTokens.accentBlue,
          ),
        ),
      ];
    } else if ((normalized.contains('male') || normalized.contains('men')) &&
        !normalized.contains('women') &&
        !normalized.contains('female')) {
      icons = [
        Icon(Icons.male_rounded, size: 14, color: labelColor),
      ];
    } else if (normalized.contains('women') || normalized.contains('female')) {
      icons = [
        const Icon(
          Icons.female_rounded,
          size: 14,
          color: HomeDesignTokens.accentBlue,
        ),
      ];
    } else {
      icons = [
        Icon(Icons.wc, size: 14, color: labelColor),
      ];
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...icons,
        const SizedBox(width: 5),
        Text(
          normalized.contains('unisex')
              ? 'Unisex salon'
              : (normalized.contains('women') || normalized.contains('female'))
                  ? "Women's salon"
                  : (normalized.contains('men') || normalized.contains('male'))
                      ? "Men's salon"
                      : 'Unisex salon',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: labelColor,
            height: 16 / 12,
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
      final kmText = km >= 100
          ? '${NumberFormat('#,##,##0', 'en_IN').format(km.round())} km'
          : '${km.toStringAsFixed(1)} km';
      // Another city is not a drive: distance only, as on Favorites.
      if (km > BookingFormatters.maxDriveKm) return kmText;
      final mins = (km * 4).round().clamp(2, 90);
      return '$kmText · $mins min';
    } catch (_) {
      return null;
    }
  }

  String _formatHourLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})(?::\d{2})?(?:\s*(AM|PM))?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (match == null) return trimmed;

    var hour = int.tryParse(match.group(1)!) ?? 0;
    final mins = int.tryParse(match.group(2)!) ?? 0;
    var meridiem = match.group(3)?.toUpperCase();
    if (meridiem == null) {
      meridiem = hour >= 12 ? 'PM' : 'AM';
      if (hour == 0) {
        hour = 12;
      } else if (hour > 12) {
        hour -= 12;
      }
    } else if (hour == 0) {
      hour = 12;
    }
    return mins == 0
        ? '$hour $meridiem'
        : '$hour:${mins.toString().padLeft(2, '0')} $meridiem';
  }

  String? _closedDaysSummary(Map<String, String> openingHours) {
    final closed = <String>[];
    for (final entry in openingHours.entries) {
      if (entry.value.toLowerCase().contains('closed')) {
        final day = entry.key.trim();
        closed.add(day.length > 3 ? day.substring(0, 3) : day);
      }
    }
    if (closed.isEmpty) return null;
    return '${closed.take(2).join(', ')} closed';
  }

  Widget _buildInfoSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    final distanceLabel = _computeDistanceLabel(context, salonDetail);
    final iconColor =
        isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final secondaryColor = isDarkMode
        ? AppColors.textSecondaryDark
        : HomeDesignTokens.textSecondary;
    final hasHours = salonDetail.openingTime.isNotEmpty &&
        salonDetail.closingTime.isNotEmpty;
    final openLabel = _formatHourLabel(salonDetail.openingTime);
    final closeLabel = _formatHourLabel(salonDetail.closingTime);
    final closedSummary = _closedDaysSummary(salonDetail.openingHours);
    final hoursSuffix = salonDetail.isOpen
        ? [
            if (closeLabel.isNotEmpty) 'Closes $closeLabel',
            if (closedSummary != null) closedSummary,
          ].join(' · ')
        : [
            if (openLabel.isNotEmpty) 'Opens $openLabel',
            if (closedSummary != null) closedSummary,
          ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AddressRow(
          address: salonDetail.address,
          distanceLabel: distanceLabel,
          iconColor: iconColor,
          secondaryColor: secondaryColor,
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.access_time_rounded, size: 15, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: hasHours
                  ? Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: salonDetail.isOpen ? 'Open now' : 'Closed',
                            style: GoogleFonts.inter(
                              color: salonDetail.isOpen
                                  ? const Color(0xFF2F8F62)
                                  : AppColors.error,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 18 / 13,
                            ),
                          ),
                          if (hoursSuffix.isNotEmpty)
                            TextSpan(
                              text: ' · $hoursSuffix',
                              style: GoogleFonts.inter(
                                color: secondaryColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                height: 18 / 13,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : Text(
                      'Hours not set',
                      style: GoogleFonts.inter(
                        color: secondaryColor,
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        height: 18 / 13,
                      ),
                    ),
            ),
            if (onHoursTap != null || tabs.contains('Opening Hours')) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () {
                  if (onHoursTap != null) {
                    onHoursTap!();
                  } else if (tabs.contains('Opening Hours')) {
                    onTabChanged(tabs.indexOf('Opening Hours'));
                  }
                },
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hours',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 18 / 13,
                        color: HomeDesignTokens.accentBlue,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: HomeDesignTokens.accentBlue,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 34,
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
              size: 14,
              color: iconColor,
            ),
            label: Text(
              'Directions',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 16 / 13,
                color: iconColor,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor:
                  isDarkMode ? AppColors.surfaceDark : Colors.white,
              side: BorderSide(
                color:
                    isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabBar(BuildContext context, bool isDarkMode, {Widget? trailing}) {
    final activeTextColor =
        isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final inactiveTextColor = isDarkMode
        ? AppColors.textSecondaryDark
        : HomeDesignTokens.textSecondary;

    return Container(
      width: double.infinity,
      height: 44,
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface,
        border: Border(
          bottom: BorderSide(
            color: isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: tabs.asMap().entries.map((entry) {
                  final index = entry.key;
                  final tab = entry.value;
                  final isActive = activeTabIndex == index;
                  final isLast = index == tabs.length - 1;

                  return Padding(
                    padding: EdgeInsets.only(right: isLast ? 0 : 26),
                    child: GestureDetector(
                      onTap: () => onTabChanged(index),
                      behavior: HitTestBehavior.opaque,
                      child: IntrinsicWidth(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                tab,
                                style: GoogleFonts.inter(
                                  color: isActive
                                      ? activeTextColor
                                      : inactiveTextColor,
                                  fontWeight: isActive
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  fontSize: 14,
                                  height: 20 / 14,
                                ),
                              ),
                            ),
                            Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? activeTextColor
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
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

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      final end = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, 0.5), Offset(end, 0.5), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Address line with a chevron. Keeps its own expanded state so a parent
/// rebuild (for example while scrolling) doesn't collapse it again.
class _AddressRow extends StatelessWidget {
  const _AddressRow({
    required this.address,
    required this.distanceLabel,
    required this.iconColor,
    required this.secondaryColor,
  });

  final String address;
  final String? distanceLabel;
  final Color iconColor;
  final Color secondaryColor;

  /// "12, 2nd Avenue, Anna Nagar, Chennai 600040" -> "2nd Avenue, Anna Nagar,
  /// Chennai": no door number or PIN code; the full address is in Location.
  static String shortAddress(String full) {
    final parts = full
        .split(',')
        .map((p) => p.replaceAll(RegExp(r'\b\d{6}\b'), '').trim())
        .where((p) => p.isNotEmpty && !RegExp(r'^[\d/\-\s]+$').hasMatch(p))
        .toList();
    if (parts.isEmpty) return full.trim();
    return parts.skip(parts.length > 3 ? parts.length - 3 : 0).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('salon_address_row'),
      children: [
        Icon(Icons.location_on_outlined, size: 15, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            shortAddress(address),
            style: GoogleFonts.inter(
              color: secondaryColor,
              fontSize: 13,
              fontWeight: FontWeight.w400,
              height: 18 / 13,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (distanceLabel != null) ...[
          const SizedBox(width: 6),
          Text(
            distanceLabel!,
            style: GoogleFonts.inter(
              color: iconColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 18 / 13,
            ),
          ),
        ],
      ],
    );
  }
}
