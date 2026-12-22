import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/core/utils/booking_location_validator.dart';
import 'package:tressy/core/utils/duration_utils.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/core/utils/validators.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/booking_details_bottom_sheet.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/slot_booking/domain/entities/slot_entity.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_bloc.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_event.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_state.dart';
import 'package:tressy/features/slot_booking/presentation/widgets/slot_shimmers.dart';

class _DaySummary {
  final String date;
  final int availableCount;
  final bool isClosed;

  const _DaySummary({
    required this.date,
    required this.availableCount,
    required this.isClosed,
  });
}

class _NextAvailableSlot {
  final DateTime date;
  final String time24;

  const _NextAvailableSlot({required this.date, required this.time24});
}

/// 11 Booking slot page (Figma 10-2) + 35 Empty — no slots this day (Figma 80-2)
class SlotBookingPage extends StatefulWidget {
  final Map<String, dynamic>? bookingData;

  const SlotBookingPage({
    super.key,
    this.bookingData,
  });

  @override
  State<SlotBookingPage> createState() => _SlotBookingPageState();
}

class _SlotBookingPageState extends State<SlotBookingPage> {
  static const _bgPage = Color(0xFFF3F4F6);
  static const _inkPrimary = Color(0xFF262A30);
  static const _inkSecondary = Color(0xFF5D636C);
  static const _blueInk = Color(0xFF2E6FA6);
  static const _blueSoft = Color(0xFFE8F3FC);
  static const _blueAccent = Color(0xFFA9D2F3);
  static const _suitableBg = Color(0xFFE3F5EB);
  static const _suitableBorder = Color(0xFF94D3AC);
  static const _suitableText = Color(0xFF2E8555);
  static const _fillingBg = Color(0xFFFBF0DF);
  static const _fillingBorder = Color(0xFFEBB97A);
  static const _fillingText = Color(0xFFB4691E);
  static const _disabledBg = Color(0xFFE9ECEF);

  DateTime selectedDate = DateTime.now();
  late List<DateTime> _stripDates;
  Map<String, _DaySummary> _daySummaries = {};
  _NextAvailableSlot? _nextAvailable;
  String? _pendingAutoSelectTime;
  bool _joinedWaitlist = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _stripDates = _buildStripDates(DateTime.now());
    _loadSlots();
    _loadSlotSummary();
  }

  List<DateTime> _buildStripDates(DateTime anchor) {
    final start = DateTime(anchor.year, anchor.month, anchor.day);
    return List.generate(14, (i) => start.add(Duration(days: i)));
  }

  int? _resolveSalonId() {
    final salonIdValue = widget.bookingData?['salonId'];
    if (salonIdValue is int) return salonIdValue;
    if (salonIdValue is String) return int.tryParse(salonIdValue);
    return null;
  }

  String _ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  void _loadSlots([DateTime? date]) {
    final salonId = _resolveSalonId();
    if (salonId != null) {
      context.read<SlotBloc>().add(
            LoadSlotsEvent(salonId: salonId, date: _ymd(date ?? selectedDate)),
          );
    }
  }

  Future<void> _loadSlotSummary() async {
    final salonId = _resolveSalonId();
    if (salonId == null) return;
    try {
      final response = await sl<DioClient>().get(
        ApiRoutes.getSlotSummary,
        queryParameters: {
          'saloon_id': salonId,
          'from': _ymd(_stripDates.first),
          'days': 14,
        },
      );
      final data = response.data;
      if (data is Map<String, dynamic> && data['success'] == true) {
        final payload = data['data'] as Map<String, dynamic>?;
        final days = (payload?['days'] as List?) ?? const [];
        final map = <String, _DaySummary>{};
        for (final row in days.whereType<Map<String, dynamic>>()) {
          final d = row['date']?.toString() ?? '';
          if (d.isEmpty) continue;
          map[d] = _DaySummary(
            date: d,
            availableCount: JsonParse.toInt(row['available_count']),
            isClosed: row['is_closed'] == true,
          );
        }
        _NextAvailableSlot? next;
        final nextRaw = payload?['next_available'];
        if (nextRaw is Map<String, dynamic>) {
          final nd = DateTime.tryParse(nextRaw['date']?.toString() ?? '');
          final nt = nextRaw['time']?.toString() ?? '';
          if (nd != null && nt.isNotEmpty) {
            next = _NextAvailableSlot(date: nd, time24: nt);
          }
        }
        if (mounted) {
          setState(() {
            _daySummaries = map;
            _nextAvailable = next;
          });
          return;
        }
      }
    } catch (_) {}

    // Fallback when /v2/store/slot-summary is not yet deployed on remote server:
    // probe the next 6 days in parallel via /v2/getslotstatus.
    await _loadSlotSummaryFallback(salonId);
  }

  Future<void> _loadSlotSummaryFallback(int salonId) async {
    try {
      final probeDates = _stripDates.take(7).toList();
      final responses = await Future.wait(
        probeDates.map((d) async {
          try {
            final res = await sl<DioClient>().get(
              ApiRoutes.getSlotStatus,
              queryParameters: {'saloon_id': salonId, 'date': _ymd(d)},
            );
            return (d, res.data);
          } catch (_) {
            return (d, null);
          }
        }),
      );

      final map = <String, _DaySummary>{};
      _NextAvailableSlot? next;
      final now = DateTime.now();
      final todayYmd = _ymd(now);

      for (final (d, raw) in responses) {
        if (raw is! Map<String, dynamic> || raw['success'] != true) continue;
        final payload = raw['data'] as Map<String, dynamic>?;
        if (payload == null) continue;
        final isClosed = payload['is_holiday'] == true;
        if (isClosed) {
          map[_ymd(d)] = _DaySummary(
            date: _ymd(d),
            availableCount: 0,
            isClosed: true,
          );
          continue;
        }
        final slotsRaw = (payload['slots'] as List?) ?? const [];
        var avail = 0;
        for (final s in slotsRaw.whereType<Map<String, dynamic>>()) {
          final status = s['status']?.toString().toLowerCase() ?? '';
          if (status != 'available') continue;
          final t = s['time']?.toString() ?? '';
          if (_ymd(d) == todayYmd && t.isNotEmpty) {
            final parts = t.split(':');
            final hh = int.tryParse(parts.first) ?? 0;
            final mm = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
            if (DateTime(now.year, now.month, now.day, hh, mm).isBefore(now)) {
              continue;
            }
          }
          avail++;
          if (next == null && t.isNotEmpty) {
            next = _NextAvailableSlot(date: d, time24: t);
          }
        }
        map[_ymd(d)] = _DaySummary(
          date: _ymd(d),
          availableCount: avail,
          isClosed: false,
        );
      }

      if (mounted && map.isNotEmpty) {
        setState(() {
          _daySummaries = map;
          _nextAvailable = next;
        });
      }
    } catch (_) {}
  }

  int _parseDurationMinutes(String raw) => DurationUtils.parseMinutes(raw);

  int get _totalDurationMinutes {
    final list = widget.bookingData?['selectedServices'] as List?;
    if (list == null || list.isEmpty) return 45;
    var sum = 0;
    for (final s in list) {
      if (s is Map) {
        sum += _parseDurationMinutes(s['duration']?.toString() ?? '30 min');
      }
    }
    return sum > 0 ? sum : 30;
  }

  int get _serviceCount {
    final count = widget.bookingData?['serviceCount'];
    if (count is int && count > 0) return count;
    final list = widget.bookingData?['selectedServices'] as List?;
    return list?.length ?? 1;
  }

  double get _totalPrice {
    final total = widget.bookingData?['totalPrice'];
    if (total is num && total > 0) return total.toDouble();
    final list = widget.bookingData?['selectedServices'] as List?;
    if (list == null || list.isEmpty) return 0;
    var sum = 0.0;
    for (final s in list) {
      if (s is Map && s['price'] is num) {
        sum += (s['price'] as num).toDouble();
      }
    }
    return sum;
  }

  String _format12Compact(String time24) {
    try {
      final parts = time24.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final hour12 = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$hour12:${minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return time24;
    }
  }

  String _format12Period(String time24) {
    try {
      final parts = time24.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final period = hour >= 12 ? 'PM' : 'AM';
      final hour12 = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$hour12:${minute.toString().padLeft(2, '0')} $period';
    } catch (_) {
      return time24;
    }
  }

  String _formatServiceSpan(String start24) {
    try {
      final parts = start24.split(':');
      final startH = int.parse(parts[0]);
      final startM = int.parse(parts[1]);
      final startDt = DateTime(2000, 1, 1, startH, startM);
      final endDt = startDt.add(Duration(minutes: _totalDurationMinutes));
      final end24 =
          '${endDt.hour.toString().padLeft(2, '0')}:${endDt.minute.toString().padLeft(2, '0')}';
      return '${_format12Period(start24)} – ${_format12Period(end24)}';
    } catch (_) {
      return _format12Period(start24);
    }
  }

  int _slotHour(String time24) {
    final parts = time24.split(':');
    return int.tryParse(parts.first) ?? 12;
  }

  bool _isSlotPast(String time24) {
    try {
      final parts = time24.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final now = DateTime.now();
      final selDay =
          DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      final today = DateTime(now.year, now.month, now.day);
      if (selDay.isAfter(today)) return false;
      if (selDay.isAtSameMomentAs(today)) {
        return DateTime(now.year, now.month, now.day, hour, minute)
            .isBefore(now);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  void _selectDate(DateTime date) {
    setState(() {
      selectedDate = date;
      _joinedWaitlist = false;
      if (!_stripDates.any((d) => _ymd(d) == _ymd(date))) {
        _stripDates = _buildStripDates(date);
        _loadSlotSummary();
      }
    });
    context.read<SlotBloc>().add(const ClearSelectedSlotEvent());
    _loadSlots(date);
  }

  Future<void> _openMonthCalendar() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.isBefore(now) ? now : selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) {
      _selectDate(picked);
    }
  }

  ProfileEntity? _profileFromState(ProfileState state) {
    if (state is ProfileLoaded) return state.profile;
    if (state is ProfileUpdating) return state.profile;
    if (state is ProfileUpdateSuccess) return state.profile;
    if (state is ProfileUpdateFailure) return state.profile;
    return null;
  }

  bool _hasValidContact(Map<String, dynamic>? data, ProfileEntity? profile) {
    final name =
        (data?['customerName'] as String?)?.trim() ?? profile?.fullName.trim();
    final rawPhone = (data?['customerPhone'] as String?)?.trim() ??
        (profile != null && profile.phone > 0
            ? profile.phone.toString()
            : null);
    final phone = Validators.normalizeIndianMobile(rawPhone);
    final email =
        (data?['customerEmail'] as String?)?.trim() ?? profile?.email.trim();
    final gender = Validators.normalizeGender(
      (data?['customerGender'] as String?) ?? profile?.gender,
    );
    return name != null &&
        name.isNotEmpty &&
        phone != null &&
        Validators.isValidIndianMobile(phone) &&
        email != null &&
        email.isNotEmpty &&
        gender != null;
  }

  Future<Map<String, dynamic>?> _ensureContactDetails(
    Map<String, dynamic>? data,
  ) async {
    final profile = _profileFromState(context.read<ProfileBloc>().state);
    if (_hasValidContact(data, profile)) return data;

    final initialPhone = Validators.normalizeIndianMobile(
      (data?['customerPhone'] as String?) ??
          ((profile?.phone ?? 0) > 0 ? profile!.phone.toString() : null),
    );

    final contact = await showBookingDetailsBottomSheet(
      context,
      initialName: (data?['customerName'] as String?) ?? profile?.fullName,
      initialPhone: initialPhone,
      initialEmail: (data?['customerEmail'] as String?) ?? profile?.email,
      initialGender: Validators.normalizeGender(
        (data?['customerGender'] as String?) ?? profile?.gender,
      ),
      submitButtonText: 'Continue',
    );
    if (contact == null || !mounted) return null;

    final cleanPhone = Validators.normalizeIndianMobile(contact.phone);
    if (cleanPhone == null) return null;
    final gender = Validators.normalizeGender(contact.gender);
    if (gender == null) return null;

    if (profile != null) {
      final names = contact.name.trim().split(' ');
      final firstName = names.first;
      final lastName = names.length > 1 ? names.sublist(1).join(' ') : '';
      context.read<ProfileBloc>().add(
            UpdateProfileEvent(
              profile.copyWith(
                firstname: firstName,
                lastname: lastName,
                phone: int.tryParse(cleanPhone) ?? profile.phone,
                email: contact.email.trim().toLowerCase(),
                gender: gender,
              ),
            ),
          );
    }

    return {
      ...?data,
      'customerName': contact.name.trim(),
      'customerPhone': cleanPhone,
      'customerEmail': contact.email.trim().toLowerCase(),
      'customerGender': gender,
    };
  }

  Future<void> _onContinue(String selectedTime, int? selectedSlotId) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      AppAnalyticsService.instance.trackCheckoutStep('select_slot');
      final position =
          await BookingLocationValidator.ensureLocationEnabled(context);
      if (position == null || !mounted) return;

      final router = GoRouter.of(context);
      final bookingWithContact =
          await _ensureContactDetails(widget.bookingData);
      if (bookingWithContact == null || !mounted) return;

      final span = _formatServiceSpan(selectedTime);
      final updatedBookingData = {
        ...bookingWithContact,
        'customerLatitude': position.latitude,
        'customerLongitude': position.longitude,
        'selectedDate': _ymd(selectedDate),
        'selectedTime': selectedTime,
        'selectedTimeFormatted': span,
        'selectedTimeSlot': span,
        'slotId': selectedSlotId,
      };
      router.push(RouteNames.reviewConfirm, extra: updatedBookingData);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final salonName = widget.bookingData?['salonName'] as String? ?? 'Salon';

    return BlocListener<SlotBloc, SlotState>(
      listener: (context, state) {
        if (!state.isLoading && _pendingAutoSelectTime != null) {
          final target = state.slots.where(
            (s) => s.time == _pendingAutoSelectTime && s.isAvailable,
          );
          if (target.isNotEmpty) {
            final slot = target.first;
            context
                .read<SlotBloc>()
                .add(SelectSlotEvent(slot.time, slot.salonId));
          }
          _pendingAutoSelectTime = null;
        }
      },
      child: Scaffold(
        backgroundColor: isDarkMode ? AppColors.backgroundDark : _bgPage,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopHeaderAndDateStrip(isDarkMode, salonName),
              Expanded(
                child: BlocBuilder<SlotBloc, SlotState>(
                  builder: (context, state) {
                    if (state.isLoading) {
                      return SingleChildScrollView(
                        padding: EdgeInsets.only(top: 16.h),
                        child: SlotShimmers.slotGridShimmer(context),
                      );
                    }
                    if (state.errorMessage != null) {
                      return _buildErrorState(state.errorMessage!);
                    }
                    final activeCount = state.slots
                        .where((s) => s.isAvailable && !_isSlotPast(s.time))
                        .length;
                    if (state.isHoliday ||
                        state.slots.isEmpty ||
                        activeCount == 0) {
                      return _buildEmptyNoSlotsState(state);
                    }
                    return _buildSlotsBody(state, isDarkMode);
                  },
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: BlocBuilder<SlotBloc, SlotState>(
          builder: (context, state) => _buildStickyFooter(context, state),
        ),
      ),
    );
  }

  Widget _buildTopHeaderAndDateStrip(bool isDarkMode, String salonName) {
    final bg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final subtitle =
        '$salonName · $_serviceCount ${_serviceCount == 1 ? 'service' : 'services'} · $_totalDurationMinutes min';

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: const Border(
          bottom: BorderSide(color: Color(0xFFE5E7EB)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(4.w, 8.h, 16.w, 10.h),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18.w,
                    color: isDarkMode ? Colors.white : _inkPrimary,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select date & time',
                        style: GoogleFonts.inter(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : _inkPrimary,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12.5.sp,
                          color: _inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormat('MMMM yyyy').format(selectedDate),
                  style: GoogleFonts.inter(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: isDarkMode ? Colors.white : _inkPrimary,
                  ),
                ),
                GestureDetector(
                  onTap: _openMonthCalendar,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today_outlined,
                          size: 14.w, color: _blueInk),
                      SizedBox(width: 5.w),
                      Text(
                        'Calendar',
                        style: GoogleFonts.inter(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          color: _blueInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 78.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
              itemCount: _stripDates.length,
              separatorBuilder: (_, __) => SizedBox(width: 8.w),
              itemBuilder: (_, index) {
                final d = _stripDates[index];
                final key = _ymd(d);
                final isToday = key == _ymd(DateTime.now());
                final isSelected = key == _ymd(selectedDate);
                final summary = _daySummaries[key];
                final isClosed = summary?.isClosed == true;
                final isFull =
                    summary != null && !isClosed && summary.availableCount == 0;
                final topLabel = isToday ? 'Today' : DateFormat('EEE').format(d);
                final bottomLabel = isToday
                    ? DateFormat('EEE').format(d)
                    : isClosed
                        ? 'Closed'
                        : isFull
                            ? 'Full'
                            : summary != null
                                ? '${summary.availableCount} left'
                                : DateFormat('MMM').format(d);
                final muted = !isSelected && (isClosed || isFull);

                return GestureDetector(
                  onTap: () => _selectDate(d),
                  child: Container(
                    width: 54.w,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? _inkPrimary
                          : muted
                              ? _disabledBg
                              : Colors.white,
                      borderRadius: BorderRadius.circular(10.r),
                      border: (isSelected || muted)
                          ? null
                          : Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 5.h),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Text(
                          topLabel,
                          style: GoogleFonts.inter(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? Colors.white70
                                : (muted ? const Color(0xFF8E949D) : _inkSecondary),
                          ),
                        ),
                        Text(
                          '${d.day}',
                          style: GoogleFonts.inter(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : (muted ? const Color(0xFF8E949D) : _inkPrimary),
                          ),
                        ),
                        Text(
                          bottomLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white70
                                : muted
                                    ? const Color(0xFF8E949D)
                                    : (isToday ? _inkSecondary : _blueInk),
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
    );
  }

  bool _exceedsClosingTime(String time24) {
    final closingMins = DurationUtils.parseTimeOfDayMinutes(
      widget.bookingData?['closingTime']?.toString(),
    );
    if (closingMins == null) return false;
    final startMins = DurationUtils.parseTimeOfDayMinutes(time24);
    if (startMins == null) return false;
    return startMins + _totalDurationMinutes > closingMins;
  }

  String _formatHourShort(int hour24) {
    final h = hour24.clamp(0, 23);
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h > 12 ? h - 12 : (h == 0 ? 12 : h);
    return '$h12 $period';
  }

  String _periodRangeLabel(
    List<SlotEntity> slots, {
    required int defaultStartHour,
    required int defaultEndHour,
  }) {
    if (slots.isEmpty) {
      return '${_formatHourShort(defaultStartHour)} – ${_formatHourShort(defaultEndHour)}';
    }
    var minH = 23;
    var maxH = 0;
    for (final s in slots) {
      final h = _slotHour(s.time);
      if (h < minH) minH = h;
      if (h > maxH) maxH = h;
    }
    final startH = minH < defaultStartHour ? minH : defaultStartHour;
    final endH = (maxH + 1) > defaultEndHour ? (maxH + 1).clamp(1, 23) : defaultEndHour;
    final startPeriod = startH >= 12 ? 'PM' : 'AM';
    final endPeriod = endH >= 12 ? 'PM' : 'AM';
    if (startPeriod == endPeriod) {
      final s12 = startH > 12 ? startH - 12 : (startH == 0 ? 12 : startH);
      return '$s12 – ${_formatHourShort(endH)}';
    }
    return '${_formatHourShort(startH)} – ${_formatHourShort(endH)}';
  }

  Widget _buildSlotsBody(SlotState state, bool isDarkMode) {
    final visibleSlots =
        state.slots.where((s) => !_exceedsClosingTime(s.time)).toList();
    if (visibleSlots.isEmpty) {
      return _buildEmptyNoSlotsState(state);
    }

    final morning = <SlotEntity>[];
    final afternoon = <SlotEntity>[];
    final evening = <SlotEntity>[];

    for (final s in visibleSlots) {
      final h = _slotHour(s.time);
      if (h < 12) {
        morning.add(s);
      } else if (h < 17) {
        afternoon.add(s);
      } else {
        evening.add(s);
      }
    }

    // Highlight one recommended "Suitable" slot if available and not fillingFast.
    String? suitableTime;
    final candidates = visibleSlots
        .where((s) => s.isAvailable && !_isSlotPast(s.time) && !s.fillingFast)
        .toList();
    if (candidates.isNotEmpty) {
      suitableTime = candidates.first.time;
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 28.h),
      children: [
        if (morning.isNotEmpty) ...[
          _buildPeriodSection(
            title: 'Morning',
            range: _periodRangeLabel(
              morning,
              defaultStartHour: 10,
              defaultEndHour: 12,
            ),
            slots: morning,
            state: state,
            suitableTime: suitableTime,
          ),
          SizedBox(height: 18.h),
        ],
        if (afternoon.isNotEmpty) ...[
          _buildPeriodSection(
            title: 'Afternoon',
            range: _periodRangeLabel(
              afternoon,
              defaultStartHour: 12,
              defaultEndHour: 17,
            ),
            slots: afternoon,
            state: state,
            suitableTime: suitableTime,
          ),
          SizedBox(height: 18.h),
        ],
        if (evening.isNotEmpty) ...[
          _buildPeriodSection(
            title: 'Evening',
            range: _periodRangeLabel(
              evening,
              defaultStartHour: 17,
              defaultEndHour: 21,
            ),
            slots: evening,
            state: state,
            suitableTime: suitableTime,
          ),
          SizedBox(height: 18.h),
        ],
        _buildLegendRow(),
      ],
    );
  }

  Widget _buildPeriodSection({
    required String title,
    required String range,
    required List<SlotEntity> slots,
    required SlotState state,
    required String? suitableTime,
  }) {
    final hasAnyTopTab = slots.any((s) =>
        s.isAvailable &&
        !_isSlotPast(s.time) &&
        (s.fillingFast || s.time == suitableTime));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: _inkPrimary,
              ),
            ),
            SizedBox(width: 8.w),
            Text(
              range,
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                color: _inkSecondary,
              ),
            ),
          ],
        ),
        SizedBox(height: hasAnyTopTab ? 18.h : 10.h),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          clipBehavior: Clip.none,
          itemCount: slots.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 8.w,
            mainAxisSpacing: 16.h,
            childAspectRatio: 2.05,
          ),
          itemBuilder: (_, idx) {
            final slot = slots[idx];
            final isSelected = state.selectedSlotTime == slot.time;
            final isUnavailable =
                slot.isBooked || slot.isBlocked || _isSlotPast(slot.time);
            final isFilling = !isUnavailable && slot.fillingFast;
            final isSuitable =
                !isUnavailable && !isFilling && slot.time == suitableTime;

            return _buildSlotChip(
              slot: slot,
              isSelected: isSelected,
              isUnavailable: isUnavailable,
              isFilling: isFilling,
              isSuitable: isSuitable,
            );
          },
        ),
      ],
    );
  }

  Widget _buildSlotChip({
    required SlotEntity slot,
    required bool isSelected,
    required bool isUnavailable,
    required bool isFilling,
    required bool isSuitable,
  }) {
    final bgColor = isSelected
        ? _inkPrimary
        : isUnavailable
            ? _disabledBg
            : Colors.white;
    final borderColor = isSelected || isUnavailable
        ? Colors.transparent
        : isSuitable
            ? _suitableBorder
            : isFilling
                ? _fillingBorder
                : const Color(0xFFE5E7EB);
    final borderWidth = (!isSelected && (isSuitable || isFilling)) ? 1.5 : 1.0;

    final badgeText = isSuitable
        ? 'Suitable'
        : isFilling
            ? 'Filling fast'
            : null;
    final badgeBg = isSuitable ? _suitableBg : _fillingBg;
    final badgeTextColor = isSuitable ? _suitableText : _fillingText;

    return GestureDetector(
      onTap: isUnavailable
          ? null
          : () {
              if (isSelected) {
                context.read<SlotBloc>().add(const ClearSelectedSlotEvent());
              } else {
                context
                    .read<SlotBloc>()
                    .add(SelectSlotEvent(slot.time, slot.salonId));
              }
            },
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: double.infinity,
            height: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(9.r),
              border: Border.all(color: borderColor, width: borderWidth),
            ),
            child: Text(
              _format12Compact(slot.time),
              style: GoogleFonts.inter(
                fontSize: 13.sp,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? Colors.white
                    : isUnavailable
                        ? const Color(0xFF9CA3AF)
                        : _inkPrimary,
                decoration:
                    isUnavailable ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          if (badgeText != null && !isSelected)
            Positioned(
              top: -13.h,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(5.r)),
                ),
                child: Text(
                  badgeText,
                  style: GoogleFonts.inter(
                    fontSize: 8.5.sp,
                    fontWeight: FontWeight.w700,
                    color: badgeTextColor,
                    height: 1.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendRow() {
    Widget item(Color bg, Color border, String label) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12.w,
            height: 12.w,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(3.r),
              border: Border.all(color: border, width: 1.2),
            ),
          ),
          SizedBox(width: 5.w),
          Text(
            label,
            style: GoogleFonts.inter(fontSize: 11.sp, color: _inkSecondary),
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 14.w,
        runSpacing: 8.h,
        children: [
          item(Colors.white, _suitableBorder, 'Suitable'),
          item(Colors.white, _fillingBorder, 'Filling fast'),
          item(_disabledBg, _disabledBg, 'Unavailable'),
          item(_inkPrimary, _inkPrimary, 'Selected'),
        ],
      ),
    );
  }

  /// 35 Empty — no slots this day (Figma 80-2)
  Widget _buildEmptyNoSlotsState(SlotState state) {
    final dayLabel = DateFormat('EEE, d MMM').format(selectedDate);
    final isClosed = state.isHoliday;
    const ghostTimes = ['10:00', '11:30', '1:00', '3:00', '4:30', '6:00'];

    return ListView(
      padding: EdgeInsets.fromLTRB(20.w, 28.h, 20.w, 28.h),
      children: [
        Center(
          child: Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            alignment: WrapAlignment.center,
            children: [
              for (final t in ghostTimes)
                Container(
                  width: 72.w,
                  height: 36.h,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _disabledBg,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    t,
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 22.h),
        Text(
          isClosed ? 'Closed on $dayLabel' : 'Fully booked on $dayLabel',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 18.sp,
            fontWeight: FontWeight.w700,
            color: _inkPrimary,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          isClosed
              ? (state.holidayReason?.isNotEmpty == true
                  ? state.holidayReason!
                  : 'The salon is closed on this day. Pick the next available time instead.')
              : 'Every slot is taken. Pick the next available time or join the waitlist.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 13.sp, color: _inkSecondary),
        ),
        if (_nextAvailable != null) ...[
          SizedBox(height: 22.h),
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: _blueSoft,
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(color: _blueAccent),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Next available',
                        style: GoogleFonts.inter(
                          fontSize: 11.sp,
                          color: _inkSecondary,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        '${DateFormat('EEE, d MMM').format(_nextAvailable!.date)} · ${_format12Period(_nextAvailable!.time24)}',
                        style: GoogleFonts.inter(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    final target = _nextAvailable!;
                    _pendingAutoSelectTime = target.time24;
                    _selectDate(target.date);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _inkPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding:
                        EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  child: Text(
                    'Pick',
                    style: GoogleFonts.inter(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!isClosed) ...[
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Join waitlist for $dayLabel',
                        style: GoogleFonts.inter(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        "We'll alert you if a slot opens up.",
                        style: GoogleFonts.inter(
                          fontSize: 12.sp,
                          color: _inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  onTap: () {
                    setState(() => _joinedWaitlist = true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text('Added to waitlist for $dayLabel alerts.'),
                      ),
                    );
                  },
                  child: Text(
                    _joinedWaitlist ? 'Joined ✓' : 'Join',
                    style: GoogleFonts.inter(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                      color: _joinedWaitlist ? _suitableText : _blueInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 52.w, color: AppColors.error),
            SizedBox(height: 12.h),
            Text(
              'Error loading slots',
              style: GoogleFonts.inter(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                color: _inkPrimary,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 13.sp, color: _inkSecondary),
            ),
            SizedBox(height: 16.h),
            ElevatedButton(
              onPressed: _loadSlots,
              style: ElevatedButton.styleFrom(
                backgroundColor: _inkPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyFooter(BuildContext context, SlotState state) {
    final hasSlot = state.hasSelectedSlot;
    final dayText = DateFormat('EEE, d MMM').format(selectedDate);
    final summaryText = hasSlot
        ? '$dayText · ${_formatServiceSpan(state.selectedSlotTime!)}'
        : '$dayText · Select a time slot';
    final priceText = _totalPrice > 0 ? '₹${_totalPrice.toStringAsFixed(0)}' : '';

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      summaryText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.5.sp,
                        color: _inkSecondary,
                      ),
                    ),
                  ),
                  if (priceText.isNotEmpty) ...[
                    SizedBox(width: 8.w),
                    Text(
                      priceText,
                      style: GoogleFonts.inter(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: 10.h),
              SizedBox(
                width: double.infinity,
                height: AppSizes.buttonHeightMain,
                child: ElevatedButton(
                  onPressed: hasSlot && !_submitting
                      ? () => _onContinue(
                            state.selectedSlotTime!,
                            state.selectedSlotId,
                          )
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _inkPrimary,
                    disabledBackgroundColor: const Color(0xFFD1D5DB),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white70,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: _submitting
                      ? SizedBox(
                          width: 20.w,
                          height: 20.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Continue',
                          style: GoogleFonts.inter(
                            fontSize: 15.sp,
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
  }
}
