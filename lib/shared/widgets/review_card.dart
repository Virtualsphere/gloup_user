import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class ReviewCard extends StatelessWidget {
  final String userName;
  final String? userImage; // Optional profile image URL
  final String timeAgo;
  final double rating;
  final String reviewText;
  final double? width;
  final EdgeInsetsGeometry? margin;

  const ReviewCard({
    super.key,
    required this.userName,
    this.userImage,
    required this.timeAgo,
    required this.rating,
    required this.reviewText,
    this.width,
    this.margin,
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
      width: width,
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDarkMode ? null : HomeDesignTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildProfileAvatar(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                        fontSize: 14,
                        height: 18 / 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeAgo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: secondaryText,
                        fontSize: 12,
                        height: 15 / 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: HomeDesignTokens.ratingPillBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      rating.toStringAsFixed(rating % 1 == 0 ? 0 : 1),
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.star_rounded,
                      color: Colors.white,
                      size: 11,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            reviewText,
            maxLines: width != null ? 3 : null,
            overflow: width != null ? TextOverflow.ellipsis : null,
            style: GoogleFonts.inter(
              color: primaryText,
              fontSize: 13,
              height: 18 / 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileAvatar() {
    if (userImage != null && userImage!.isNotEmpty) {
      return Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(shape: BoxShape.circle),
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: userImage!,
            fit: BoxFit.cover,
            width: 34,
            height: 34,
            memCacheWidth: 68,
            memCacheHeight: 68,
            errorWidget: (context, url, error) => _buildInitialAvatar(),
          ),
        ),
      );
    }
    return _buildInitialAvatar();
  }

  Widget _buildInitialAvatar() {
    final initial = userName.isNotEmpty ? userName[0].toUpperCase() : '?';

    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        color: HomeDesignTokens.accentBlueBg,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          initial,
          style: GoogleFonts.inter(
            color: HomeDesignTokens.accentBlue,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
