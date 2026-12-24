import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/cancellation_policy.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/domain/repositories/appointments_repository.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

/// Full-screen "30 Cancel booking" matching Figma section 08 (`node-id=152-2`).
class CancelBookingPage extends StatefulWidget {
  final AppointmentEntity appointment;

  const CancelBookingPage({
    super.key,
    required this.appointment,
  });

  @override
  State<CancelBookingPage> createState() => _CancelBookingPageState();
}

class _CancelBookingPageState extends State<CancelBookingPage> {
  static const List<String> _reasons = [
    'My plans changed',
    'Booked the wrong time or service',
    'Found a better price elsewhere',
    'Salon asked me to cancel',
    'Something else',
  ];

  String _selectedReason = _reasons.first;
  String _refundTo = 'wallet'; // 'wallet' | 'original'
  bool _submitting = false;

  Future<void> _submitCancellation() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final result = await sl<AppointmentsRepository>().cancelAppointment(
        bookingId: widget.appointment.id,
        reason: _selectedReason,
        refundTo: _refundTo,
      );
      if (!mounted) return;
      result.fold(
        (failure) => CustomToast.showError(context, failure.message),
        (msg) {
          sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
          CustomToast.showSuccess(context, msg);
          Navigator.of(context).pop(true);
        },
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// "₹0 · free till 9:30 AM" before the deadline; the whole amount after.
  static String _cancellationFeeText(
    AppointmentEntity a,
    double paid,
    bool isRefundEligible,
  ) {
    if (!isRefundEligible) {
      return '${BookingFormatters.rupees(paid)} · within '
          '${CancellationPolicy.hoursLabel} of slot';
    }
    final start = BookingFormatters.appointmentStart(a);
    if (start == null) return '₹0';
    final deadline = start.subtract(CancellationPolicy.refundWindow);
    return '₹0 · free till ${DateFormat('h:mm a').format(deadline)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? AppColors.backgroundDark : Colors.white;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final stripBg =
        isDarkMode ? AppColors.surfaceDark : const Color(0xFFF3F4F6);
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    final a = widget.appointment;
    final paid = a.payableAmount;
    final isRefundEligible = CancellationPolicy.isEligibleForRefund(
      BookingFormatters.appointmentStart(a),
    );
    final refundAmount = isRefundEligible ? paid : 0.0;
    final amountStr = BookingFormatters.rupees(paid);
    final refundStr = BookingFormatters.rupees(refundAmount);
    final timeAndServices =
        '${BookingFormatters.formatTime(a.slotFrom)} · ${BookingFormatters.servicesSummary(a)}';

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.chevron_left_rounded, size: 28, color: titleColor),
        ),
        titleSpacing: 0,
        centerTitle: false,
        title: Text(
          'Cancel booking',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: titleColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: borderColor),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Booking summary strip
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: stripBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          BookingFormatters.monthAbbrev(a.bookingDate),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: mutedColor,
                          ),
                        ),
                        Text(
                          BookingFormatters.dayNumber(a.bookingDate),
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: titleColor,
                          ),
                        ),
                        Text(
                          BookingFormatters.weekdayAbbrev(a.bookingDate),
                          style: TextStyle(fontSize: 9.5, color: mutedColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.salonName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeAndServices,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: mutedColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Cancellation reasons
            Text(
              'Why are you cancelling?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(_reasons.length, (index) {
              final reason = _reasons[index];
              final selected = _selectedReason == reason;
              return Column(
                children: [
                  InkWell(
                    onTap: () => setState(() => _selectedReason = reason),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        children: [
                          _RadioCircle(
                            selected: selected,
                            borderColor: borderColor,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              reason,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                // Figma: grey reasons, dark once chosen.
                                color: selected ? titleColor : mutedColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (index < _reasons.length - 1)
                    Divider(height: 1, thickness: 1, color: borderColor),
                ],
              );
            }),
            const SizedBox(height: 18),

            // Refund summary card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Refund summary',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Amount paid',
                          style: TextStyle(fontSize: 13, color: mutedColor)),
                      Text(amountStr,
                          style: TextStyle(fontSize: 13, color: mutedColor)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Cancellation fee',
                          style: TextStyle(fontSize: 13, color: mutedColor)),
                      Flexible(
                        child: Text(
                          key: const Key('cancellation_fee'),
                          _cancellationFeeText(a, paid, isRefundEligible),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isRefundEligible
                                ? const Color(0xFF15803D)
                                : const Color(0xFFC94B38),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 22, thickness: 1, color: borderColor),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "You'll get back",
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      Text(
                        refundStr,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                        ),
                      ),
                    ],
                  ),
                  if (isRefundEligible && paid > 0) ...[
                    const SizedBox(height: 12),
                    _RefundMethodOption(
                      title: 'GloUp wallet',
                      subtitle: 'Instant · use on your next booking',
                      selected: _refundTo == 'wallet',
                      isDarkMode: isDarkMode,
                      borderColor: borderColor,
                      titleColor: titleColor,
                      mutedColor: mutedColor,
                      onTap: () => setState(() => _refundTo = 'wallet'),
                    ),
                    const SizedBox(height: 8),
                    _RefundMethodOption(
                      title: 'Return to your account',
                      subtitle: '3–5 working days',
                      selected: _refundTo == 'original',
                      isDarkMode: isDarkMode,
                      borderColor: borderColor,
                      titleColor: titleColor,
                      mutedColor: mutedColor,
                      onTap: () => setState(() => _refundTo = 'original'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: cardBg,
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: AppSizes.buttonHeightMain,
                  child: OutlinedButton(
                    onPressed:
                        _submitting ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: titleColor,
                      side: BorderSide(color: borderColor, width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Keep booking',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: AppSizes.buttonHeightMain,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submitCancellation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFC94B38),
                      disabledBackgroundColor: const Color(0xFFE08C7E),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Cancel booking',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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

class _RadioCircle extends StatelessWidget {
  final bool selected;
  final Color borderColor;

  const _RadioCircle({required this.selected, required this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? const Color(0xFF262A30) : borderColor,
          width: selected ? 2 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Color(0xFF262A30),
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

class _RefundMethodOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDarkMode;
  final Color borderColor;
  final Color titleColor;
  final Color mutedColor;
  final VoidCallback onTap;

  const _RefundMethodOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDarkMode,
    required this.borderColor,
    required this.titleColor,
    required this.mutedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? (isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF4FE))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF262A30) : borderColor,
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: mutedColor),
                  ),
                ],
              ),
            ),
            _RadioCircle(selected: selected, borderColor: borderColor),
          ],
        ),
      ),
    );
  }
}
