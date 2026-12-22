import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class ReviewSummaryWidget extends StatelessWidget {
  final double averageRating;
  final int totalReviews;
  final Map<int, int> starCounts; // star rating (5-1) -> count

  const ReviewSummaryWidget({
    super.key,
    required this.averageRating,
    required this.totalReviews,
    required this.starCounts,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final secondaryText = isDarkMode
        ? AppColors.textSecondaryDark
        : HomeDesignTokens.textSecondary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: isDarkMode ? null : HomeDesignTokens.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                averageRating.toStringAsFixed(1),
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  fontSize: 34,
                  height: 1.0,
                  letterSpacing: -0.5,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (index) {
                  final filled = index < averageRating.round();
                  return Padding(
                    padding: EdgeInsets.only(right: index < 4 ? 2 : 0),
                    child: Icon(
                      Icons.star_rounded,
                      color: filled ? primaryText : const Color(0xFFD9DDE2),
                      size: 13,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 6),
              Text(
                '$totalReviews ${totalReviews == 1 ? 'rating' : 'ratings'}',
                style: GoogleFonts.inter(
                  color: secondaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              children: [
                for (var s = 5; s >= 1; s--) ...[
                  _buildStarProgressBar(
                    s,
                    starCounts[s] ?? 0,
                    totalReviews,
                    primaryText,
                    secondaryText,
                  ),
                  if (s > 1) const SizedBox(height: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarProgressBar(
    int stars,
    int count,
    int total,
    Color fillColor,
    Color labelColor,
  ) {
    final percentage = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;

    return Row(
      children: [
        SizedBox(
          width: 12,
          child: Text(
            '$stars',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: labelColor,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: const Color(0xFFE9EBEE),
              valueColor: AlwaysStoppedAnimation<Color>(fillColor),
              minHeight: 6,
            ),
          ),
        ),
      ],
    );
  }
}
