import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? disabledBackgroundColor;
  final Color? disabledTextColor;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Widget? icon;
  final double? fontSize;
  final FontWeight? fontWeight;

  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.backgroundColor,
    this.textColor,
    this.disabledBackgroundColor,
    this.disabledTextColor,
    this.width,
    this.height,
    this.padding,
    this.borderRadius,
    this.icon,
    this.fontSize,
    this.fontWeight,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    final isButtonDisabled = isDisabled || isLoading || onPressed == null;

    // Determine background color
    final bgColor = isButtonDisabled
        ? (disabledBackgroundColor ??
            (isDarkMode ? AppColors.borderDark : AppColors.border))
        : (backgroundColor ??
            (isDarkMode ? AppColors.onPrimary : AppColors.primaryButton));

    // Determine text color
    final txtColor = isButtonDisabled
        ? (disabledTextColor ??
            (isDarkMode
                ? AppColors.textSecondaryDark
                : AppColors.textSecondary))
        : (textColor ?? (isDarkMode ? AppColors.primary : AppColors.onPrimary));

    return SizedBox(
      width: width ?? double.infinity,
      height: height ?? AppSizes.buttonHeightMain,
      child: ElevatedButton(
        onPressed: isButtonDisabled ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: txtColor,
          disabledBackgroundColor: bgColor,
          disabledForegroundColor: txtColor,
          padding: padding ??
              EdgeInsets.symmetric(
                // Fixed-width buttons get less padding so labels aren't clipped.
                horizontal:
                    width != null ? AppSizes.paddingS : AppSizes.paddingXL,
                vertical: AppSizes.paddingM,
              ),
          shape: RoundedRectangleBorder(
            borderRadius:
                borderRadius ?? BorderRadius.circular(AppSizes.radiusM),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
        child: isLoading
            ? SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(txtColor),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    icon!,
                    SizedBox(width: AppSizes.spaceM),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        text,
                        style: context.textTheme.labelLarge?.copyWith(
                          color: txtColor,
                          fontSize: fontSize ?? 16,
                          fontWeight: fontWeight ?? FontWeight.w600,
                        ),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
