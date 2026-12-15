import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';

/// Shared visual tokens & structural widgets for Section `10 · Account, wallet & support`.
abstract final class AccountTokens {
  static const pageBg = Color(0xFFF5F7FA);
  static const cardBorder = Color(0xFFEAEEF3);
  static const rowDivider = Color(0xFFF1F4F8);
  static const iconTileGray = Color(0xFFF2F4F7);
  static const iceBg = Color(0xFFEAF3FE);
  static const iceBorder = Color(0xFFC9DFFA);
  static const skyButton = Color(0xFFA7CDF5);
  static const linkBlue = Color(0xFF1E6FD9);
  static const badgeBlueText = Color(0xFF1D5FB8);
  static const darkCard = Color(0xFF22272E);
  static const darkAccentCircle = Color(0xFF2B313A);
  static const darkChipBg = Color(0xFF333B45);
  static const mutedOverline = Color(0xFF8A94A6);
  static const mutedText = Color(0xFF647082);
  static const greenBg = Color(0xFFE3F5EC);
  static const greenText = Color(0xFF1B8A5A);
  static const requiredRed = Color(0xFFDC2626);
}

class AccountTopBar extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  const AccountTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final fg = isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final border = isDark ? AppColors.borderDark : AccountTokens.cardBorder;

    return Container(
      color: bg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SafeArea(
            bottom: false,
            child: SizedBox(
              height: 54,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        size: 26,
                        color: fg,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: fg,
                        ),
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: border),
        ],
      ),
    );
  }
}

class AccountSectionOverline extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;

  const AccountSectionOverline(
    this.text, {
    super.key,
    this.padding = const EdgeInsets.only(bottom: 8, left: 2),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: padding,
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
          color:
              isDark ? AppColors.textSecondaryDark : AccountTokens.mutedOverline,
        ),
      ),
    );
  }
}

class AccountGroupedCard extends StatelessWidget {
  final List<Widget> children;
  final double radius;
  final double dividerIndent;

  const AccountGroupedCard({
    super.key,
    required this.children,
    this.radius = 16,
    this.dividerIndent = 16,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AccountTokens.cardBorder;
    final divider = isDark ? AppColors.dividerDark : AccountTokens.rowDivider;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
        boxShadow: HomeDesignTokens.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: divider,
                  indent: dividerIndent,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class AccountAvatar extends StatelessWidget {
  final String name;
  final String imageUrl;
  final double size;
  final double fontSize;

  const AccountAvatar({
    super.key,
    required this.name,
    required this.imageUrl,
    this.size = 56,
    this.fontSize = 22,
  });

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'G';
    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF2D333B) : AccountTokens.darkCard;

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: bg,
        alignment: Alignment.center,
        child: imageUrl.trim().isNotEmpty
            ? CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                width: size,
                height: size,
                errorWidget: (_, __, ___) => _monogram(),
                placeholder: (_, __) => _monogram(),
              )
            : _monogram(),
      ),
    );
  }

  Widget _monogram() {
    return Text(
      _initial,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );
  }
}
