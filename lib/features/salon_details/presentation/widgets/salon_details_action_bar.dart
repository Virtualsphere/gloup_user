import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/salon_detail_design_tokens.dart';
import 'package:tressy/core/router/route_names.dart';

class SalonDetailsActionBar extends StatelessWidget {
  final bool isCollapsed;
  final bool isDarkMode;
  final VoidCallback? onShare;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  const SalonDetailsActionBar({
    super.key,
    required this.isCollapsed,
    required this.isDarkMode,
    this.onShare,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  static double barHeight(BuildContext context) =>
      MediaQuery.of(context).padding.top + 56.0;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: topPad + 56.0,
      child: Container(
        color: isCollapsed
            ? (isDarkMode ? AppColors.surfaceDark : Colors.white)
            : Colors.transparent,
        padding: EdgeInsets.fromLTRB(
          AppSizes.paddingM,
          topPad + AppSizes.paddingS,
          AppSizes.paddingM,
          AppSizes.paddingS,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              decoration: BoxDecoration(
                color: isCollapsed
                    ? Colors.transparent
                    : SalonDetailDesignTokens.heroControlBg,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                padding: EdgeInsets.all(AppSizes.paddingXS),
                constraints: const BoxConstraints(),
                icon: Icon(
                  Icons.arrow_back_ios_new,
                  color: isCollapsed
                      ? (isDarkMode ? AppColors.white : AppColors.black)
                      : SalonDetailDesignTokens.heroControlIcon,
                  size: AppSizes.iconS,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: isCollapsed
                        ? Colors.transparent
                        : SalonDetailDesignTokens.heroControlBg,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    padding: EdgeInsets.all(AppSizes.paddingXS),
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      Icons.search_rounded,
                      color: isCollapsed
                          ? (isDarkMode ? AppColors.white : AppColors.black)
                          : SalonDetailDesignTokens.heroControlIcon,
                      size: AppSizes.iconS,
                    ),
                    onPressed: () =>
                        GoRouter.of(context).push(RouteNames.salonSearch),
                  ),
                ),
                SizedBox(width: AppSizes.spaceS),
                if (onToggleFavorite != null) ...[
                  Container(
                    decoration: BoxDecoration(
                      color: isCollapsed
                          ? Colors.transparent
                          : SalonDetailDesignTokens.heroControlBg,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      padding: EdgeInsets.all(AppSizes.paddingXS),
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFavorite
                            ? const Color(0xFFEF4444)
                            : (isCollapsed
                                ? (isDarkMode ? AppColors.white : AppColors.black)
                                : SalonDetailDesignTokens.heroControlIcon),
                        size: AppSizes.iconS,
                      ),
                      onPressed: onToggleFavorite,
                    ),
                  ),
                  SizedBox(width: AppSizes.spaceS),
                ],
                if (onShare != null)
                  Container(
                    decoration: BoxDecoration(
                      color: isCollapsed
                          ? Colors.transparent
                          : SalonDetailDesignTokens.heroControlBg,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      padding: EdgeInsets.all(AppSizes.paddingXS),
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        Icons.share,
                        color: isCollapsed
                            ? (isDarkMode ? AppColors.white : AppColors.black)
                            : SalonDetailDesignTokens.heroControlIcon,
                        size: AppSizes.iconS,
                      ),
                      onPressed: onShare,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
