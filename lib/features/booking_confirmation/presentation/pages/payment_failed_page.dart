import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';

/// Action chosen by the user on [PaymentFailedPage].
enum PaymentFailedAction {
  retrySameMethod,
  tryAnotherMethod,
  contactSupport,
}

/// Full-screen "24 Payment failed" page matching Figma node 71-2 section.
class PaymentFailedPage extends StatefulWidget {
  final double amount;
  final String paymentMethod;
  final String reason;
  final String salonName;
  final String slotSummary;

  const PaymentFailedPage({
    super.key,
    required this.amount,
    this.paymentMethod = 'Razorpay · UPI / Card',
    required this.reason,
    required this.salonName,
    required this.slotSummary,
  });

  static Future<PaymentFailedAction?> show(
    BuildContext context, {
    required double amount,
    String paymentMethod = 'Razorpay · UPI / Card',
    required String reason,
    required String salonName,
    required String slotSummary,
  }) {
    return Navigator.of(context).push<PaymentFailedAction>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PaymentFailedPage(
          amount: amount,
          paymentMethod: paymentMethod,
          reason: reason,
          salonName: salonName,
          slotSummary: slotSummary,
        ),
      ),
    );
  }

  @override
  State<PaymentFailedPage> createState() => _PaymentFailedPageState();
}

class _PaymentFailedPageState extends State<PaymentFailedPage> {
  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  Timer? _holdTimer;
  int _holdSecondsLeft = 9 * 60 + 41;

  @override
  void initState() {
    super.initState();
    _holdTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_holdSecondsLeft > 0) {
        setState(() => _holdSecondsLeft--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? AppColors.backgroundDark : Colors.white;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF1C2329);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE6EBF0);
    const errorBrick = Color(0xFFB8442C);
    const amberText = Color(0xFF8B571A);

    final amountStr = '₹${_inrFormat.format(widget.amount.round())}';
    final cleanReason = widget.reason.trim().isNotEmpty
        ? widget.reason.trim()
        : 'Bank server not responding';

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top close button
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 6, right: 12),
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: titleColor, size: 24),
                  tooltip: 'Close',
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  children: [
                    // Hero blush + terracotta ! badge
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF331B16)
                            : const Color(0xFFFAE6E1),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(
                          color: errorBrick,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '!',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Payment failed',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Your bank couldn't process $amountStr. If money was debited, it will be refunded in 3–5 working days.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Slot held countdown amber banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF2D2114)
                            : const Color(0xFFFBF0DF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDarkMode
                              ? const Color(0xFF6B461B)
                              : const Color(0xFFF0D5B0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Your slot is held for you',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: amberText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${widget.slotSummary} at ${widget.salonName}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF9A6324),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? AppColors.surfaceDark
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _formatCountdown(_holdSecondsLeft),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                                color: amberText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Details card (Amount, Method, Reason)
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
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
                        children: [
                          _DetailRow(
                            label: 'Amount',
                            value: amountStr,
                            mutedColor: mutedColor,
                            valueColor: titleColor,
                          ),
                          Divider(height: 1, thickness: 1, color: borderColor),
                          _DetailRow(
                            label: 'Method',
                            value: widget.paymentMethod,
                            mutedColor: mutedColor,
                            valueColor: titleColor,
                          ),
                          Divider(height: 1, thickness: 1, color: borderColor),
                          _DetailRow(
                            label: 'Reason',
                            value: cleanReason,
                            mutedColor: mutedColor,
                            valueColor: titleColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom action buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context)
                          .pop(PaymentFailedAction.retrySameMethod),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1C2329),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Retry $amountStr',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context)
                          .pop(PaymentFailedAction.tryAnotherMethod),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: titleColor,
                        side: BorderSide(color: borderColor, width: 1.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Pay using another method',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.of(context)
                        .pop(PaymentFailedAction.contactSupport),
                    child: Text(
                      'Need help? Contact support',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color mutedColor;
  final Color valueColor;

  const _DetailRow({
    required this.label,
    required this.value,
    required this.mutedColor,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              color: mutedColor,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
