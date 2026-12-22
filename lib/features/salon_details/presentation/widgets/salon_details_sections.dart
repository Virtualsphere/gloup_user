import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/utils/category_image_resolver.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/widgets/ambient_card.dart';
import 'package:tressy/features/salon_details/presentation/widgets/location_widget.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_shimmers.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/category_image.dart';

class SalonDetailsSections extends StatelessWidget {
  final String title;
  final bool isDarkMode;
  final SalonDetailEntity salonDetail;
  final GlobalKey? sectionKey;
  final Widget servicesSection;
  final Widget teamSection;
  final Widget reviewsSection;
  final VoidCallback? onReviewsSeeAll;

  const SalonDetailsSections({
    super.key,
    required this.title,
    required this.isDarkMode,
    required this.salonDetail,
    required this.sectionKey,
    required this.servicesSection,
    required this.teamSection,
    required this.reviewsSection,
    this.onReviewsSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return _buildSection(context, title, isDarkMode, salonDetail);
  }

  Widget _buildSection(BuildContext context, String title, bool isDarkMode,
      SalonDetailEntity salonDetail) {
    final isServices = title == 'Services';
    final isReviews = title == 'Reviews';
    final isPhotos = title == 'Photos';
    final photos = _resolvedPhotos(salonDetail);
    final headerTitle = isReviews ? 'Ratings & reviews' : title;

    return Container(
      key: sectionKey,
      padding: (isServices || isReviews)
          ? EdgeInsets.only(bottom: isReviews ? AppSizes.paddingM : 0)
          : EdgeInsets.fromLTRB(
              16,
              AppSizes.paddingM,
              16,
              AppSizes.paddingM,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isServices) ...[
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isReviews ? 16 : 0,
              ).copyWith(top: isReviews ? AppSizes.paddingM : 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      headerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: isDarkMode
                            ? AppColors.textPrimaryDark
                            : HomeDesignTokens.textPrimary,
                      ),
                    ),
                  ),
                  if (isPhotos && photos.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () =>
                          _showPhotosModal(context, salonDetail.name, photos),
                      child: Text(
                        'See all ${photos.length}',
                        style: GoogleFonts.inter(
                          color: HomeDesignTokens.accentBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ] else if (title == 'Opening Hours') ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: salonDetail.isOpen
                            ? const Color(0xFFE6F5EC)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        salonDetail.isOpen ? 'Open now' : 'Closed',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: salonDetail.isOpen
                              ? const Color(0xFF1E7E45)
                              : const Color(0xFFD93025),
                        ),
                      ),
                    ),
                  ] else if (isReviews && onReviewsSeeAll != null) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: onReviewsSeeAll,
                      child: Text(
                        'All ${salonDetail.reviewCount}',
                        style: GoogleFonts.inter(
                          color: HomeDesignTokens.accentBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (title == 'Services')
            servicesSection
          else if (title == 'About')
            _buildAboutSection(context, isDarkMode, salonDetail)
          else if (title == 'Amenities')
            _buildAmbientsSection(context, isDarkMode, salonDetail)
          else if (title == 'Team')
            teamSection
          else if (title == 'Photos')
            _buildPhotosSection(context, isDarkMode, salonDetail, photos)
          else if (title == 'Reviews')
            reviewsSection
          else if (title == 'Opening Hours')
            _buildOpeningHoursSection(context, isDarkMode, salonDetail)
          else if (title == 'Location')
            _buildLocationSection(isDarkMode, salonDetail)
          else
            Container(
              height: 500,
              decoration: BoxDecoration(
                color: isDarkMode
                    ? AppColors.surfaceDark.withValues(alpha: 0.5)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(AppSizes.radiusL),
                border: Border.all(
                  color: isDarkMode
                      ? AppColors.textSecondary.withValues(alpha: 0.2)
                      : AppColors.textSecondary.withValues(alpha: 0.1),
                ),
              ),
              child: Center(
                child: Text(
                  '$title content goes here...\n\n(Add your real content here)',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAboutSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    if (salonDetail.about.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.paddingXL),
          child: Column(
            children: [
              Icon(
                Icons.info_outline,
                size: 48,
                color: isDarkMode
                    ? AppColors.textSecondaryDark.withValues(alpha: 0.5)
                    : AppColors.textSecondary.withValues(alpha: 0.5),
              ),
              SizedBox(height: AppSizes.spaceM),
              Text(
                'About information not available',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _RichMarkdownBoldText(
      text: salonDetail.about,
      baseStyle: context.textTheme.bodyMedium?.copyWith(
            color: isDarkMode
                ? AppColors.textSecondaryDark
                : AppColors.textSecondary,
            fontSize: 14,
            height: 1.6,
          ) ??
          const TextStyle(fontSize: 14, height: 1.6),
    );
  }

  Widget _buildAmbientsSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    if (salonDetail.ambients.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.paddingXL),
          child: Column(
            children: [
              Icon(
                Icons.dashboard_customize_outlined,
                size: 48,
                color: isDarkMode
                    ? AppColors.textSecondaryDark.withValues(alpha: 0.5)
                    : AppColors.textSecondary.withValues(alpha: 0.5),
              ),
              SizedBox(height: AppSizes.spaceM),
              Text(
                'No amenities available',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 8) / 2;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: salonDetail.ambients.map((ambient) {
            return SizedBox(
              width: cardWidth,
              child: AmbientCard(
                icon: ambient.icon,
                label: ambient.label,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  static const List<String> _demoPhotoCategories = [
    'Haircut',
    'Massage',
    'Facial',
    'Styling',
    'Makeup',
  ];

  List<String> _resolvedPhotos(SalonDetailEntity salonDetail) {
    if (salonDetail.images.isNotEmpty) return salonDetail.images;
    return [
      for (final cat in _demoPhotoCategories)
        CategoryImageResolver.localAssetForCategory(cat) ??
            CategoryImageResolver.defaultAsset,
    ];
  }

  Widget _buildPhotosSection(
    BuildContext context,
    bool isDarkMode,
    SalonDetailEntity salonDetail,
    List<String> photos,
  ) {
    final visible = photos.take(3).toList();
    final extraCount = photos.length - visible.length;

    Widget tile(String source, {int? overlayCount, int index = 0}) {
      return GestureDetector(
        key: Key('salon_photo_tile_$index'),
        onTap: () => _showPhotosModal(
          context,
          salonDetail.name,
          photos,
          initialIndex: index,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 92,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CategoryImage(
                  categoryName: _demoPhotoCategories[
                      index % _demoPhotoCategories.length],
                  imageUrl: source.startsWith('http') ? source : '',
                  fit: BoxFit.cover,
                  isDarkMode: isDarkMode,
                ),
                if (overlayCount != null && overlayCount > 0)
                  ColoredBox(
                    color: Colors.black.withValues(alpha: 0.48),
                    child: Center(
                      child: Text(
                        '+$overlayCount',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        if (visible.isNotEmpty)
          Expanded(
            flex: 2,
            child: tile(visible[0], index: 0),
          ),
        if (visible.length > 1) ...[
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: tile(visible[1], index: 1),
          ),
        ],
        if (visible.length > 2) ...[
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: tile(
              visible[2],
              overlayCount: extraCount > 0 ? extraCount : null,
              index: 2,
            ),
          ),
        ],
      ],
    );
  }

  void _showPhotosModal(
    BuildContext context,
    String salonName,
    List<String> photos, {
    int initialIndex = 0,
  }) {
    final controller = PageController(initialPage: initialIndex);
    var active = initialIndex;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setModalState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.78,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$salonName · ${active + 1} / ${photos.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white),
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: controller,
                    itemCount: photos.length,
                    onPageChanged: (i) => setModalState(() => active = i),
                    itemBuilder: (_, idx) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CategoryImage(
                          categoryName: _demoPhotoCategories[
                              idx % _demoPhotoCategories.length],
                          imageUrl: photos[idx].startsWith('http')
                              ? photos[idx]
                              : '',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationSection(bool isDarkMode, SalonDetailEntity salonDetail) {
    return LocationWidget(
      latitude: salonDetail.location.latitude,
      longitude: salonDetail.location.longitude,
      address: salonDetail.location.address,
      salonName: salonDetail.name,
    );
  }

  Widget _buildOpeningHoursSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    final today = DateTime.now().weekday;

    const daysOfWeek = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedText =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);


    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: isDarkMode ? null : HomeDesignTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < daysOfWeek.length; i++) ...[
            Builder(
              builder: (_) {
                final day = daysOfWeek[i];
                final isToday = (i + 1) == today;
                final hours = salonDetail.openingHours[day] ?? 'Closed';
                final isClosedDay = hours.toLowerCase().contains('closed');
                return Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isToday ? '$day · Today' : day,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight:
                              isToday ? FontWeight.w700 : FontWeight.w400,
                          color: isToday ? primaryText : mutedText,
                        ),
                      ),
                      Text(
                        hours,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: isClosedDay || isToday
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: isClosedDay
                              ? const Color(0xFFD93025)
                              : (isToday ? primaryText : mutedText),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          // Weekly days off already read "Closed" in the list above; the
          // holiday row is only for one-off closures (Figma 10).
          _UpcomingHolidayNote(
            storeId: salonDetail.id,
            isDarkMode: isDarkMode,
          ),
        ],
      ),
    );
  }

  static Widget _buildSectionShimmer(
    BuildContext context,
    String title,
    bool isDarkMode,
    GlobalKey? sectionKey,
  ) {
    return Container(
      key: sectionKey,
      padding: EdgeInsets.symmetric(
        horizontal: AppSizes.paddingL,
        vertical: AppSizes.paddingM,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: isDarkMode
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
            ),
          ),
          AppSizes.heightM,
          if (title == 'Services')
            SalonDetailsShimmers.buildServicesShimmer(context, isDarkMode)
          else if (title == 'About')
            SalonDetailsShimmers.buildAboutShimmer(context, isDarkMode)
          else if (title == 'Amenities')
            SalonDetailsShimmers.buildAmbientsShimmer(context, isDarkMode)
          else if (title == 'Team')
            SalonDetailsShimmers.buildTeamShimmer(context, isDarkMode)
          else if (title == 'Reviews')
            SalonDetailsShimmers.buildReviewsShimmer(context, isDarkMode)
          else if (title == 'Opening Hours')
            SalonDetailsShimmers.buildOpeningHoursShimmer(context, isDarkMode)
          else if (title == 'Location')
            SalonDetailsShimmers.buildLocationShimmer(context, isDarkMode)
          else
            const SizedBox(height: 200),
        ],
      ),
    );
  }

  static List<Widget> buildSectionShimmers({
    required BuildContext context,
    required List<String> tabs,
    required bool isDarkMode,
    required Map<String, GlobalKey> sectionKeys,
  }) {
    return tabs
        .map((tab) => _buildSectionShimmer(
              context,
              tab,
              isDarkMode,
              sectionKeys[tab],
            ))
        .toList();
  }
}

class _RichMarkdownBoldText extends StatelessWidget {
  final String text;
  final TextStyle baseStyle;

  const _RichMarkdownBoldText({
    required this.text,
    required this.baseStyle,
  });

  @override
  Widget build(BuildContext context) {
    final pattern = RegExp(r'\*\*(.+?)\*\*');
    final matches = pattern.allMatches(text).toList();
    if (matches.isEmpty) {
      return Text(
        text.replaceAll('**', ''),
        textAlign: TextAlign.left,
        style: baseStyle,
      );
    }

    final spans = <InlineSpan>[];
    var lastEnd = 0;

    for (final match in matches) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      final boldText = match.group(1) ?? '';
      if (boldText.isNotEmpty) {
        spans.add(TextSpan(
          text: boldText,
          style: baseStyle.copyWith(fontWeight: FontWeight.w700),
        ));
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastEnd).replaceAll('**', ''),
      ));
    }

    if (spans.isEmpty) {
      return Text(
        text.replaceAll('**', ''),
        textAlign: TextAlign.left,
        style: baseStyle,
      );
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      textAlign: TextAlign.left,
    );
  }
}

/// "Holiday  Tue 22 Dec" note for one-off closures in the next 30 days. The
/// weekly hours above can't show a single closed date, so the hours said
/// "Tuesday 9 AM - 9 PM" while the slot page said Closed.
class _UpcomingHolidayNote extends StatefulWidget {
  const _UpcomingHolidayNote({
    required this.storeId,
    required this.isDarkMode,
  });

  final int storeId;
  final bool isDarkMode;

  @override
  State<_UpcomingHolidayNote> createState() => _UpcomingHolidayNoteState();
}

class _UpcomingHolidayNoteState extends State<_UpcomingHolidayNote> {
  List<String> _labels = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now();
      final fmt = DateFormat('yyyy-MM-dd');
      final response = await sl<DioClient>().get(
        ApiRoutes.storeHolidays,
        queryParameters: {
          'saloon_id': widget.storeId,
          'from': fmt.format(now),
          'to': fmt.format(now.add(const Duration(days: 30))),
        },
      );
      final data = response.data is Map ? response.data['data'] : null;
      final holidays = data is Map ? data['holidays'] : null;
      if (holidays is! List) return;
      final labels = <String>[];
      for (final h in holidays.whereType<Map>()) {
        final date = DateTime.tryParse(h['date']?.toString() ?? '');
        if (date == null) continue;
        final reason = h['reason']?.toString().trim() ?? '';
        final day = DateFormat('EEE, d MMM').format(date);
        labels.add(reason.isEmpty ? day : '$day for $reason');
        if (labels.length == 3) break;
      }
      if (mounted) setState(() => _labels = labels);
    } catch (_) {
      // The note is a courtesy: no holidays shown if it can't be loaded.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_labels.isEmpty) return const SizedBox.shrink();
    final dark = widget.isDarkMode;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        key: const Key('upcoming_holiday_note'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF3A2D1A) : const Color(0xFFFDF1DF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Holiday  ',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: dark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                ),
              ),
              TextSpan(
                text: 'Closed on ${_labels.join('; ')}',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: dark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
