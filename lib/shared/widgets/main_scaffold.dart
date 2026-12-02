import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class MainScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainScaffold({super.key, required this.navigationShell});

  void _onTap(int index) {
    const navElements = [
      'bottom_nav_home',
      'bottom_nav_bookings',
      'bottom_nav_favorites',
      'bottom_nav_profile',
    ];
    if (index >= 0 && index < navElements.length) {
      AppAnalyticsService.instance.trackTap(navElements[index]);
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.colorScheme.brightness == Brightness.dark;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : HomeDesignTokens.surface;
    final borderColor =
        isDarkMode ? Colors.white.withValues(alpha: 0.12) : HomeDesignTokens.border;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(top: BorderSide(color: borderColor, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _buildNavItem(
                  context: context,
                  iconPath: AppIcons.icHome,
                  label: 'Home',
                  index: 0,
                  isActive: navigationShell.currentIndex == 0,
                ),
                _buildNavItem(
                  context: context,
                  iconPath: AppIcons.icCalendar,
                  label: 'Bookings',
                  index: 1,
                  isActive: navigationShell.currentIndex == 1,
                ),
                _buildNavItem(
                  context: context,
                  iconPath: AppIcons.icHeart,
                  label: 'Favorites',
                  index: 2,
                  isActive: navigationShell.currentIndex == 2,
                ),
                _buildNavItem(
                  context: context,
                  iconPath: AppIcons.profile,
                  label: 'Profile',
                  index: 3,
                  isActive: navigationShell.currentIndex == 3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required String iconPath,
    required String label,
    required int index,
    required bool isActive,
  }) {
    final isDarkMode = context.colorScheme.brightness == Brightness.dark;
    final activeColor =
        isDarkMode ? context.colorScheme.onSurface : HomeDesignTokens.textPrimary;
    final inactiveColor = isDarkMode
        ? context.colorScheme.onSurface.withValues(alpha: 0.55)
        : HomeDesignTokens.textHint;
    final itemColor = isActive ? activeColor : inactiveColor;

    return Expanded(
      child: InkWell(
        onTap: () => _onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // Active tab top indicator bar matching Figma 67-2
            Container(
              width: 46,
              height: 2.5,
              decoration: BoxDecoration(
                color: isActive ? activeColor : Colors.transparent,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 9),
            SvgPicture.asset(
              iconPath,
              width: 22,
              height: 22,
              fit: BoxFit.contain,
              colorFilter: ColorFilter.mode(itemColor, BlendMode.srcIn),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: itemColor,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
