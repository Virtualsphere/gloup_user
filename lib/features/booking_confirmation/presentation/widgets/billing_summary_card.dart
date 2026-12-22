import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';

class BillingSummaryCard extends StatelessWidget {
  final double serviceAmount;
  final double? couponDiscount;
  final String? appliedCouponCode;
  final double serviceDiscount;
  final double gstPercentage;
  final double platformFee;
  final bool isPlatformFeeWaived;
  final double gloupCash;

  const BillingSummaryCard({
    super.key,
    required this.serviceAmount,
    this.couponDiscount,
    this.appliedCouponCode,
    this.serviceDiscount = 0,
    this.gstPercentage = 5.0,
    this.platformFee = 3.0,
    this.isPlatformFeeWaived = false,
    this.gloupCash = 0,
  });

  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  static String _formatRupees(num value) => '₹${_inrFormat.format(value.round())}';

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFEAEEF4);
    final labelColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF4B5563);
    final valueColor = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final headerColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    const greenColor = Color(0xFF16A34A);

    final discountedBase =
        (serviceAmount - serviceDiscount - (couponDiscount ?? 0))
            .clamp(0.0, double.infinity);
    final gstAmount = discountedBase * (gstPercentage / 100);
    final effectivePlatformFee = isPlatformFeeWaived ? 0.0 : platformFee;
    final billTotal = discountedBase + gstAmount + effectivePlatformFee;
    // The wallet is a way of paying, not a discount: GST stays on the bill and
    // the wallet only reduces what is charged.
    final walletPaid = gloupCash.clamp(0.0, billTotal).toDouble();
    final finalTotal = billTotal - walletPaid;

    final totalSavings = serviceDiscount + (couponDiscount ?? 0);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BILL DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: headerColor,
            ),
          ),
          const SizedBox(height: 12),
          _BillRow(
            label: 'Item total',
            value: _formatRupees(serviceAmount),
            labelColor: labelColor,
            valueColor: valueColor,
          ),
          if (serviceDiscount > 0) ...[
            const SizedBox(height: 8),
            _BillRow(
              label: 'Salon discount',
              value: '− ${_formatRupees(serviceDiscount)}',
              labelColor: labelColor,
              valueColor: greenColor,
            ),
          ],
          if ((couponDiscount ?? 0) > 0) ...[
            const SizedBox(height: 8),
            _BillRow(
              label: appliedCouponCode != null && appliedCouponCode!.isNotEmpty
                  ? 'Coupon ($appliedCouponCode)'
                  : 'Coupon discount',
              value: '− ${_formatRupees(couponDiscount!)}',
              labelColor: labelColor,
              valueColor: greenColor,
            ),
          ],
          if (gstAmount > 0) ...[
            const SizedBox(height: 8),
            _BillRow(
              label: 'GST (${gstPercentage.toStringAsFixed(0)}%)',
              value: _formatRupees(gstAmount),
              labelColor: labelColor,
              valueColor: valueColor,
            ),
          ],
          const SizedBox(height: 8),
          _BillRow(
            label: 'Platform fee',
            value: isPlatformFeeWaived ? 'FREE' : _formatRupees(effectivePlatformFee),
            labelColor: labelColor,
            valueColor: isPlatformFeeWaived ? greenColor : valueColor,
          ),
          if (walletPaid > 0) ...[
            const SizedBox(height: 8),
            _BillRow(
              label: 'Paid via GloUp Wallet',
              value: '− ${_formatRupees(walletPaid)}',
              labelColor: labelColor,
              valueColor: greenColor,
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: _DashedHorizontalLine(color: borderColor),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'To pay',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
              Text(
                _formatRupees(finalTotal),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ],
          ),
          if (totalSavings > 0) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF2FC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_offer_outlined,
                    size: 15,
                    color: Color(0xFF2E6FA6),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "You're saving ${_formatRupees(totalSavings)} on this booking",
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2E6FA6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  const _BillRow({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: labelColor,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _DashedHorizontalLine extends StatelessWidget {
  final Color color;

  const _DashedHorizontalLine({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DashedLinePainter(color: color)),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset((x + dash).clamp(0, size.width), 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
