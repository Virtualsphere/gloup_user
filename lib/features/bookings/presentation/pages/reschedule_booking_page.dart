import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/domain/repositories/appointments_repository.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/bookings/presentation/pages/booking_details_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/features/slot_booking/domain/entities/slot_entity.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_bloc.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_event.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_state.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

class _RescheduleDaySummary {
  final String date;
  final int availableCount;
  final bool isClosed;

  const _RescheduleDaySummary({
    required this.date,
    required this.availableCount,
    required this.isClosed,
  });
}

/// Screens "29 Reschedule booking", "29b Reschedule — confirm change",
/// and "29c Booking rescheduled" matching Figma section 08 (`node-id=152-2`).
class RescheduleBookingPage extends StatefulWidget {
  final AppointmentEntity appointment;

  const RescheduleBookingPage({
    super.key,
    required this.appointment,
  });

  @override
  State<RescheduleBookingPage> createState() => _RescheduleBookingPageState();
}

class _RescheduleBookingPageState extends State<RescheduleBookingPage> {
  late final SlotBloc _slotBloc;
  late DateTime _selectedDate;
  late final List<DateTime> _dates;
  Map<String, _RescheduleDaySummary> _daySummaries = const {};
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _slotBloc = sl<SlotBloc>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final originalDate =
        BookingFormatters.parseDate(widget.appointment.bookingDate);
    final startDate = (originalDate != null && !originalDate.isBefore(today))
        ? originalDate
        : today;
    _dates = List.generate(14, (i) => today.add(Duration(days: i)));
    _selectedDate = startDate;
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    _loadSlotsFor(_selectedDate);
    try {
      final response = await sl<DioClient>().get(
        ApiRoutes.getSlotSummary,
        queryParameters: {
          'saloon_id': widget.appointment.storeId,
          'from': _ymd(_dates.first),
          'days': 14,
        },
      );
      final data = response.data;
      if (data is Map<String, dynamic> && data['success'] == true) {
        final payload = data['data'] as Map<String, dynamic>?;
        final days = (payload?['days'] as List?) ?? const [];
        final map = <String, _RescheduleDaySummary>{};
        for (final row in days.whereType<Map<String, dynamic>>()) {
          final d = row['date']?.toString() ?? '';
          if (d.isEmpty) continue;
          map[d] = _RescheduleDaySummary(
            date: d,
            availableCount: JsonParse.toInt(row['available_count']),
            isClosed: row['is_closed'] == true,
          );
        }
        if (mounted) {
          setState(() => _daySummaries = map);
        }
      }
    } catch (_) {}
  }

  String _ymd(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  /// Same rule as the booking page: a slot that has already started can't be
  /// picked.
  bool _isSlotPast(String time24) {
    final parts = time24.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    if (h == null) return false;
    final slot =
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, h, m);
    return slot.isBefore(DateTime.now());
  }

  /// A booking can only be moved up to 2 hours before it starts.
  bool get _rescheduleClosed {
    final start = BookingFormatters.appointmentStart(widget.appointment);
    return start != null &&
        start.difference(DateTime.now()) < const Duration(hours: 2);
  }

  void _loadSlotsFor(DateTime date) {
    _slotBloc.add(const ClearSelectedSlotEvent());
    _slotBloc.add(
      LoadSlotsEvent(
        salonId: widget.appointment.storeId,
        date: _ymd(date),
      ),
    );
  }

  String _formatSpan(String rawTime) {
    final formatted = BookingFormatters.formatTime(rawTime);
    final mins = widget.appointment.totalDurationMinutes;
    if (mins <= 0) return formatted;
    try {
      DateTime? start;
      if (rawTime.contains('AM') || rawTime.contains('PM')) {
        start = DateFormat('h:mm a').tryParse(rawTime) ??
            DateFormat('hh:mm a').tryParse(rawTime);
      } else if (rawTime.contains(':')) {
        final p = rawTime.split(':');
        start = DateTime(
          2000,
          1,
          1,
          int.tryParse(p[0]) ?? 0,
          int.tryParse(p[1]) ?? 0,
        );
      }
      if (start == null) return formatted;
      final end = start.add(Duration(minutes: mins));
      return '$formatted – ${DateFormat('h:mm a').format(end)}';
    } catch (_) {
      return formatted;
    }
  }

  Future<void> _openConfirmSheet(SlotState state) async {
    if (state.selectedSlotId == null || state.selectedSlotTime == null) return;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => _RescheduleConfirmSheet(
        appointment: widget.appointment,
        newDate: _selectedDate,
        newTime: state.selectedSlotTime!,
        newSpan: _formatSpan(state.selectedSlotTime!),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      final result = await sl<AppointmentsRepository>().rescheduleAppointment(
        bookingId: widget.appointment.id,
        bookingDate: _ymd(_selectedDate),
        slotId: state.selectedSlotId!,
      );
      if (!mounted) return;
      await result.fold(
        (failure) async => CustomToast.showError(context, failure.message),
        (_) async {
          sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
          await Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => _RescheduleSuccessPage(
                appointment: widget.appointment,
                newDate: _selectedDate,
                newTime: state.selectedSlotTime!,
                newSpan: _formatSpan(state.selectedSlotTime!),
              ),
            ),
          );
        },
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _slotBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : const Color(0xFFF3F4F6);
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    final a = widget.appointment;
    final totalMins = a.totalDurationMinutes;
    final subTitle =
        '${a.salonName} · ${a.items.length} ${a.items.length == 1 ? 'service' : 'services'}${totalMins > 0 ? ' · $totalMins min' : ''}';
    final currentLabel =
        '${BookingFormatters.weekdayDate(a.bookingDate)} · ${BookingFormatters.formatTime(a.slotFrom)}';

    return BlocProvider<SlotBloc>.value(
      value: _slotBloc,
      child: BlocBuilder<SlotBloc, SlotState>(
        builder: (context, state) {
          final morning = <SlotEntity>[];
          final afternoon = <SlotEntity>[];
          final evening = <SlotEntity>[];

          for (final s in state.slots) {
            if (_isSlotPast(s.time)) continue;
            final hour = int.tryParse(s.time.split(':').first) ?? 12;
            if (hour < 12) {
              morning.add(s);
            } else if (hour < 17) {
              afternoon.add(s);
            } else {
              evening.add(s);
            }
          }

          String? suitableTime;
          for (final s in [...morning, ...afternoon, ...evening]) {
            if (s.isAvailable && !s.fillingFast) {
              suitableTime = s.time;
              break;
            }
          }

          final hasSelection =
              state.selectedSlotId != null && state.selectedSlotTime != null;
          final footerValue = hasSelection
              ? '${BookingFormatters.weekdayDate(_ymd(_selectedDate))} · ${_formatSpan(state.selectedSlotTime!)}'
              : 'Pick a new time slot';

          return Scaffold(
            backgroundColor: bgColor,
            appBar: AppBar(
              backgroundColor: cardBg,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.chevron_left_rounded,
                    size: 28, color: titleColor),
              ),
              titleSpacing: 0,
              centerTitle: false,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reschedule',
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  Text(
                    subTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: mutedColor),
                  ),
                ],
              ),
            ),
            body: Column(
              children: [
                // Current slot pill + date strip
                Container(
                  color: cardBg,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? AppColors.backgroundDark
                              : const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Current  ',
                              style: TextStyle(
                                fontSize: 12,
                                color: mutedColor,
                              ),
                            ),
                            Text(
                              currentLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: mutedColor,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 68,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _dates.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final d = _dates[index];
                            final key = _ymd(d);
                            final summary = _daySummaries[key];
                            final isClosed = summary?.isClosed == true ||
                                (summary != null &&
                                    summary.availableCount == 0);
                            final isSelected = _ymd(_selectedDate) == key;
                            final countLabel = summary == null
                                ? DateFormat('EEE').format(d)
                                : (summary.isClosed
                                    ? 'Closed'
                                    : (summary.availableCount == 0
                                        ? 'Full'
                                        : '${summary.availableCount} left'));

                            return GestureDetector(
                              onTap: isClosed
                                  ? null
                                  : () {
                                      setState(() => _selectedDate = d);
                                      _loadSlotsFor(d);
                                    },
                              child: Container(
                                width: 62,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF262A30)
                                      : (isClosed
                                          ? (isDarkMode
                                              ? AppColors.backgroundDark
                                              : const Color(0xFFF3F4F6))
                                          : cardBg),
                                  borderRadius: BorderRadius.circular(12),
                                  border: isSelected
                                      ? null
                                      : Border.all(color: borderColor),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      DateFormat('EEE').format(d),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: isSelected
                                            ? Colors.white70
                                            : mutedColor,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      d.day.toString(),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : (isClosed
                                                ? mutedColor
                                                : titleColor),
                                      ),
                                    ),
                                    Text(
                                      countLabel,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected
                                            ? Colors.white70
                                            : (isClosed
                                                ? mutedColor
                                                : const Color(0xFF2E6FA6)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: borderColor),

                // Time slot sections
                Expanded(
                  child: state.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _rescheduleClosed
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'Rescheduling closes 2 hours before your booking, so this booking can no longer be moved.',
                                  key: const Key('reschedule_closed'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: mutedColor),
                                ),
                              ),
                            )
                      : state.isHoliday
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  state.holidayReason ??
                                      'Salon is closed on this date. Pick another day.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: mutedColor),
                                ),
                              ),
                            )
                          : SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (morning.isNotEmpty)
                                    _SlotGridSection(
                                      title: 'Morning',
                                      subtitle: _rangeLabel(morning),
                                      slots: morning,
                                      suitableTime: suitableTime,
                                      selectedSlotId: state.selectedSlotId,
                                      titleColor: titleColor,
                                      mutedColor: mutedColor,
                                      cardBg: cardBg,
                                      borderColor: borderColor,
                                      onSelect: (slot) => _slotBloc.add(
                                        SelectSlotEvent(
                                            slot.time, slot.salonId),
                                      ),
                                    ),
                                  if (afternoon.isNotEmpty)
                                    _SlotGridSection(
                                      title: 'Afternoon',
                                      subtitle: _rangeLabel(afternoon),
                                      slots: afternoon,
                                      suitableTime: suitableTime,
                                      selectedSlotId: state.selectedSlotId,
                                      titleColor: titleColor,
                                      mutedColor: mutedColor,
                                      cardBg: cardBg,
                                      borderColor: borderColor,
                                      onSelect: (slot) => _slotBloc.add(
                                        SelectSlotEvent(
                                            slot.time, slot.salonId),
                                      ),
                                    ),
                                  if (evening.isNotEmpty)
                                    _SlotGridSection(
                                      title: 'Evening',
                                      subtitle: _rangeLabel(evening),
                                      slots: evening,
                                      suitableTime: suitableTime,
                                      selectedSlotId: state.selectedSlotId,
                                      titleColor: titleColor,
                                      mutedColor: mutedColor,
                                      cardBg: cardBg,
                                      borderColor: borderColor,
                                      onSelect: (slot) => _slotBloc.add(
                                        SelectSlotEvent(
                                            slot.time, slot.salonId),
                                      ),
                                    ),
                                  // The one-free-reschedule rule is not enforced yet.
                                  if (FeatureFlags.partnerV2Ready) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE3F5E9),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: 'Free reschedule',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w700),
                                            ),
                                            TextSpan(
                                              text:
                                                  ' · You can change the time once, up to 2 hours before your slot',
                                            ),
                                          ],
                                        ),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                ),
              ],
            ),
            bottomNavigationBar: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: cardBg,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('New time',
                            style:
                                TextStyle(fontSize: 12.5, color: mutedColor)),
                        Flexible(
                          child: Text(
                            footerValue,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: AppSizes.buttonHeightMain,
                      child: ElevatedButton(
                        onPressed: hasSelection && !_submitting
                            ? () => _openConfirmSheet(state)
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF262A30),
                          disabledBackgroundColor: const Color(0xFFCBD5E1),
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
                                'Confirm new time',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SlotGridSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<SlotEntity> slots;
  final String? suitableTime;
  final int? selectedSlotId;
  final Color titleColor;
  final Color mutedColor;
  final Color cardBg;
  final Color borderColor;
  final ValueChanged<SlotEntity> onSelect;

  const _SlotGridSection({
    required this.title,
    required this.subtitle,
    required this.slots,
    required this.suitableTime,
    required this.selectedSlotId,
    required this.titleColor,
    required this.mutedColor,
    required this.cardBg,
    required this.borderColor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10, top: 6),
          child: Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(width: 8),
              Text(subtitle, style: TextStyle(fontSize: 12, color: mutedColor)),
            ],
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          clipBehavior: Clip.none,
          // Room above the first row for the Suitable / Filling fast tags.
          padding: const EdgeInsets.only(top: 16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 22,
            crossAxisSpacing: 8,
            childAspectRatio: 1.9,
          ),
          itemCount: slots.length,
          itemBuilder: (context, index) {
            final slot = slots[index];
            final available = slot.isAvailable;
            final selected = selectedSlotId == slot.salonId;
            final tag = !available
                ? null
                : (slot.fillingFast
                    ? 'Filling fast'
                    : (slot.time == suitableTime ? 'Suitable' : null));
            final tagFast = slot.fillingFast;
            final accent = tagFast
                ? const Color(0xFFF2C79A)
                : const Color(0xFF8CCBA6);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: InkWell(
                    onTap: available ? () => onSelect(slot) : null,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF262A30)
                            : (available ? cardBg : const Color(0xFFEAECEF)),
                        borderRadius: BorderRadius.circular(10),
                        border: selected
                            ? null
                            : Border.all(
                                color: tag != null
                                    ? accent
                                    : (available
                                        ? borderColor
                                        : Colors.transparent),
                              ),
                      ),
                      child: Text(
                        // Section headings already say AM / PM.
                        _clockWithoutPeriod(slot.time),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: selected
                              ? Colors.white
                              : (available ? titleColor : mutedColor),
                          decoration: available
                              ? TextDecoration.none
                              : TextDecoration.lineThrough,
                        ),
                      ),
                    ),
                  ),
                ),
                if (tag != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -16,
                    height: 17,
                    child: IgnorePointer(
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tagFast
                              ? const Color(0xFFFDEBD7)
                              : const Color(0xFFDDF3E6),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8),
                          ),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: tagFast
                                ? const Color(0xFFB45309)
                                : const Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _RescheduleConfirmSheet extends StatelessWidget {
  final AppointmentEntity appointment;
  final DateTime newDate;
  final String newTime;
  final String newSpan;

  const _RescheduleConfirmSheet({
    required this.appointment,
    required this.newDate,
    required this.newTime,
    required this.newSpan,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);

    final oldDateTime =
        '${BookingFormatters.weekdayDate(appointment.bookingDate)} · ${BookingFormatters.formatTime(appointment.slotFrom)}';
    final oldSpan = BookingFormatters.timeRange(appointment);
    final newDateStr =
        '${DateFormat('EEE, d MMM').format(newDate)} · ${BookingFormatters.formatTime(newTime)}';

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? AppColors.borderDark
                        : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Confirm new time?',
                style: TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${appointment.salonName} · ${BookingFormatters.servicesSummary(appointment)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: mutedColor),
              ),
              const SizedBox(height: 14),

              // FROM -> TO comparison card
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(
                              'FROM',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: mutedColor,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  oldDateTime,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: mutedColor,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                Text(
                                  oldSpan,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      color: isDarkMode
                          ? const Color(0xFF172536)
                          : const Color(0xFFEAF4FE),
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 44,
                            child: Text(
                              'TO',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF2E6FA6),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  newDateStr,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: titleColor,
                                  ),
                                ),
                                Text(
                                  '$newSpan · same services',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3 bullet notes
              _BulletLine(
                color: const Color(0xFF15803D),
                text:
                    'No extra charge · ${BookingFormatters.rupees(appointment.payableAmount)} already paid',
                textColor: mutedColor,
              ),
              if (FeatureFlags.partnerV2Ready) ...[
                const SizedBox(height: 6),
                _BulletLine(
                  color: const Color(0xFF15803D),
                  text:
                      'Your service PIN stays the same: ${appointment.effectiveServicePin}',
                  textColor: titleColor,
                ),
                const SizedBox(height: 6),
                _BulletLine(
                  color: const Color(0xFFD97706),
                  text: 'This is your one free reschedule for this booking',
                  textColor: mutedColor,
                ),
              ],
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: AppSizes.buttonHeightMain,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: titleColor,
                          side: BorderSide(color: borderColor, width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Go back',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: AppSizes.buttonHeightMain,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF262A30),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Yes, reschedule',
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
            ],
          ),
        ),
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  final Color color;
  final String text;
  final Color textColor;

  const _BulletLine({
    required this.color,
    required this.text,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: textColor),
          ),
        ),
      ],
    );
  }
}

/// "9:30" for "09:30:00" / "9:30 AM": the period is in the section heading.
String _clockWithoutPeriod(String raw) {
  final formatted = BookingFormatters.formatTime(raw);
  return formatted.replaceAll(RegExp(r'\s*[AaPp][Mm]\s*$'), '');
}

/// "9 AM – 12 PM" from the first and last slot of a section.
String _rangeLabel(List<SlotEntity> slots) {
  if (slots.isEmpty) return '';
  String hour(String raw) {
    final f = BookingFormatters.formatTime(raw);
    return f.replaceFirst(':00', '');
  }

  return '${hour(slots.first.time)} – ${hour(slots.last.time)}';
}

/// "2:00 PM on Fri": the free-cancellation cut-off, 2 hours before the new slot.
String _freeCancelUntilLabel(DateTime date, String time) {
  final parts = time.trim().split(':');
  final h = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
  final m = parts.length > 1 ? int.tryParse(parts[1]) : 0;
  if (h == null) return '2 hours before your slot';
  final cutoff = DateTime(date.year, date.month, date.day, h, m ?? 0)
      .subtract(const Duration(hours: 2));
  return '${DateFormat('h:mm a').format(cutoff)} on ${DateFormat('EEE').format(cutoff)}';
}

class _RescheduleSuccessPage extends StatelessWidget {
  final AppointmentEntity appointment;
  final DateTime newDate;
  final String newTime;
  final String newSpan;

  const _RescheduleSuccessPage({
    required this.appointment,
    required this.newDate,
    required this.newTime,
    required this.newSpan,
  });

  /// Opens the booking's detail page with the refreshed (rescheduled) data,
  /// not the bookings list.
  Future<void> _openUpdatedBooking(BuildContext context) async {
    final bloc = sl<AppointmentsBloc>();
    final navigator = Navigator.of(context);
    bloc.add(const LoadAppointmentsEvent());
    var fresh = appointment;
    try {
      final loaded = await bloc.stream
          .firstWhere((s) => !s.isLoading)
          .timeout(const Duration(seconds: 8));
      for (final a in [
        ...loaded.upcoming,
        ...loaded.completed,
        ...loaded.cancelled
      ]) {
        if (a.id == appointment.id) fresh = a;
      }
    } catch (_) {
      // Fall back to the booking we already have.
    }
    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => BookingDetailsPage(
          appointment: fresh,
          onChanged: () => bloc.add(const LoadAppointmentsEvent()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? AppColors.backgroundDark : Colors.white;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    final newHeadline =
        '${DateFormat('EEE, d MMM').format(newDate)} · ${BookingFormatters.formatTime(newTime)}';
    final endOnly = newSpan.contains('–') ? newSpan.split('–').last.trim() : '';
    final wasLabel =
        '${BookingFormatters.weekdayDate(appointment.bookingDate)} · ${BookingFormatters.formatTime(appointment.slotFrom)}';
    final subLine = [
      if (endOnly.isNotEmpty) 'Ends around $endOnly',
      'was $wasLabel',
    ].join(' · ');
    final freeCancelUntil = _freeCancelUntilLabel(newDate, newTime);
    final pinDigits = appointment.effectiveServicePin.split('');

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 6, right: 12),
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: Icon(Icons.close_rounded, color: titleColor),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEAF4FE),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 52,
                        height: AppSizes.buttonHeightMain,
                        decoration: const BoxDecoration(
                          color: Color(0xFF262A30),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Booking rescheduled',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "${appointment.salonName} has your new time. We've updated your reminder and calendar.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // NEW APPOINTMENT card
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
                          Row(
                            children: [
                              Text(
                                'NEW APPOINTMENT',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: mutedColor,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCF5E6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Confirmed',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            newHeadline,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subLine,
                            style: TextStyle(fontSize: 12, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // PIN banner and fee note wait for the new partner app (PIN check,
                    // reschedule fee and salon notice).
                    if (FeatureFlags.partnerV2Ready) ...[
                      // Service PIN banner
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF4FE),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFB3D4F5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Start your service with PIN',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF262A30),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                ...pinDigits.map(
                                  (d) => Container(
                                    width: 38,
                                    height: 44,
                                    margin: const EdgeInsets.only(right: 6),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: const Color(0xFFD6E3F3)),
                                    ),
                                    child: Text(
                                      d,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF262A30),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Expanded(
                                  child: Text(
                                    'Share this PIN at the salon reception when you arrive',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.35,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Amber notice
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDF0DE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Free reschedule used. Further changes will be charged ₹50, '
                          'or you can cancel free till $freeCancelUntil.',
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => _openUpdatedBooking(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF262A30),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'View booking',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => GoRouter.of(context).go(RouteNames.home),
                    child: Text(
                      'Back to home',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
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
