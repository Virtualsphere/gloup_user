import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tressy/features/bookings/data/pending_payment_store.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/booking_location_validator.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/core/utils/validators.dart';
import 'package:tressy/features/booking_confirmation/data/models/order_model.dart';
import 'package:tressy/features/booking_confirmation/domain/usecases/cancel_pending_order_usecase.dart';
import 'package:tressy/features/booking_confirmation/domain/utils/booking_price_calculator.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_bloc.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_event.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_state.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/order_bloc.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/order_event.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/order_state.dart';
import 'package:tressy/features/coupons/presentation/bloc/coupon_bloc.dart';
import 'package:tressy/features/coupons/presentation/bloc/coupon_event.dart';
import 'package:tressy/features/coupons/presentation/bloc/coupon_state.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/selected_services_card.dart';
import 'package:tressy/shared/widgets/add_person_bottom_sheet.dart';
import 'package:tressy/shared/widgets/edit_person_bottom_sheet.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/coupons_bottom_sheet.dart';
import 'package:intl/intl.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/add_more_services_sheet.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/billing_summary_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/booking_for_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/cancellation_policy_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_booking_summary_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_coupon_section.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/booking_details_bottom_sheet.dart';
import 'package:tressy/shared/widgets/login_bottom_sheet.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/core/services/feedback_service.dart';
import 'package:tressy/shared/widgets/reason_prompt_sheet.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/booking_confirmation/presentation/pages/booking_confirmed_page.dart';
import 'package:tressy/features/booking_confirmation/presentation/pages/payment_failed_page.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/payment_pending_view.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/post_booking_sheet.dart';

class ReviewConfirmPage extends StatefulWidget {
  final Map<String, dynamic>? bookingData;

  const ReviewConfirmPage({
    super.key,
    this.bookingData,
  });

  @override
  State<ReviewConfirmPage> createState() => _ReviewConfirmPageState();
}

class _ReviewConfirmPageState extends State<ReviewConfirmPage>
    with WidgetsBindingObserver {
  String selectedBookingFor = 'myself'; // 'myself' or 'someone_else'
  int? selectedSomeoneElseIndex; // selected index for someone else profiles
  String? selectedCouponCode;
  bool useGloupCash = false; // Gloup Cash checkbox state
  List<Map<String, dynamic>> addedServices =
      []; // Track added recommended services
  List<CouponData> availableCoupons = []; // Coupons from API
  String? _lastPaymentId;
  String? _pendingOrderFingerprint;
  String? _lastCreateOrderFingerprint;
  CreateOrderRequest? _lastPaymentRequest;
  BookingContactDetails? _contactDetails;
  bool _paymentCompleted = false;
  late Razorpay _razorpay;
  late OrderBloc _orderBloc;

  static const List<ReasonOption> _checkoutExitReasons = [
    ReasonOption(code: 'price_too_high', label: 'Price is too high'),
    ReasonOption(code: 'found_better_offer', label: 'Found a better offer'),
    ReasonOption(code: 'no_suitable_slot', label: 'No suitable slot available'),
    ReasonOption(code: 'payment_issue', label: 'Payment issue / method not available'),
    ReasonOption(code: 'will_book_later', label: 'Decided to book later'),
    ReasonOption(code: 'other', label: 'Other reason'),
  ];

  Future<bool> _handleExitPrompt() async {
    if (_paymentCompleted) return true;

    final selectedReason = await ReasonPromptSheet.show(
      context,
      title: 'Wait, before you leave...',
      subtitle: 'Let us know why you are leaving checkout',
      reasons: _checkoutExitReasons,
      skipButtonText: 'Leave anyway',
    );

    int? storeId;
    final rawId = widget.bookingData?['salonId'];
    if (rawId is int) {
      storeId = rawId;
    } else if (rawId is String) {
      storeId = int.tryParse(rawId);
    }

    if (selectedReason != null && selectedReason.isNotEmpty) {
      unawaited(FeedbackService.sendFeedback(
        type: 'checkout_exit',
        reason: selectedReason,
        storeId: storeId,
      ));
    }

    return true;
  }

  int? _resolveStoreId() {
    final rawId = widget.bookingData?['salonId'];
    if (rawId is int) return rawId;
    if (rawId is String) return int.tryParse(rawId);
    return null;
  }

  /// Ids of the services in this booking, so the server can refuse coupons that
  /// don't apply to them (a hair spa coupon on a haircut).
  List<int> _selectedServiceIds() => _allSelectedServices
      .map((s) => int.tryParse('${s['id']}'))
      .whereType<int>()
      .toList();

  Future<bool> _validateCouponWithBackend(String code) async {
    try {
      final storeId = _resolveStoreId();
      final response = await sl<DioClient>().post(
        ApiRoutes.validateCoupon,
        data: {
          'code': code,
          if (storeId != null) 'store_id': storeId,
          'service_ids': _selectedServiceIds(),
        },
      );
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is Map && (data['success'] == true || data['status'] == 200)) {
          AppAnalyticsService.instance.trackCheckoutStep('apply_coupon');
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('[Coupon] Validation failed: $e');
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _orderBloc = sl<OrderBloc>();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _contactDetails = _contactFromBookingData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestProfileIfNeeded();
    });
  }

  bool _guestsPreloaded = false;
  String? _verifyRazorpayOrderId;
  String? _verifyPaymentId;
  String? _verifySignature;
  DateTime? _verifyStartedAt;

  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  static String _formatRupees(num value) =>
      '₹${_inrFormat.format(value.round())}';

  double _walletBalance(BuildContext context, {bool listen = true}) {
    try {
      final state =
          listen ? context.watch<ProfileBloc?>()?.state : context.read<ProfileBloc?>()?.state;
      String? raw;
      if (state is ProfileLoaded) raw = state.profile.wallet;
      if (state is ProfileUpdating) raw = state.profile.wallet;
      if (state is ProfileUpdateSuccess) raw = state.profile.wallet;
      if (state is ProfileUpdateFailure) raw = state.profile.wallet;
      final parsed = double.tryParse(raw ?? '0') ?? 0.0;
      return parsed > 0 ? parsed : 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// Straight-line km from the user's location to the salon, or null.
  double? _salonDistanceKm(BuildContext context) {
    try {
      final data = widget.bookingData;
      final lat = data?['salonLatitude'];
      final lng = data?['salonLongitude'];
      if (lat == null || lng == null) return null;
      final location = context.read<LocationProvider>();
      return BookingFormatters.distanceKm(
        userLat: location.latitude,
        userLng: location.longitude,
        salonLatStr: lat.toString(),
        salonLngStr: lng.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  double _payableBeforeWallet() {
    final matchedCoupon = _findCouponByCode(selectedCouponCode);
    final couponDiscount = matchedCoupon != null
        ? _resolveDiscount(
            matchedCoupon,
            _totalServiceAmount - _totalServiceDiscount,
          )
        : 0.0;
    return _billingBreakdown(
      couponDiscount: couponDiscount,
      platformFee: 3.0,
      walletAmountUsed: 0.0,
    ).finalTotal;
  }

  double _appliedWalletAmount(BuildContext context, {bool listen = true}) {
    if (!useGloupCash) return 0.0;
    return math.min(
      _walletBalance(context, listen: listen),
      _payableBeforeWallet(),
    );
  }

  BookingPriceBreakdown _currentPayableBreakdown() {
    final matchedCoupon = _findCouponByCode(selectedCouponCode);
    final couponDiscount = matchedCoupon != null
        ? _resolveDiscount(
            matchedCoupon,
            _totalServiceAmount - _totalServiceDiscount,
          )
        : 0.0;
    return _billingBreakdown(
      couponDiscount: couponDiscount,
      platformFee: 3.0,
      walletAmountUsed: _appliedWalletAmount(context),
    );
  }

  String _slotSummaryLabel() {
    final rawDate = widget.bookingData?['selectedDate'] as String? ?? '';
    String datePart = rawDate;
    final parsed = rawDate.isNotEmpty ? DateTime.tryParse(rawDate) : null;
    if (parsed != null) {
      datePart = DateFormat('EEE, d MMM').format(parsed);
    }
    final rawTime = (widget.bookingData?['selectedTime'] as String?) ??
        (widget.bookingData?['selectedTimeSlot'] as String?)
            ?.split('-')
            .first
            .trim() ??
        '';
    if (datePart.isNotEmpty && rawTime.isNotEmpty) {
      return '$datePart · $rawTime';
    }
    return datePart.isNotEmpty ? datePart : rawTime;
  }

  Future<void> _openPaymentFailedScreen(String reason) async {
    if (!mounted) return;
    final salonName = widget.bookingData?['salonName'] as String? ?? 'Salon';
    final amount = _currentPayableBreakdown().finalTotal;
    final action = await PaymentFailedPage.show(
      context,
      amount: amount,
      reason: reason,
      salonName: salonName,
      slotSummary: _slotSummaryLabel(),
    );
    if (!mounted) return;
    if (action == PaymentFailedAction.retrySameMethod ||
        action == PaymentFailedAction.tryAnotherMethod) {
      _retryPendingPayment(context);
    } else if (action == PaymentFailedAction.contactSupport) {
      GoRouter.of(context).pushNamed(RouteNames.support);
    }
  }

  Future<void> _openBookingConfirmedScreen(OrderState orderState) async {
    if (!mounted) return;
    final data = widget.bookingData ?? const <String, dynamic>{};
    final orderId =
        orderState.confirmationData?.orderId ?? orderState.order?.orderId ?? 0;
    final bookingCode = orderState.confirmationData?.bookingCode ??
        (orderId > 0 ? 'GLU-$orderId' : 'GLU-BOOKED');
    final fallbackPin = ((orderId * 7919 + 104729) % 9000 + 1000).toString();
    final servicePin = orderState.confirmationData?.servicePin ?? fallbackPin;
    final breakdown = _currentPayableBreakdown();
    final contact = _effectiveContact();
    final services = _allSelectedServices;
    final salonName = data['salonName'] as String? ?? 'Salon';
    final salonImage = data['salonImage'] as String?;
    final salonAddress = data['address'] as String?;
    final salonLat = JsonParse.toDoubleOrNull(data['salonLatitude']);
    final salonLng = JsonParse.toDoubleOrNull(data['salonLongitude']);
    final selectedDate = data['selectedDate'] as String?;
    final selectedTime = (data['selectedTime'] as String?) ??
        (data['selectedTimeSlot'] as String?)?.split('-').first.trim();

    final bookedKeys = services.map((s) => s['id'] ?? s['name']).toSet();
    final optionalServices =
        BookingPriceCalculator.normalizeServices(data['allServices'] as List?)
            .where((s) => !bookedKeys.contains(s['id'] ?? s['name']))
            .take(5)
            .toList();

    final args = BookingConfirmedArgs(
      bookingCode: bookingCode,
      servicePin: servicePin,
      salonName: salonName,
      salonImage: salonImage,
      salonAddress: salonAddress,
      salonPhone: data['salonPhone'] as String?,
      salonLat: salonLat,
      salonLng: salonLng,
      userLat: JsonParse.toDoubleOrNull(data['customerLatitude']),
      userLng: JsonParse.toDoubleOrNull(data['customerLongitude']),
      selectedDate: selectedDate,
      selectedTime: selectedTime,
      selectedTimeSlot: data['selectedTimeSlot'] as String?,
      stylistName: data['professionalName'] as String?,
      customerName: contact?.name,
      customerPhone: contact?.phone,
      services: services,
      optionalServices: optionalServices,
      salonDiscount: breakdown.serviceDiscount,
      couponDiscount: breakdown.couponDiscount,
      couponCode: selectedCouponCode,
      gstAmount: breakdown.gstAmount,
      platformFee: breakdown.platformFee,
      totalPaid: breakdown.finalTotal,
      paidAt: orderState.confirmationData?.paidAt ?? DateTime.now(),
    );

    final primaryService =
        services.isNotEmpty ? (services.first['name'] as String? ?? 'Service') : 'Salon booking';

    // Confirmed: no longer pending.
    if ((_verifyRazorpayOrderId ?? '').isNotEmpty) {
      unawaited(PendingPaymentStore.remove(_verifyRazorpayOrderId!));
    }
    // The server finishes the booking a moment after the payment: load the list
    // now and again shortly, so Upcoming shows it without a manual refresh.
    sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
    for (final delay in const [Duration(seconds: 3), Duration(seconds: 9)]) {
      Future.delayed(delay, () {
        if (sl.isRegistered<AppointmentsBloc>()) {
          sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
        }
      });
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (confirmedCtx) => BookingConfirmedPage(
          args: args,
          onViewMyBooking: () {
            sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
            GoRouter.of(confirmedCtx).go(RouteNames.bookings);
          },
          onBackToHome: () {
            PostBookingStore.queue(
              PostBookingBannerData(
                bookingCode: bookingCode,
                servicePin: servicePin,
                customerName: contact?.name,
                salonName: salonName,
                salonImage: salonImage,
                salonAddress: salonAddress,
                salonLat: salonLat,
                salonLng: salonLng,
                selectedDate: selectedDate,
                selectedTime: selectedTime,
                primaryServiceName: primaryService,
                totalServicesCount: services.length,
              ),
            );
            GoRouter.of(confirmedCtx).go(RouteNames.home);
          },
        ),
      ),
    );
  }

  CouponData? _findCouponByCode(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final coupon in availableCoupons) {
      if (coupon.couponCode == code) return coupon;
    }
    return null;
  }

  void _requestProfileIfNeeded() {
    if (!mounted) return;
    if (!LocalStorageService.isLoggedIn ||
        LocalStorageService.accessToken == null) {
      return;
    }

    final bloc = context.read<ProfileBloc>();
    final state = bloc.state;
    final shouldFetch = state is ProfileInitial ||
        state is ProfileLoggedOut ||
        state is ProfileFailure;

    if (!shouldFetch) return;

    bloc.add(const GetProfileEvent());
  }

  ProfileEntity? _profileFromState(ProfileState state) {
    if (state is ProfileLoaded) return state.profile;
    if (state is ProfileUpdating) return state.profile;
    if (state is ProfileUpdateSuccess) return state.profile;
    if (state is ProfileUpdateFailure) return state.profile;
    return null;
  }

  /// Contact details collected by the "Book Now" bottom sheet, carried
  /// through the slot-booking flow inside [ReviewConfirmPage.bookingData].
  BookingContactDetails? _contactFromBookingData() {
    final profile = _profileFromState(context.read<ProfileBloc>().state);
    final name = ((widget.bookingData?['customerName'] as String?)?.trim() ??
        profile?.fullName.trim())?.trim();
    final rawPhone = (widget.bookingData?['customerPhone'] as String?)?.trim() ??
        (profile != null && profile.phone > 0 ? profile.phone.toString() : null);
    final phone = Validators.normalizeIndianMobile(rawPhone);
    final email = ((widget.bookingData?['customerEmail'] as String?)?.trim() ??
        profile?.email.trim())?.trim();
    final gender = Validators.normalizeGender(
      (widget.bookingData?['customerGender'] as String?) ?? profile?.gender,
    );

    if (name == null ||
        name.isEmpty ||
        phone == null ||
        !Validators.isValidIndianMobile(phone) ||
        email == null ||
        email.isEmpty ||
        gender == null) {
      return null;
    }

    return BookingContactDetails(
      name: name,
      phone: phone,
      email: email,
      gender: gender,
    );
  }

  BookingContactDetails? _effectiveContact() {
    final explicit = _contactDetails;
    if (explicit != null &&
        Validators.isValidIndianMobile(explicit.phone) &&
        Validators.isValidGender(explicit.gender)) {
      return explicit;
    }
    return _contactFromBookingData();
  }

  Future<BookingContactDetails?> _promptForContactDetails() async {
    final profile = _profileFromState(context.read<ProfileBloc>().state);
    final current = _effectiveContact();
    final initialPhone = Validators.normalizeIndianMobile(
      current?.phone ??
          ((profile?.phone ?? 0) > 0 ? profile!.phone.toString() : null),
    );
    final contact = await showBookingDetailsBottomSheet(
      context,
      initialName: current?.name ?? profile?.fullName,
      initialPhone: initialPhone,
      initialEmail: current?.email ?? profile?.email,
      initialGender: Validators.normalizeGender(
        current?.gender ?? profile?.gender,
      ),
      submitButtonText: 'Save details',
    );
    if (contact == null || !mounted) return null;

    final cleanPhone = Validators.normalizeIndianMobile(contact.phone);
    if (cleanPhone == null) {
      CustomToast.showError(
        context,
        'Please enter a valid 10-digit mobile number',
      );
      return null;
    }

    final gender = Validators.normalizeGender(contact.gender);
    if (gender == null) return null;

    final normalized = BookingContactDetails(
      name: contact.name.trim(),
      phone: cleanPhone,
      email: contact.email.trim().toLowerCase(),
      gender: gender,
    );

    // Persist gender (and contact) on profile.
    if (profile != null) {
      final names = normalized.name.split(' ');
      final firstName = names.first;
      final lastName =
          names.length > 1 ? names.sublist(1).join(' ') : '';

      final updatedProfile = profile.copyWith(
        firstname: firstName,
        lastname: lastName,
        phone: int.tryParse(cleanPhone) ?? profile.phone,
        email: normalized.email,
        gender: gender,
      );
      context.read<ProfileBloc>().add(UpdateProfileEvent(updatedProfile));
    }

    setState(() => _contactDetails = normalized);
    return normalized;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final order = _orderBloc.state.order;
    if (order != null && !_orderBloc.state.isPaymentVerified) {
      unawaited(
        sl<CancelPendingOrderUseCase>().call(orderId: order.orderId),
      );
    }
    _razorpay.clear();
    _orderBloc.close();
    super.dispose();
  }

  void _openRazorpay(String razorpayOrderId, double amount, String salonName) {
    final options = {
      'key': ApiRoutes.razorpayKey,
      'amount': (amount * 100).toInt(), // Razorpay expects paise
      'order_id': razorpayOrderId,
      'name': salonName,
      'description': 'Salon Booking Payment',
      'send_sms_hash': true,
      'prefill': {
        'contact': _contactDetails?.phone ?? '',
        'email': _contactDetails?.email ?? '',
      },
      'theme': {'color': '#000000'},
    };
    _razorpay.open(options);
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    _lastPaymentId = response.paymentId;
    _verifyRazorpayOrderId = response.orderId ?? '';
    _verifyPaymentId = response.paymentId ?? '';
    _verifySignature = response.signature ?? '';
    _verifyStartedAt = DateTime.now();
    // Paid at Razorpay: until the server confirms, My bookings shows it as
    // "Payment pending" rather than not at all.
    final rawStoreId = widget.bookingData?['salonId'];
    unawaited(PendingPaymentStore.add(PendingPaymentBooking(
      orderId: _verifyRazorpayOrderId!.isNotEmpty
          ? _verifyRazorpayOrderId!
          : (_verifyPaymentId ?? DateTime.now().toIso8601String()),
      storeId: rawStoreId is int ? rawStoreId : int.tryParse('$rawStoreId'),
      salonName: widget.bookingData?['salonName'] as String? ?? 'Salon',
      bookingDate: (widget.bookingData?['selectedDate'] as String? ?? '')
          .split('T')
          .first,
      slotLabel: _slotSummaryLabel(),
      amount: _currentPayableBreakdown().finalTotal,
      savedAt: DateTime.now(),
    )));
    _orderBloc.add(
      VerifyPaymentEvent(
        razorpayOrderId: _verifyRazorpayOrderId!,
        razorpayPaymentId: _verifyPaymentId!,
        razorpaySignature: _verifySignature!,
      ),
    );
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    final orderId = _orderBloc.state.order?.orderId;
    _pendingOrderFingerprint = null;
    _orderBloc.add(PaymentFailedEvent(orderId: orderId));
    _openPaymentFailedScreen(_paymentFailureMessage(response));
  }

  String _paymentFailureMessage(PaymentFailureResponse response) {
    final razorpayMessage = response.message?.trim();
    if (razorpayMessage != null && razorpayMessage.isNotEmpty) {
      return razorpayMessage;
    }
    return 'Payment was not completed. Your slot has been released — you can try again.';
  }

  String _orderFingerprint(CreateOrderRequest request) {
    final serviceIds =
        request.services.map((service) => service['service_id']).join(',');
    return '${request.slotId}|$serviceIds|${request.finalAmount}|'
        '${request.couponCode ?? ''}|${request.walletAmountUsed}|'
        '${request.bookingFor}|${request.guestId ?? ''}|'
        '${request.professionalId ?? ''}|'
        '${request.customerName}|${request.customerPhone}|'
        '${request.customerEmail}';
  }

  void _retryPendingPayment(BuildContext context) {
    final request = _lastPaymentRequest;
    if (request == null) return;

    _initiateOrResumePayment(context, request);
  }

  void _initiateOrResumePayment(
    BuildContext context,
    CreateOrderRequest request,
  ) {
    _lastPaymentRequest = request;
    final orderState = context.read<OrderBloc>().state;
    final fingerprint = _orderFingerprint(request);
    final salonName = widget.bookingData?['salonName'] as String? ?? 'Salon';

    final canReusePendingOrder = orderState.order != null &&
        !orderState.isPaymentVerified &&
        _pendingOrderFingerprint == fingerprint;

    if (canReusePendingOrder) {
      final order = orderState.order!;
      _openRazorpay(order.razorpayOrderId, order.amount, salonName);
      return;
    }

    if (orderState.order != null &&
        !orderState.isPaymentVerified &&
        _pendingOrderFingerprint != null &&
        _pendingOrderFingerprint != fingerprint) {
      CustomToast.showInfo(
        context,
        'Booking details changed. Starting a new payment.',
      );
    }

    _lastCreateOrderFingerprint = fingerprint;
    context.read<OrderBloc>().add(CreateOrderEvent(request));
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    CustomToast.showInfo(
      context,
      'External wallet selected: ${response.walletName}',
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh when app comes to foreground
    if (state == AppLifecycleState.resumed) {
      setState(() {
        // This will trigger rebuild and check login state again
      });
    }
  }

  List<Map<String, dynamic>> get _allSelectedServices {
    final selectedServices = widget.bookingData?['selectedServices'];
    return [
      ...BookingPriceCalculator.normalizeServices(
        selectedServices is List ? selectedServices : null,
      ),
      ...BookingPriceCalculator.normalizeServices(addedServices),
    ];
  }

  /// MRP / list total shown as "Amount" (falls back to selling price per line).
  double get _totalServiceAmount =>
      BookingPriceCalculator.fromServices(_allSelectedServices).listAmount;

  /// Sum of (MRP − selling) for discounted lines only.
  double get _totalServiceDiscount =>
      BookingPriceCalculator.fromServices(_allSelectedServices).serviceDiscount;

  BookingPriceBreakdown _billingBreakdown({
    double couponDiscount = 0.0,
    double platformFee = 0.0,
    double walletAmountUsed = 0.0,
  }) {
    return BookingPriceCalculator.fromServices(
      _allSelectedServices,
      couponDiscount: couponDiscount,
      platformFee: platformFee,
      walletAmountUsed: walletAmountUsed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isLoggedIn = LocalStorageService.isLoggedIn &&
        LocalStorageService.accessToken != null;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => sl<CouponBloc>()
            ..add(GetActiveCouponsEvent(
              storeId: _resolveStoreId(),
              serviceIds: _selectedServiceIds(),
            )),
        ),
        BlocProvider<OrderBloc>.value(value: _orderBloc),
      ],
      child: BlocListener<OrderBloc, OrderState>(
        listener: (context, orderState) {
          if (orderState.isSuccess && orderState.order != null) {
            final order = orderState.order!;
            if (order.paidByWallet || order.amount <= 0) {
              _paymentCompleted = true;
              _pendingOrderFingerprint = null;
              _lastCreateOrderFingerprint = null;
              try {
                context.read<ProfileBloc?>()?.add(RefreshProfileEvent());
              } catch (_) {}
              AppAnalyticsService.instance.trackCheckoutStep(
                'payment_success',
                screen: 'payment_success',
              );
              _openBookingConfirmedScreen(
                orderState.copyWithPaymentVerified(
                  confirmationData: order.confirmationData,
                ),
              );
              return;
            }
            final salonName =
                widget.bookingData?['salonName'] as String? ?? 'Salon';
            _pendingOrderFingerprint = _lastCreateOrderFingerprint;
            _openRazorpay(order.razorpayOrderId, order.amount, salonName);
            _orderBloc.add(const RazorpayOpenedEvent());
          } else if (orderState.isPaymentVerified) {
            _paymentCompleted = true;
            _pendingOrderFingerprint = null;
            _lastCreateOrderFingerprint = null;
            AppAnalyticsService.instance.trackCheckoutStep(
              'payment_success',
              screen: 'payment_success',
            );
            _openBookingConfirmedScreen(orderState);
          } else if (orderState.errorMessage != null) {
            // Show failed page if verification failed, else toast for order creation errors
            if (orderState.isVerifyingPayment == false &&
                _lastPaymentId != null) {
              _openPaymentFailedScreen(orderState.errorMessage!);
            } else {
              CustomToast.showError(context, orderState.errorMessage!);
            }
          }
        },
        child: BlocBuilder<OrderBloc, OrderState>(
          builder: (context, orderState) => Stack(
            children: [
              PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, result) async {
                  if (didPop) return;
                  final nav = Navigator.of(context);
                  final allow = await _handleExitPrompt();
                  if (allow && mounted) {
                    nav.pop();
                  }
                },
                child: Scaffold(
                  backgroundColor: isDarkMode
                      ? AppColors.backgroundDark
                      : const Color(0xFFF3F4F6),
                  appBar: AppBar(
                    backgroundColor:
                        isDarkMode ? AppColors.surfaceDark : Colors.white,
                    elevation: 0,
                    surfaceTintColor: Colors.transparent,
                    leading: IconButton(
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        size: 28,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF111827),
                      ),
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        final allow = await _handleExitPrompt();
                        if (allow && mounted) {
                          nav.pop();
                        }
                      },
                    ),
                    title: Text(
                      'Review & confirm',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF111827),
                      ),
                    ),
                    centerTitle: false,
                    titleSpacing: 0,
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: isDarkMode
                            ? AppColors.borderDark
                            : const Color(0xFFE5E9F0),
                      ),
                    ),
                  ),
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.only(top: 14, bottom: 110),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.bookingData != null) ...[
                          // 1. WHO IS THIS BOOKING FOR?
                          if (!isLoggedIn)
                            BookingForCard(
                              selectedBookingFor: 'myself',
                              selectedGuestIndex: null,
                              guests: const [],
                              isLoadingGuests: false,
                              onSelectMyself: () {},
                              onSelectGuest: (_) {},
                              onAddGuest: () => _promptLoginAndRefresh(context),
                            )
                          else
                            Builder(
                              builder: (context) {
                                if (!_guestsPreloaded) {
                                  _guestsPreloaded = true;
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted) {
                                      context
                                          .read<GuestBloc>()
                                          .add(const LoadGuestsEvent());
                                    }
                                  });
                                }
                                return BlocConsumer<GuestBloc, GuestState>(
                                  listener: (context, guestState) {
                                    if (guestState.addSuccessMessage != null) {
                                      CustomToast.showSuccess(
                                        context,
                                        guestState.addSuccessMessage!,
                                      );
                                    }
                                    if (guestState.updateSuccessMessage !=
                                        null) {
                                      CustomToast.showSuccess(
                                        context,
                                        guestState.updateSuccessMessage!,
                                      );
                                    }
                                  },
                                  builder: (context, guestState) {
                                    return BookingForCard(
                                      selectedBookingFor: selectedBookingFor,
                                      selectedGuestIndex:
                                          selectedSomeoneElseIndex,
                                      guests: guestState.guests,
                                      isLoadingGuests: guestState.isLoading,
                                      onSelectMyself: () {
                                        setState(() {
                                          selectedBookingFor = 'myself';
                                          selectedSomeoneElseIndex = null;
                                        });
                                      },
                                      onSelectGuest: (index) {
                                        setState(() {
                                          selectedBookingFor = 'someone_else';
                                          selectedSomeoneElseIndex = index;
                                        });
                                        context
                                            .read<GuestBloc>()
                                            .add(SelectGuestEvent(index));
                                      },
                                      onEditGuest: (index, guest) {
                                        if (guest.guestId == null) return;
                                        showEditPersonBottomSheet(
                                          context,
                                          initialName: guest.name,
                                          initialAge: guest.age,
                                          initialGender: guest.gender,
                                          initialPhone: guest.phone,
                                          onSave: (result) {
                                            context.read<GuestBloc>().add(
                                                  UpdateGuestEvent(
                                                    guestId: guest.guestId!,
                                                    name: result.fullName,
                                                    gender: result.gender,
                                                    age: result.age,
                                                    phone: result.phone,
                                                  ),
                                                );
                                            CustomToast.showInfo(
                                              context,
                                              'Updating ${result.fullName}...',
                                            );
                                          },
                                        );
                                      },
                                      onAddGuest: () {
                                        showAddPersonBottomSheet(context);
                                      },
                                    );
                                  },
                                );
                              },
                            ),
                          const SizedBox(height: 12),

                          // 2. Booking Summary + Stylist & Time Slot
                          ReviewBookingSummaryCard(
                            salonName:
                                widget.bookingData!['salonName'] as String? ??
                                    'Salon',
                            salonImage:
                                widget.bookingData!['salonImage'] as String?,
                            address: widget.bookingData!['address'] as String?,
                            rating: JsonParse.toDouble(
                                widget.bookingData!['rating']),
                            distanceKm: _salonDistanceKm(context),
                            selectedDate:
                                widget.bookingData!['selectedDate'] as String?,
                            selectedTime:
                                widget.bookingData!['selectedTime'] as String?,
                            selectedTimeSlot:
                                (widget.bookingData!['selectedTimeSlot'] ??
                                        widget.bookingData![
                                            'selectedTimeFormatted'])
                                    as String?,
                            services: _allSelectedServices,
                            stylistName:                                 (widget.bookingData!['professionalName']
                                    as String?),
                            // No stylist picker in the design: Change goes
                            // back to pick another slot.
                            onChangePressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(height: 12),

                          // 3. SERVICES (N) + "+ Add more"
                          SelectedServicesCard(
                            services: _allSelectedServices,
                            onAddMore: () async {
                              final rawAll =
                                  widget.bookingData!['allServices'];
                              if (rawAll is! List || rawAll.isEmpty) {
                                Navigator.of(context).pop();
                                return;
                              }
                              final allNormalized =
                                  BookingPriceCalculator.normalizeServices(
                                rawAll,
                              );
                              final baseNormalized =
                                  BookingPriceCalculator.normalizeServices(
                                widget.bookingData!['selectedServices']
                                    as List?,
                              );
                              final updated = await showAddMoreServicesSheet(
                                context,
                                allServices: allNormalized,
                                baseSelectedServices: baseNormalized,
                                addedServices: addedServices,
                              );
                              if (updated != null && mounted) {
                                setState(() {
                                  addedServices
                                    ..clear()
                                    ..addAll(updated);
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 12),

                          // 4. Coupon Card + "View all coupons >"
                          if (!isLoggedIn)
                            ReviewCouponSection(
                              isLoggedIn: false,
                              appliedCouponCode: null,
                              appliedSavings: 0,
                              availableCount: 0,
                              onOpenCouponsSheet: () =>
                                  _promptLoginAndRefresh(context),
                              onRemoveCoupon: () {},
                            )
                          else
                            BlocBuilder<CouponBloc, CouponState>(
                              builder: (context, couponState) {
                                if (couponState is CouponLoaded) {
                                  final synced = couponState.coupons
                                      .map(_convertToCouponData)
                                      .toList();
                                  if (synced.length != availableCoupons.length ||
                                      !synced.every((s) => availableCoupons.any(
                                          (a) => a.couponCode == s.couponCode))) {
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                      if (mounted) {
                                        setState(() {
                                          availableCoupons = synced;
                                        });
                                      }
                                    });
                                  }
                                }

                                final discountedAmount =
                                    _totalServiceAmount - _totalServiceDiscount;
                                final appliedCoupon =
                                    _findCouponByCode(selectedCouponCode);
                                final isAppliedValid = appliedCoupon != null &&
                                    discountedAmount >=
                                        (appliedCoupon.discountAmount
                                                .toDouble() +
                                            30);

                                if (selectedCouponCode != null &&
                                    appliedCoupon != null &&
                                    !isAppliedValid) {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted) {
                                      setState(() {
                                        selectedCouponCode = null;
                                      });
                                      CustomToast.showWarning(
                                        context,
                                        'Coupon removed: Add more services to apply this coupon',
                                      );
                                    }
                                  });
                                }

                                final appliedSavings = appliedCoupon != null
                                    ? _resolveDiscount(
                                            appliedCoupon, discountedAmount)
                                        .round()
                                    : 0;

                                return ReviewCouponSection(
                                  isLoggedIn: true,
                                  isLoading: couponState is CouponLoading &&
                                      availableCoupons.isEmpty,
                                  appliedCouponCode: selectedCouponCode,
                                  appliedSavings: appliedSavings,
                                  availableCount: availableCoupons.length,
                                  onRemoveCoupon: () {
                                    setState(() {
                                      selectedCouponCode = null;
                                    });
                                  },
                                  onOpenCouponsSheet: () async {
                                    final sheetResult =
                                        await showCouponsBottomSheet(
                                      context,
                                      coupons: availableCoupons,
                                      selectedCouponCode: selectedCouponCode,
                                      serviceAmount: discountedAmount,
                                      onValidateCode:
                                          _validateCouponWithBackend,
                                    );
                                    if (sheetResult == null ||
                                        sheetResult == selectedCouponCode ||
                                        !mounted) {
                                      return;
                                    }
                                    if (!context.mounted) return;
                                    final valid =
                                        await _validateCouponWithBackend(
                                            sheetResult);
                                    if (!mounted || !context.mounted) return;
                                    if (!valid) {
                                      CustomToast.showError(
                                        context,
                                        'The coupon is invalid or has expired',
                                      );
                                      return;
                                    }
                                    // Figma: no extra "Coupon Applied" pop-up. The sheet marks
                                    // the coupon Applied and the page shows "<code> applied".
                                    setState(() {
                                      selectedCouponCode = sheetResult;
                                    });
                                  },
                                );
                              },
                            ),
                          const SizedBox(height: 12),

                          // 4b. GloUp Wallet option
                          if (isLoggedIn) ...[
                            _buildGloupWalletCard(context, isDarkMode),
                            const SizedBox(height: 12),
                          ],

                          // 5. BILL DETAILS card + savings pill
                          BillingSummaryCard(
                            serviceAmount: _totalServiceAmount,
                            couponDiscount: _findCouponByCode(
                                        selectedCouponCode) !=
                                    null
                                ? _resolveDiscount(
                                    _findCouponByCode(selectedCouponCode)!,
                                    _totalServiceAmount - _totalServiceDiscount,
                                  )
                                : null,
                            appliedCouponCode: selectedCouponCode,
                            serviceDiscount: _totalServiceDiscount,
                            gstPercentage: 5.0,
                            platformFee: 3.0,
                            isPlatformFeeWaived: false,
                            gloupCash: _appliedWalletAmount(context),
                          ),
                          const SizedBox(height: 12),

                          // 6. Cancellation policy card
                          const CancellationPolicyCard(),
                        ],
                      ],
                    ),
                  ),
                  bottomNavigationBar: _buildBottomConfirmButton(
                      context, isDarkMode, isLoggedIn),
                ),
              ),
              if (orderState.isVerifyingPayment)
                Positioned.fill(
                  child: PaymentPendingView(
                    amount: _currentPayableBreakdown().finalTotal,
                    orderRef: orderState.order?.razorpayOrderId ??
                        _verifyRazorpayOrderId ??
                        'GLU-PENDING',
                    startedAt: _verifyStartedAt ?? DateTime.now(),
                    onCheckStatusNow: () {
                      if (_verifyRazorpayOrderId != null &&
                          _verifyPaymentId != null &&
                          _verifySignature != null) {
                        _orderBloc.add(
                          VerifyPaymentEvent(
                            razorpayOrderId: _verifyRazorpayOrderId!,
                            razorpayPaymentId: _verifyPaymentId!,
                            razorpaySignature: _verifySignature!,
                          ),
                        );
                      }
                    },
                    onGoToMyBookings: () {
                      sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
                      GoRouter.of(context).go(RouteNames.bookings);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _promptLoginAndRefresh(BuildContext sheetHostContext) async {
    await LoginBottomSheet.show(sheetHostContext);
    if (!mounted) return;
    setState(() {
      _guestsPreloaded = false;
    });
    if (LocalStorageService.isLoggedIn &&
        LocalStorageService.accessToken != null) {
      context.read<ProfileBloc>().add(const GetProfileEvent());
      context.read<GuestBloc>().add(const LoadGuestsEvent());
    }
  }

  /// Convert CouponEntity to CouponData for UI compatibility
  CouponData _convertToCouponData(dynamic coupon) {
    return CouponData(
      discountAmount: coupon.discountAmount as int,
      id: coupon.id as int,
      couponCode: coupon.code as String,
      discountType: coupon.discountType as String,
      description: coupon.description as String?,
      expiryDate: coupon.expiryDate as DateTime?,
    );
  }

  /// Resolve the actual discount amount based on coupon type.
  double _resolveDiscount(CouponData coupon, double serviceAmount) {
    if (coupon.discountType == 'percentage') {
      return (coupon.discountAmount / 100) * serviceAmount;
    }
    return coupon.discountAmount.toDouble();
  }

  Widget _buildGloupWalletCard(BuildContext context, bool isDarkMode) {
    final balance = _walletBalance(context);
    final payable = _payableBeforeWallet();
    final applied = _appliedWalletAmount(context);
    final hasBalance = balance > 0;
    final remaining = math.max(0.0, payable - applied);

    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = useGloupCash && hasBalance
        ? const Color(0xFF93C5FD)
        : (isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0));
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final subtitleColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: hasBalance
              ? () {
                  setState(() {
                    useGloupCash = !useGloupCash;
                  });
                }
              : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: useGloupCash && hasBalance
                        ? const Color(0xFFEAF2FC)
                        : const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: useGloupCash && hasBalance
                        ? const Color(0xFF2E6FA6)
                        : const Color(0xFF4B5563),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Pay via GloUp Wallet',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: hasBalance
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${BookingFormatters.rupeesExact(balance)} bal',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: hasBalance
                                    ? const Color(0xFF15803D)
                                    : subtitleColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        !hasBalance
                            ? 'No wallet balance available'
                            : useGloupCash
                                ? (remaining <= 0
                                    ? 'Full ${BookingFormatters.rupeesExact(applied)} covered by wallet'
                                    : 'Using ${BookingFormatters.rupeesExact(applied)} · ${BookingFormatters.rupeesExact(remaining)} via UPI/Card')
                                : 'Tap to apply up to ${BookingFormatters.rupeesExact(math.min(balance, payable))}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: useGloupCash && hasBalance
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: useGloupCash && hasBalance
                              ? const Color(0xFF2E6FA6)
                              : subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  value: hasBalance && useGloupCash,
                  onChanged: hasBalance
                      ? (value) {
                          setState(() {
                            useGloupCash = value ?? false;
                          });
                        }
                      : null,
                  activeColor: const Color(0xFF2E6FA6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPaymentAndContactSheet(BuildContext context) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final contact = _effectiveContact();
    final sheetBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedText =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0);
    final walletBalance = _walletBalance(context, listen: false);
    final payableBeforeWallet = _payableBeforeWallet();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final hasWallet = walletBalance > 0;
          final appliedWallet = useGloupCash && hasWallet
              ? math.min(walletBalance, payableBeforeWallet)
              : 0.0;
          final remaining = math.max(0.0, payableBeforeWallet - appliedWallet);

          return Container(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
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
                      'Payment & contact details',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: hasWallet
                          ? () {
                              setState(() {
                                useGloupCash = !useGloupCash;
                              });
                              setSheetState(() {});
                            }
                          : null,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: useGloupCash && hasWallet
                              ? const Color(0xFFEAF2FC)
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: useGloupCash && hasWallet
                                ? const Color(0xFF93C5FD)
                                : borderColor,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 20,
                              color: useGloupCash && hasWallet
                                  ? const Color(0xFF2E6FA6)
                                  : mutedText,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'GloUp Wallet · Available ${BookingFormatters.rupeesExact(walletBalance)}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: primaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    !hasWallet
                                        ? 'No wallet balance available'
                                        : useGloupCash
                                            ? (remaining <= 0
                                                ? 'Full ${_formatRupees(appliedWallet)} paid via GloUp Wallet'
                                                : 'Using ${_formatRupees(appliedWallet)} from wallet · ${_formatRupees(remaining)} via Razorpay')
                                            : 'Tap to pay using GloUp Wallet balance',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: useGloupCash && hasWallet
                                          ? const Color(0xFF2E6FA6)
                                          : mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Checkbox(
                              value: useGloupCash && hasWallet,
                              onChanged: hasWallet
                                  ? (val) {
                                      setState(() {
                                        useGloupCash = val ?? false;
                                      });
                                      setSheetState(() {});
                                    }
                                  : null,
                              activeColor: const Color(0xFF2E6FA6),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: remaining > 0
                            ? const Color(0xFFEAF2FC)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: remaining > 0
                              ? const Color(0xFF93C5FD)
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 20,
                            color: remaining > 0
                                ? const Color(0xFF2E6FA6)
                                : mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              remaining > 0
                                  ? 'Secured via Razorpay · Supports GPay, PhonePe, UPI, Cards & Netbanking'
                                  : 'No Razorpay payment needed · Confirmed instantly via GloUp Wallet',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: remaining > 0
                                    ? const Color(0xFF2E6FA6)
                                    : mutedText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  contact?.name ?? 'Booking contact missing',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  contact != null
                                      ? '${contact.phone} · ${contact.email}'
                                      : 'Tap Edit to add phone, email & gender',
                                  style: TextStyle(
                                      fontSize: 12, color: mutedText),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(sheetCtx);
                              await _promptForContactDetails();
                            },
                            child: const Text(
                              'Edit',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2E6FA6),
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildBottomConfirmButton(
      BuildContext context, bool isDarkMode, bool isLoggedIn) {
    final surfaceBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0);
    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedText =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    if (!isLoggedIn) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: surfaceBg,
          border: Border(top: BorderSide(color: borderColor, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            height: AppSizes.buttonHeightMain,
            child: ElevatedButton(
              onPressed: () => _promptLoginAndRefresh(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF262A30),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Login to continue',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
    }

    final matchedCoupon = _findCouponByCode(selectedCouponCode);
    final couponDiscount = matchedCoupon != null
        ? _resolveDiscount(
            matchedCoupon,
            _totalServiceAmount - _totalServiceDiscount,
          )
        : 0.0;
    final couponId = matchedCoupon?.id;
    final serviceAmount = _totalServiceAmount;
    final serviceDiscount = _totalServiceDiscount;
    const platformFee = 3.0;
    final gloupCash = _appliedWalletAmount(context);

    final billing = _billingBreakdown(
      couponDiscount: couponDiscount,
      platformFee: platformFee,
      walletAmountUsed: gloupCash,
    );
    final gst = billing.gstAmount;
    final finalTotal = billing.finalTotal;
    final isFullWallet = gloupCash > 0 && finalTotal <= 0;
    final payUsingLabel = isFullWallet
        ? 'GloUp Wallet'
        : gloupCash > 0
            ? 'Wallet + UPI'
            : 'UPI · Card';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: surfaceBg,
        border: Border(top: BorderSide(color: borderColor, width: 1)),
        boxShadow: isDarkMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D0F172A),
                  blurRadius: 12,
                  offset: Offset(0, -3),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Left: PAY USING v / Razorpay · UPI
            GestureDetector(
              onTap: () => _showPaymentAndContactSheet(context),
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PAY USING',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                          color: mutedText,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: mutedText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    payUsingLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            // Right: Dark pill Pay & book button
            Expanded(
              child: BlocBuilder<OrderBloc, OrderState>(
                builder: (context, orderState) {
                  final busy =
                      orderState.isLoading || orderState.isVerifyingPayment;
                  return SizedBox(
                    height: AppSizes.buttonHeightMain,
                    child: ElevatedButton(
                      onPressed: busy
                          ? null
                          : () async {
                              AppAnalyticsService.instance
                                  .trackTap('pay_button', screen: 'checkout');
                              AppAnalyticsService.instance
                                  .trackCheckoutStep('payment_page');
                              final allSelectedServices = _allSelectedServices;
                              final servicesPayload = allSelectedServices
                                  .map((s) => {'service_id': s['id']})
                                  .toList();

                              final guestState =
                                  context.read<GuestBloc>().state;
                              final selectedGuest =
                                  selectedBookingFor == 'someone_else' &&
                                          selectedSomeoneElseIndex != null &&
                                          selectedSomeoneElseIndex! <
                                              guestState.guests.length
                                      ? guestState
                                          .guests[selectedSomeoneElseIndex!]
                                      : null;

                              if (selectedBookingFor == 'someone_else') {
                                if (selectedGuest == null) {
                                  CustomToast.showError(
                                    context,
                                    'Please select who you are booking for',
                                  );
                                  return;
                                }
                                if (!Validators.isValidGender(
                                    selectedGuest.gender)) {
                                  CustomToast.showError(
                                    context,
                                    'Guest gender must be Male or Female. Please edit the guest.',
                                  );
                                  return;
                                }
                                if (!Validators.isValidIndianMobile(
                                    selectedGuest.phone)) {
                                  CustomToast.showError(
                                    context,
                                    'A valid 10-digit mobile number is required for the guest. Please edit the guest.',
                                  );
                                  return;
                                }
                              }

                              var contact = _effectiveContact();
                              if (contact == null ||
                                  !Validators.isValidIndianMobile(
                                      contact.phone) ||
                                  !Validators.isValidGender(contact.gender)) {
                                contact = await _promptForContactDetails();
                                if (contact == null || !context.mounted) return;
                              }

                              var cleanCustomerPhone =
                                  Validators.normalizeIndianMobile(
                                      contact.phone);
                              if (cleanCustomerPhone == null) {
                                CustomToast.showError(
                                  context,
                                  'A valid 10-digit mobile number is required before confirming your booking.',
                                );
                                contact = await _promptForContactDetails();
                                if (contact == null || !context.mounted) return;
                                cleanCustomerPhone =
                                    Validators.normalizeIndianMobile(
                                        contact.phone);
                                if (cleanCustomerPhone == null) return;
                              }
                              _contactDetails = contact;

                              final position = await BookingLocationValidator
                                  .ensureLocationEnabled(context);
                              if (position == null || !context.mounted) return;

                              final request = CreateOrderRequest(
                                bookingDate:
                                    widget.bookingData!['selectedDate'] ?? '',
                                slotId:
                                    widget.bookingData!['slotId'] as int? ?? 0,
                                services: servicesPayload,
                                isCombo: false,
                                bookingFor: selectedBookingFor,
                                guestId: selectedGuest?.guestId,
                                professionalId: widget
                                    .bookingData!['professionalId'] as int?,
                                storeId: widget.bookingData!['salonId'],
                                gst: gst,
                                platformFee: platformFee,
                                serviceAmount: serviceAmount,
                                serviceDiscount: serviceDiscount,
                                couponDiscount:
                                    couponDiscount > 0 ? couponDiscount : null,
                                couponId: couponId,
                                couponCode: selectedCouponCode,
                                walletAmountUsed: gloupCash,
                                finalAmount: finalTotal,
                                customerName: contact.name,
                                customerPhone: cleanCustomerPhone,
                                customerEmail: contact.email,
                                lat: position.latitude,
                                lng: position.longitude,
                              );

                              _initiateOrResumePayment(context, request);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF262A30),
                        disabledBackgroundColor: const Color(0xFF4B5563),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: busy
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Processing...',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isFullWallet
                                          ? _formatRupees(gloupCash)
                                          : _formatRupees(finalTotal),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.1,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      isFullWallet ? 'WALLET' : 'TOTAL',
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        letterSpacing: 0.6,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFD1D5DB),
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  isFullWallet ? 'Pay via Wallet' : 'Pay & book',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 20,
                                  color: Colors.white,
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
    );
  }
}
