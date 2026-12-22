import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/review_card.dart';
import 'package:tressy/shared/widgets/review_summary_widget.dart';

class SalonReviewsSection extends StatefulWidget {
  final bool isDarkMode;
  final SalonDetailEntity salonDetail;
  final int activeReviewFilterIndex;
  final ValueChanged<int> onReviewFilterChanged;
  final VoidCallback? onSeeAll;

  const SalonReviewsSection({
    super.key,
    required this.isDarkMode,
    required this.salonDetail,
    required this.activeReviewFilterIndex,
    required this.onReviewFilterChanged,
    this.onSeeAll,
  });

  /// Words that put a review under a topic (same lists the server counts with).
  static const Map<String, List<String>> topicWords = {
    'hygiene': ['clean', 'hygien', 'sanit'],
    'on_time': ['punctual', 'on time', 'on-time', 'zero waiting', 'no wait', 'quick'],
    'staff': ['staff', 'stylist', 'team', 'courteous', 'polite', 'welcoming', 'friendly', 'skilled'],
    'value': ['pricing', 'price', 'rupee', 'worth', 'value', 'afford'],
    'ambience': ['ambiance', 'ambience', 'lounge', 'music', 'decor'],
  };

  static bool mentionsTopic(String text, String key) {
    final lower = text.toLowerCase();
    return (topicWords[key] ?? const []).any(lower.contains);
  }

  @override
  State<SalonReviewsSection> createState() => _SalonReviewsSectionState();
}

class _SalonReviewsSectionState extends State<SalonReviewsSection> {
  /// null = "Most relevant" (all reviews); otherwise a topic key.
  String? _topic;

  bool get isDarkMode => widget.isDarkMode;
  SalonDetailEntity get salonDetail => widget.salonDetail;
  int get activeReviewFilterIndex => widget.activeReviewFilterIndex;
  ValueChanged<int> get onReviewFilterChanged => widget.onReviewFilterChanged;

  @override
  Widget build(BuildContext context) {
    return _buildReviewsSection(context, isDarkMode, salonDetail);
  }

  Widget _chip(String label, bool isActive, VoidCallback onTap, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(right: last ? 0 : 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive
                ? (isDarkMode
                    ? const Color(0xFF1E3A5F)
                    : HomeDesignTokens.accentBlueBg)
                : (isDarkMode
                    ? AppColors.surfaceDark
                    : HomeDesignTokens.surface),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isActive
                  ? (isDarkMode ? Colors.white : HomeDesignTokens.textPrimary)
                  : (isDarkMode
                      ? AppColors.borderDark
                      : HomeDesignTokens.border),
              width: isActive ? 1.2 : 1,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: isDarkMode
                  ? AppColors.textPrimaryDark
                  : HomeDesignTokens.textPrimary,
              fontSize: 13,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReviewsSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    if (salonDetail.reviews.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.paddingXL),
          child: Column(
            children: [
              Icon(
                Icons.rate_review_outlined,
                size: 48,
                color: isDarkMode
                    ? AppColors.textSecondaryDark.withValues(alpha: 0.5)
                    : AppColors.textSecondary.withValues(alpha: 0.5),
              ),
              SizedBox(height: AppSizes.spaceM),
              Text(
                'No reviews yet',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
              SizedBox(height: AppSizes.spaceS),
              Text(
                'Be the first to review this salon',
                style: context.textTheme.bodySmall?.copyWith(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final starCounts = SalonDetailsPageCubit.calculateStarCounts(
      salonDetail.reviews,
    );
    final totalReviews = salonDetail.reviewCount;
    final topics = salonDetail.reviewTopics;
    final useTopics = topics.isNotEmpty;
    final filteredReviews = useTopics
        ? (_topic == null
            ? salonDetail.reviews
            : salonDetail.reviews
                .where((r) => SalonReviewsSection.mentionsTopic(r.reviewText, _topic!))
                .toList())
        : (activeReviewFilterIndex == 0
            ? salonDetail.reviews
            : salonDetail.reviews
                .where((r) => r.rating.round() == (6 - activeReviewFilterIndex))
                .toList());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ReviewSummaryWidget(
            averageRating: salonDetail.rating,
            totalReviews: totalReviews,
            starCounts: starCounts,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 36,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: useTopics
                  // Figma: topic buttons such as "Hygiene · 212", "On time · 180".
                  ? [
                      _chip('Most relevant', _topic == null,
                          () => setState(() => _topic = null)),
                      for (var i = 0; i < topics.length; i++)
                        _chip(
                          '${topics[i].label} · ${topics[i].count}',
                          _topic == topics[i].key,
                          () => setState(() => _topic =
                              _topic == topics[i].key ? null : topics[i].key),
                          last: i == topics.length - 1,
                        ),
                    ]
                  : List.generate(6, (index) {
                      final isActive = activeReviewFilterIndex == index;
                      final label = index == 0
                          ? 'Most relevant'
                          : '${6 - index} ★ · ${starCounts[6 - index] ?? 0}';
                      return _chip(label, isActive,
                          () => onReviewFilterChanged(index),
                          last: index == 5);
                    }),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (filteredReviews.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              useTopics
                  ? 'No reviews mention this yet.'
                  : 'No ${6 - activeReviewFilterIndex}-star reviews yet.',
              style: GoogleFonts.inter(
                color: HomeDesignTokens.textSecondary,
                fontSize: 13,
              ),
            ),
          )
        else
          SizedBox(
            height: 150,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: filteredReviews.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final review = filteredReviews[index];
                return ReviewCard(
                  width: 266,
                  margin: EdgeInsets.zero,
                  userName: review.userName,
                  userImage: review.userImage,
                  timeAgo: review.timeAgo,
                  rating: review.rating,
                  reviewText: review.reviewText,
                );
              },
            ),
          ),
      ],
    );
  }
}
