import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';

/// Full-screen "25 Payment pending" view shown while verifying Razorpay
/// payment confirmation with the backend, matching Figma node 71-2 section.
class PaymentPendingView extends StatefulWidget {
  final double amount;
  final String paymentMethodLabel;
  final String orderRef;
  final DateTime startedAt;
  final VoidCallback onCheckStatusNow;
  final VoidCallback onGoToMyBookings;

  const PaymentPendingView({
    super.key,
    required this.amount,
    this.paymentMethodLabel = 'Razorpay',
    required this.orderRef,
    required this.startedAt,
    required this.onCheckStatusNow,
    required this.onGoToMyBookings,
  });

  @override
  State<PaymentPendingView> createState() => _PaymentPendingViewState();
}

class _PaymentPendingViewState extends State<PaymentPendingView>
    with SingleTickerProviderStateMixin {
  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  late final AnimationController _spinController;
  Timer? _countdownTimer;
  int _secondsLeft = 12;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
    _startCountdown();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        setState(() => _secondsLeft = 12);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _spinController.dispose();
    super.dispose();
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
    final stripBg =
        isDarkMode ? AppColors.surfaceDark : const Color(0xFFEEF1F5);
    const amberText = Color(0xFF8B571A);
    const greenColor = Color(0xFF1D8348);

    final amountStr = '₹${_inrFormat.format(widget.amount.round())}';
    final timeStr = DateFormat('h:mm a').format(widget.startedAt);
    final countdownStr = '0:${_secondsLeft.toString().padLeft(2, '0')}';

    return Material(
      color: bgColor,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Animated amber pending badge
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? const Color(0xFF2D2114)
                                  : const Color(0xFFFBF0DF),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: RotationTransition(
                              turns: _spinController,
                              child: const SizedBox(
                                width: 44,
                                height: 44,
                                child: CircularProgressIndicator(
                                  strokeWidth: 4,
                                  value: 0.42,
                                  color: amberText,
                                  backgroundColor: Color(0xFFEBD3B0),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            'Confirming your payment',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "We're waiting for your bank. This usually takes less than 2 minutes.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                              color: mutedColor,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // 3-step vertical timeline card
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                              boxShadow: isDarkMode
                                  ? null
                                  : const [
                                      BoxShadow(
                                        color: Color(0x0B0F172A),
                                        blurRadius: 16,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
                            ),
                            child: Column(
                              children: [
                                _TimelineStep(
                                  title: 'Payment started',
                                  subtitle:
                                      '$amountStr via ${widget.paymentMethodLabel} · $timeStr',
                                  titleColor: titleColor,
                                  subtitleColor: mutedColor,
                                  lineColor: greenColor,
                                  showLine: true,
                                  indicator: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: const BoxDecoration(
                                      color: greenColor,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                _TimelineStep(
                                  title: 'Waiting for bank confirmation',
                                  subtitle: 'Checking again in $countdownStr',
                                  titleColor: titleColor,
                                  subtitleColor: amberText,
                                  lineColor: borderColor,
                                  showLine: true,
                                  indicator: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: amberText,
                                        width: 2,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: amberText,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ),
                                _TimelineStep(
                                  title: 'Booking confirmed',
                                  subtitle: FeatureFlags.partnerV2Ready
                                      ? "You'll get your service PIN here"
                                      : "You'll get your booking details here",
                                  titleColor: mutedColor,
                                  subtitleColor: mutedColor,
                                  lineColor: borderColor,
                                  showLine: false,
                                  indicator: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: borderColor,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Ref info box
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: stripBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Ref. ${widget.orderRef} · Your slot stays held while we confirm',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: mutedColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Bottom actions
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() => _secondsLeft = 12);
                    widget.onCheckStatusNow();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE5F0FB),
                    foregroundColor: const Color(0xFF1D6FD6),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Check status now',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: widget.onGoToMyBookings,
                child: Text(
                  'Go to My bookings',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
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

class _TimelineStep extends StatelessWidget {
  final Widget indicator;
  final String title;
  final String subtitle;
  final Color titleColor;
  final Color subtitleColor;
  final Color lineColor;
  final bool showLine;

  const _TimelineStep({
    required this.indicator,
    required this.title,
    required this.subtitle,
    required this.titleColor,
    required this.subtitleColor,
    required this.lineColor,
    required this.showLine,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              indicator,
              if (showLine)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: lineColor,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showLine ? 18 : 0, top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
