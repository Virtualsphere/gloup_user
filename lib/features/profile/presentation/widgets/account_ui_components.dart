import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';

/// Shared visual tokens & structural widgets for Section `10 · Account, wallet & support`.
abstract final class AccountTokens {
  static const pageBg = Color(0xFFF3F4F6);
  static const cardBorder = Color(0xFFEAEEF3);
  static const rowDivider = Color(0xFFF1F4F8);
  static const iconTileGray = Color(0xFFF2F4F7);
  static const iceBg = Color(0xFFEAF3FE);
  static const iceBorder = Color(0xFFC9DFFA);
  static const skyButton = Color(0xFFA7CDF5);
  static const linkBlue = Color(0xFF2E6FA6);
  static const badgeBlueText = Color(0xFF2E6FA6);
  static const darkCard = Color(0xFF262A30);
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
                    // The title starts 52 from the left on every page (Figma).
                    SizedBox(
                      width: 52.w - 12,
                      child: IconButton(
                        onPressed:
                            onBack ?? () => Navigator.of(context).maybePop(),
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          size: 26,
                          color: fg,
                        ),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                        constraints: const BoxConstraints(minHeight: 36),
                      ),
                    ),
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

/// Outlined field with the label on the border (Edit profile, Add guest).
class AccountFloatingField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hintText;
  final Color borderColor;
  final Color textPrimary;
  final Color textMuted;
  final FocusNode? focusNode;
  final bool readOnly;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final String? prefixText;
  final TextInputAction? textInputAction;

  const AccountFloatingField({
    super.key,
    required this.label,
    required this.controller,
    required this.hintText,
    required this.borderColor,
    required this.textPrimary,
    required this.textMuted,
    this.focusNode,
    this.readOnly = false,
    this.keyboardType,
    this.inputFormatters,
    this.suffix,
    this.onTap,
    this.onChanged,
    this.errorText,
    this.prefixText,
    this.textInputAction,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      readOnly: readOnly,
      onTap: onTap,
      onChanged: onChanged,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      style: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        errorText: errorText,
        prefixText: prefixText,
        prefixStyle: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: textMuted,
        ),
        hintStyle: TextStyle(
          fontSize: 14,
          color: textMuted.withValues(alpha: 0.7),
        ),
        suffixIcon: suffix != null
            ? Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [suffix!],
                ),
              )
            : null,
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: AccountTokens.darkCard, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AccountTokens.requiredRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
              color: AccountTokens.requiredRed, width: 1.4),
        ),
      ),
    );
  }
}

class AccountGenderPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const AccountGenderPill({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = selected
        ? (isDark ? const Color(0xFF1F2D3D) : AccountTokens.iceBg)
        : (isDark ? AppColors.surfaceDark : Colors.white);
    final border = selected
        ? (isDark ? Colors.white : AccountTokens.darkCard)
        : (isDark ? AppColors.borderDark : const Color(0xFFDDE2EA));
    final textColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? textColor : AccountTokens.linkBlue,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? (isDark ? Colors.white : AccountTokens.darkCard)
                      : const Color(0xFFB5BEC9),
                  width: selected ? 1.6 : 1.2,
                ),
              ),
              padding: const EdgeInsets.all(3.5),
              child: selected
                  ? Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            isDark ? Colors.white : AccountTokens.darkCard,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
