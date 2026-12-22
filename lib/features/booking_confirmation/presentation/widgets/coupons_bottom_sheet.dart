import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';

/// UI model for coupons displayed in Review & Confirm and the coupons sheet.
class CouponData {
  final int id;
  final int discountAmount;
  final String couponCode;
  final String discountType; // 'flat' | 'percentage'
  final String? description;
  final DateTime? expiryDate;

  CouponData({
    required this.discountAmount,
    required this.couponCode,
    required this.id,
    this.discountType = 'flat',
    this.description,
    this.expiryDate,
  });
}

/// Shows the Figma "Coupons & offers" bottom sheet.
/// Returns the selected/validated coupon code when applied, or `null` when
/// dismissed without changes.
Future<String?> showCouponsBottomSheet(
  BuildContext context, {
  required List<CouponData> coupons,
  required String? selectedCouponCode,
  required double serviceAmount,
  Future<bool> Function(String code)? onValidateCode,
  String heading = 'BEST FOR THIS BOOKING',
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => _CouponsSheetContent(
      coupons: coupons,
      selectedCouponCode: selectedCouponCode,
      serviceAmount: serviceAmount,
      onValidateCode: onValidateCode,
      heading: heading,
    ),
  );
}

class _CouponsSheetContent extends StatefulWidget {
  final List<CouponData> coupons;
  final String? selectedCouponCode;
  final double serviceAmount;
  final Future<bool> Function(String code)? onValidateCode;
  final String heading;

  const _CouponsSheetContent({
    required this.coupons,
    required this.selectedCouponCode,
    required this.serviceAmount,
    this.onValidateCode,
    required this.heading,
  });

  @override
  State<_CouponsSheetContent> createState() => _CouponsSheetContentState();
}

class _CouponsSheetContentState extends State<_CouponsSheetContent> {
  final TextEditingController _codeController = TextEditingController();
  bool _isValidatingManual = false;
  String? _manualError;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(() {
      if (_manualError != null) {
        setState(() => _manualError = null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submitManualCode() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty || _isValidatingManual) return;

    final match = widget.coupons.where(
      (c) => c.couponCode.trim().toUpperCase() == code,
    );
    if (match.isNotEmpty) {
      final coupon = match.first;
      final minRequired = coupon.discountAmount.toDouble() + 30;
      if (widget.serviceAmount < minRequired) {
        final needed = (minRequired - widget.serviceAmount).ceil();
        setState(() {
          _manualError = 'Add services worth ₹$needed more to unlock $code';
        });
        return;
      }
      if (mounted) Navigator.pop(context, coupon.couponCode);
      return;
    }

    if (widget.onValidateCode != null) {
      setState(() {
        _isValidatingManual = true;
        _manualError = null;
      });
      final valid = await widget.onValidateCode!(code);
      if (!mounted) return;
      setState(() => _isValidatingManual = false);
      if (valid) {
        Navigator.pop(context, code);
      } else {
        setState(() {
          _manualError = 'Coupon code "$code" is invalid or expired';
        });
      }
      return;
    }

    setState(() {
      _manualError = 'Coupon code "$code" not found';
    });
  }

  double _resolvedSavings(CouponData coupon) {
    if (coupon.discountType == 'percentage') {
      return (coupon.discountAmount / 100) * widget.serviceAmount;
    }
    return coupon.discountAmount.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final primaryText = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedText = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  decoration: BoxDecoration(
                    color: isDarkMode ? AppColors.borderDark : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Title & close button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Coupons & offers',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close, color: primaryText, size: 22),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              // Enter coupon code box
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDarkMode ? AppColors.backgroundDark : const Color(0xFFFAFAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  padding: const EdgeInsets.only(left: 14, right: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeController,
                          textCapitalization: TextCapitalization.characters,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: primaryText,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Enter coupon code',
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: mutedText.withValues(alpha: 0.8),
                            ),
                            // The theme's filled input would paint a second shade
                            // inside this container.
                            filled: false,
                            fillColor: Colors.transparent,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onSubmitted: (_) => _submitManualCode(),
                        ),
                      ),
                      TextButton(
                        onPressed: _codeController.text.trim().isNotEmpty && !_isValidatingManual
                            ? _submitManualCode
                            : null,
                        child: _isValidatingManual
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                'APPLY',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  color: _codeController.text.trim().isNotEmpty
                                      ? const Color(0xFF2E6FA6)
                                      : const Color(0xFF9CA3AF),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_manualError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 6, 20, 0),
                  child: Text(
                    _manualError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              // Section title
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  widget.heading,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: mutedText,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Coupon ticket list
              if (widget.coupons.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      'No coupons available for this booking right now',
                      style: TextStyle(fontSize: 14, color: mutedText),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                    itemCount: widget.coupons.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final coupon = widget.coupons[index];
                      final minAmountRequired = coupon.discountAmount.toDouble() + 30;
                      final isEligible = widget.serviceAmount >= minAmountRequired;
                      final amountNeeded = (minAmountRequired - widget.serviceAmount)
                          .clamp(0.0, double.infinity);
                      final isApplied = widget.selectedCouponCode == coupon.couponCode;
                      final savings = _resolvedSavings(coupon).round();
                      final progress = minAmountRequired > 0
                          ? (widget.serviceAmount / minAmountRequired).clamp(0.0, 1.0)
                          : 1.0;

                      return _CouponTicketCard(
                        coupon: coupon,
                        isApplied: isApplied,
                        isEligible: isEligible,
                        savings: savings,
                        amountNeeded: amountNeeded.round(),
                        progress: progress,
                        isDarkMode: isDarkMode,
                        onTap: () {
                          if (!isEligible) return;
                          Navigator.pop(context, coupon.couponCode);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CouponTicketCard extends StatelessWidget {
  final CouponData coupon;
  final bool isApplied;
  final bool isEligible;
  final int savings;
  final int amountNeeded;
  final double progress;
  final bool isDarkMode;
  final VoidCallback onTap;

  const _CouponTicketCard({
    required this.coupon,
    required this.isApplied,
    required this.isEligible,
    required this.savings,
    required this.amountNeeded,
    required this.progress,
    required this.isDarkMode,
    required this.onTap,
  });

  String _stubLabel() {
    if (coupon.discountType == 'percentage') {
      return '${coupon.discountAmount}%\nOFF';
    }
    return '₹${coupon.discountAmount}\nOFF';
  }

  String _descriptionText() {
    final desc = coupon.description?.trim();
    if (desc != null && desc.isNotEmpty) return desc;
    if (coupon.discountType == 'percentage') {
      return '${coupon.discountAmount}% off on this booking';
    }
    return 'Flat ₹${coupon.discountAmount} off on this booking';
  }

  String? _expirySuffix() {
    if (coupon.expiryDate == null) return null;
    final formatted = DateFormat('d MMM').format(coupon.expiryDate!.toLocal());
    return 'Valid till $formatted';
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0);
    final stubBg = isEligible
        ? (isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF2FC))
        : (isDarkMode ? AppColors.backgroundDark : const Color(0xFFF3F4F6));
    final stubColor = isEligible
        ? const Color(0xFF2E6FA6)
        : (isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF9CA3AF));
    final titleColor = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final subColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    final expiry = _expirySuffix();
    // Figma 28: the saving in green on every coupon that works here.
    final rightSubtitle = isApplied || isEligible
        ? [
            'You save ₹$savings on this booking',
            if (!isApplied && expiry != null) expiry,
          ].join(' · ')
        : 'Add services worth ₹$amountNeeded more to unlock';

    return InkWell(
      onTap: isEligible ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left tinted discount stub
              Container(
                width: 68,
                color: stubBg,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
                child: Text(
                  _stubLabel(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                    color: stubColor,
                  ),
                ),
              ),
              // Right details body
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _DashedCodeBadge(
                            code: coupon.couponCode,
                            isEligible: isEligible,
                            isDarkMode: isDarkMode,
                          ),
                          const Spacer(),
                          Text(
                            isApplied
                                ? 'Applied'
                                : (isEligible ? 'Apply' : 'Locked'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isApplied
                                  ? const Color(0xFF16A34A)
                                  : (isEligible
                                      ? const Color(0xFF2E6FA6)
                                      : const Color(0xFF9CA3AF)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _descriptionText(),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isEligible ? titleColor : subColor,
                        ),
                      ),
                      if (!isEligible) ...[
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            backgroundColor: isDarkMode
                                ? AppColors.backgroundDark
                                : const Color(0xFFE5E7EB),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF2E6FA6),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        rightSubtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: isApplied || isEligible
                              ? const Color(0xFF16A34A)
                              : subColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedCodeBadge extends StatelessWidget {
  final String code;
  final bool isEligible;
  final bool isDarkMode;

  const _DashedCodeBadge({
    required this.code,
    required this.isEligible,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isEligible
        ? (isDarkMode ? AppColors.borderDark : const Color(0xFFD1D5DB))
        : (isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB));
    final textColor = isEligible
        ? (isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827))
        : (isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF9CA3AF));

    return CustomPaint(
      painter: _DashedBorderPainter(
        color: borderColor,
        radius: 6,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          code,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 4.0;
    const dashGap = 3.0;

    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
