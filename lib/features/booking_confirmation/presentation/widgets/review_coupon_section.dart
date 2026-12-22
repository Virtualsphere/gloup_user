import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_colors.dart';

/// Displays either the applied coupon card + "Remove" CTA or an "Apply coupon" card,
/// along with the "View all coupons >" link underneath as shown in Figma 11-2.
class ReviewCouponSection extends StatelessWidget {
  final bool isLoggedIn;
  final bool isLoading;
  final String? appliedCouponCode;
  final int appliedSavings;
  final int availableCount;
  final VoidCallback onOpenCouponsSheet;
  final VoidCallback onRemoveCoupon;

  const ReviewCouponSection({
    super.key,
    required this.isLoggedIn,
    this.isLoading = false,
    required this.appliedCouponCode,
    required this.appliedSavings,
    required this.availableCount,
    required this.onOpenCouponsSheet,
    required this.onRemoveCoupon,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFEAEEF4);
    final titleColor = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final iconBoxBg = isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF2FC);
    const blueColor = Color(0xFF2E6FA6);
    const greenColor = Color(0xFF16A34A);

    final hasApplied = appliedCouponCode != null && appliedCouponCode!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: hasApplied ? null : onOpenCouponsSheet,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1),
                boxShadow: isDarkMode
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x0A0F172A),
                          blurRadius: 12,
                          offset: Offset(0, 2),
                        ),
                      ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconBoxBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.percent_rounded,
                      size: 18,
                      color: blueColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: isLoading
                        ? Text(
                            'Checking available offers...',
                            style: TextStyle(fontSize: 13.5, color: mutedColor),
                          )
                        : hasApplied
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$appliedCouponCode applied',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: titleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'You saved ₹$appliedSavings with this coupon',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: greenColor,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Apply coupon',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: titleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    !isLoggedIn
                                        ? 'Sign in to unlock offers on this booking'
                                        : availableCount > 0
                                            ? '$availableCount ${availableCount == 1 ? 'offer' : 'offers'} available'
                                            : 'Enter a promo code or check offers',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                  const SizedBox(width: 8),
                  if (hasApplied)
                    GestureDetector(
                      onTap: onRemoveCoupon,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: Text(
                          'Remove',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF4B5563),
                          ),
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: mutedColor,
                    ),
                ],
              ),
            ),
          ),
          if (isLoggedIn) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onOpenCouponsSheet,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.local_offer_outlined,
                      size: 15,
                      color: blueColor,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'View all coupons',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: blueColor,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: blueColor,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
