import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:tressy/features/bookings/data/pending_payment_store.dart';
import 'package:tressy/features/bookings/presentation/widgets/pending_payment_card.dart';
import 'package:tressy/core/router/tab_events.dart';
import 'package:tressy/features/directions/presentation/pages/salon_route_page.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/features/home/presentation/widgets/home_salon_card.dart';
import 'package:tressy/features/home/presentation/bloc/home_bloc.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_state.dart';
import 'package:tressy/features/bookings/presentation/pages/booking_details_page.dart';
import 'package:tressy/features/bookings/presentation/pages/reschedule_booking_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/features/bookings/presentation/widgets/bookings_shimmer.dart';
import 'package:tressy/features/bookings/presentation/widgets/cancelled_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/past_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/upcoming_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/zeno_pay_banner.dart';
import 'package:tressy/features/my_reviews/rate_visit_page.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/shared/widgets/login_required_widget.dart';
import 'package:url_launcher/url_launcher.dart';

/// "22 My bookings — Upcoming", "22b My bookings — Past", and
/// "22c My bookings — Cancelled" matching Figma section 08 (`node-id=152-2`).
class BookingsPage extends StatefulWidget {
  const BookingsPage({super.key});

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  late AppointmentsBloc _appointmentsBloc;

  final Set<int> _pendingReviewStoreIds = {};
  final Set<int> _reviewedStoreIds = {};
  final Map<int, double> _localRatings = {};
  bool _pendingReviewsLoaded = false;

  PageController? _upcomingPageController;
  int _upcomingPageIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _appointmentsBloc = sl<AppointmentsBloc>();
    WidgetsBinding.instance.addObserver(this);
    TabEvents.taps.addListener(_onTabTapped);
    _refresh();
  }

  bool get _isAuthenticated =>
      LocalStorageService.accessToken != null &&
      LocalStorageService.accessToken!.isNotEmpty;

  /// Bookings live behind the bottom tabs, so the list is only as fresh as the
  /// last load. A booking completed in the admin panel, or just paid for, must
  /// show up (and be rateable) without restarting the app.
  void _refresh() {
    if (!_isAuthenticated) return;
    PendingPaymentStore.reload();
    _appointmentsBloc.add(const LoadAppointmentsEvent());
    _loadPendingReviews();
  }

  void _onTabTapped() {
    final tap = TabEvents.taps.value;
    if (tap != null && tap.index == 1) _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refresh();
  }

  Future<void> _loadPendingReviews() async {
    // My reviews too: a visit the user already rated shows "You rated ★N"
    // (Figma 22b) instead of a bare "Completed".
    final results = await Future.wait([
      ReviewService.fetchPendingReviews(),
      ReviewService.fetchMyReviews(limit: 50),
    ]);
    if (!mounted) return;
    final pending = results[0] as List<PendingReview>;
    final mine = results[1] as MyReviewsResult?;
    setState(() {
      _pendingReviewStoreIds
        ..clear()
        ..addAll(pending.map((e) => e.storeId));
      for (final review in mine?.reviews ?? const <UserReview>[]) {
        if (review.rating > 0) {
          _reviewedStoreIds.add(review.storeId);
          _localRatings.putIfAbsent(review.storeId, () => review.rating);
        }
      }
      _pendingReviewsLoaded = true;
    });
  }

  bool _canRateBooking(AppointmentEntity appointment) {
    if (_reviewedStoreIds.contains(appointment.storeId) ||
        (_localRatings[appointment.storeId] ?? appointment.userRating) > 0) {
      return false;
    }
    if (_pendingReviewsLoaded) {
      return _pendingReviewStoreIds.contains(appointment.storeId);
    }
    return true;
  }

  Future<void> _openRateReviewDialog(
    AppointmentEntity appointment, {
    int initialRating = 0,
  }) async {
    final submittedRating =
        await Navigator.of(context, rootNavigator: true).push<int?>(
      MaterialPageRoute<int?>(
        builder: (_) => RateVisitPage(
          args: RateVisitArgs.fromAppointment(
            appointment,
            initialRating: initialRating,
          ),
        ),
      ),
    );

    if (!mounted || submittedRating == null) return;
    setState(() {
      _reviewedStoreIds.add(appointment.storeId);
      _pendingReviewStoreIds.remove(appointment.storeId);
      _localRatings[appointment.storeId] = submittedRating.toDouble();
    });
    await LocalStorageService.dismissPendingReviewAppointment(appointment.id);
    if (!mounted) return;
    CustomToast.showSuccess(context, 'Thanks for your review!');
  }

  Future<void> _openMapsDirections(AppointmentEntity appointment) async {
    final lat = double.tryParse(appointment.latitude);
    final lng = double.tryParse(appointment.longitude);
    final hasCoords = lat != null && lng != null && lat != 0 && lng != 0;
    // In-app route; the Maps search is only for a salon without a map pin.
    if (hasCoords) {
      await SalonRoutePage.open(
        context,
        salonName: appointment.salonName,
        salonLat: lat,
        salonLng: lng,
        address: appointment.shortAddress,
        phone: appointment.storePhone,
      );
      return;
    }
    final uri = hasCoords
        ? Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
          )
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${appointment.salonName} ${appointment.shortAddress}'.trim())}',
          );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _callSalon(AppointmentEntity appointment) async {
    final phone = appointment.storePhone?.trim() ?? '';
    if (phone.isEmpty) {
      CustomToast.showInfo(context, 'Salon phone number is not available');
      return;
    }
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  // Detail and reschedule screens are full-screen (Figma 23 / 29): open them on the
  // root navigator so the bottom nav bar does not stay on screen.
  void _openDetails(AppointmentEntity appointment) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => BookingDetailsPage(
          appointment: appointment,
          onChanged: () =>
              _appointmentsBloc.add(const LoadAppointmentsEvent()),
        ),
      ),
    );
  }

  void _openReschedule(AppointmentEntity appointment) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => RescheduleBookingPage(appointment: appointment),
      ),
    );
  }

  void _bookAgain(AppointmentEntity appointment) {
    GoRouter.of(context).push(
      RouteNames.salonDetails,
      extra: {
        'salonId': appointment.storeId.toString(),
        'salonName': appointment.salonName,
      },
    );
  }

  void _showZenoPayInfo() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pay at the salon with Zeno Pay',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'Scan the salon\'s Zeno Pay QR when you pay after your visit and '
              'get 2x cashback up to ₹100. Terms and conditions apply.',
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  PageController _ensureUpcomingController(int itemCount) {
    final targetFraction = itemCount > 1 ? 0.90 : 1.0;
    if (_upcomingPageController == null ||
        _upcomingPageController!.viewportFraction != targetFraction) {
      TabEvents.taps.removeListener(_onTabTapped);
    WidgetsBinding.instance.removeObserver(this);
    _upcomingPageController?.dispose();
      _upcomingPageController = PageController(viewportFraction: targetFraction);
      _upcomingPageIndex = 0;
    }
    return _upcomingPageController!;
  }

  @override
  void dispose() {
    TabEvents.taps.removeListener(_onTabTapped);
    WidgetsBinding.instance.removeObserver(this);
    _upcomingPageController?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LoginRequiredWidget(
      title: 'Login to View Bookings',
      message: 'Please login to view and manage your salon bookings.',
      showBrowseAsGuest: false,
      onLoginSuccess: () {
        _appointmentsBloc.add(const LoadAppointmentsEvent());
        _loadPendingReviews();
      },
      child: BlocProvider<AppointmentsBloc>.value(
        value: _appointmentsBloc,
        child: _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : const Color(0xFFF3F4F6);
    final headerBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB);
    final titleColor =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF262A30);
    final mutedColor =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    return Scaffold(
      backgroundColor: bgColor,
      body: BlocBuilder<AppointmentsBloc, AppointmentsState>(
        builder: (context, state) {
          final upcomingCount = state.upcoming.length;
          return Column(
            children: [
              // Sticky white header + underline TabBar
              Container(
                color: headerBg,
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                        child: Text(
                          'My bookings',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                      ),
                      TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        labelPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        indicatorColor: titleColor,
                        indicatorWeight: 2.2,
                        indicatorSize: TabBarIndicatorSize.label,
                        dividerColor: borderColor,
                        labelColor: titleColor,
                        unselectedLabelColor: mutedColor,
                        labelStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                        tabs: [
                          Tab(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Upcoming'),
                                if (upcomingCount > 0 &&
                                    _tabController.index == 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: titleColor,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$upcomingCount',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isDarkMode
                                            ? Colors.black
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Tab(text: 'Past'),
                          const Tab(text: 'Cancelled'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              if (state.isOffline && !state.isLoading)
                Container(
                  key: const Key('bookings_offline_banner'),
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: const Color(0xFFFFF4E5),
                  child: Text(
                    "You're offline · showing your bookings and PINs saved "
                    '${state.offlineSavedAt == null ? 'earlier' : 'at ${DateFormat('h:mm a, d MMM').format(state.offlineSavedAt!)}'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              Expanded(
                child: state.isLoading
                    ? BookingsShimmer.bookingListShimmer(context)
                    : state.errorMessage != null
                        ? _ErrorRetryView(
                            message: state.errorMessage!,
                            mutedColor: mutedColor,
                            onRetry: () {
                              _appointmentsBloc
                                  .add(const LoadAppointmentsEvent());
                              _loadPendingReviews();
                            },
                          )
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              ValueListenableBuilder<
                                  List<PendingPaymentBooking>>(
                                valueListenable: PendingPaymentStore.items,
                                builder: (context, pending, _) {
                                  final list = _buildUpcomingTab(
                                    state.upcoming,
                                    isDarkMode,
                                    titleColor,
                                    mutedColor,
                                  );
                                  if (pending.isEmpty) return list;
                                  return Column(
                                    children: [
                                      for (final p in pending)
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              16, 12, 16, 0),
                                          child: PendingPaymentCard(
                                            booking: p,
                                            onCheckStatus: _refresh,
                                          ),
                                        ),
                                      Expanded(child: list),
                                    ],
                                  );
                                },
                              ),
                              _buildPastTab(
                                state.completed,
                                titleColor,
                                mutedColor,
                              ),
                              _buildCancelledTab(
                                state.cancelled,
                                isDarkMode,
                                borderColor,
                                mutedColor,
                              ),
                            ],
                          ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUpcomingTab(
    List<AppointmentEntity> upcoming,
    bool isDarkMode,
    Color titleColor,
    Color mutedColor,
  ) {
    if (upcoming.isEmpty) {
      // Figma 37: the empty state plus a few salons to book from.
      final popular = context
          .select<HomeBloc, List<SalonEntity>>((b) => b.state.recommendedSalons)
          .take(3)
          .toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          _EmptyBookingsView(
            label: 'No upcoming bookings',
            subtitle: 'Your next glow-up is just a few taps away.',
            mutedColor: mutedColor,
            actionLabel: 'Find salons',
            onExplore: () => GoRouter.of(context).go(RouteNames.home),
          ),
          if (popular.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Popular near you',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
            const SizedBox(height: 12),
            for (final salon in popular)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: HomeSalonCard(
                  salon: salon,
                  onTap: () => GoRouter.of(context).push(
                    RouteNames.salonDetails,
                    extra: {
                      'salonId': salon.id,
                      'salonName': salon.salonName,
                    },
                  ),
                ),
              ),
          ],
        ],
      );
    }

    final locationProvider = context.read<LocationProvider>();
    final controller = _ensureUpcomingController(upcoming.length);

    return RefreshIndicator(
      onRefresh: () async {
        _appointmentsBloc.add(const LoadAppointmentsEvent());
      },
      child: ListView(
        padding: const EdgeInsets.only(top: 14, bottom: 24),
        children: [
          ZenoPayBanner(onKnowMore: _showZenoPayInfo),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  '${upcoming.length} upcoming',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: mutedColor,
                  ),
                ),
                const Spacer(),
                if (upcoming.length > 1)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      upcoming.length,
                      (index) {
                        final active = index == _upcomingPageIndex;
                        return Container(
                          width: active ? 16 : 6,
                          height: 6,
                          margin: const EdgeInsets.only(left: 4),
                          decoration: BoxDecoration(
                            color: active
                                ? titleColor
                                : (isDarkMode
                                    ? AppColors.borderDark
                                    : const Color(0xFFD1D5DB)),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 510,
            child: PageView.builder(
              controller: controller,
              padEnds: upcoming.length == 1,
              itemCount: upcoming.length,
              onPageChanged: (idx) {
                setState(() => _upcomingPageIndex = idx);
              },
              itemBuilder: (context, index) {
                final appointment = upcoming[index];
                final rightMargin =
                    index == upcoming.length - 1 ? 16.0 : 10.0;
                final leftMargin = index == 0 ? 16.0 : 2.0;
                return Padding(
                  padding: EdgeInsets.only(left: leftMargin, right: rightMargin),
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: UpcomingBookingCard(
                      appointment: appointment,
                      userLat: locationProvider.latitude,
                      userLng: locationProvider.longitude,
                      onGetDirections: () => _openMapsDirections(appointment),
                      onCallSalon: () => _callSalon(appointment),
                      onReschedule: () => _openReschedule(appointment),
                      onViewDetails: () => _openDetails(appointment),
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

  Widget _buildPastTab(
    List<AppointmentEntity> completed,
    Color titleColor,
    Color mutedColor,
  ) {
    if (completed.isEmpty) {
      return _EmptyBookingsView(
        label: 'No past bookings yet',
        subtitle: 'Your completed salon visits will appear here.',
        mutedColor: mutedColor,
      );
    }

    // Group chronologically by month-year header cleanly
    final grouped = <String, List<AppointmentEntity>>{};
    for (final a in completed) {
      final header = BookingFormatters.monthYearUpper(a.bookingDate);
      grouped.putIfAbsent(header, () => []).add(a);
    }

    return RefreshIndicator(
      onRefresh: () async {
        _appointmentsBloc.add(const LoadAppointmentsEvent());
        await _loadPendingReviews();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: grouped.entries.expand((entry) {
          return [
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 4),
              child: Text(
                entry.key,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: mutedColor,
                ),
              ),
            ),
            ...entry.value.map(
              (appointment) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PastBookingCard(
                  appointment: appointment,
                  overrideUserRating: _localRatings[appointment.storeId],
                  canRate: _canRateBooking(appointment),
                  onRate: (stars) => _openRateReviewDialog(
                    appointment,
                    initialRating: stars,
                  ),
                  onBookAgain: () => _bookAgain(appointment),
                  onTapCard: () => _openDetails(appointment),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ];
        }).toList(),
      ),
    );
  }

  Widget _buildCancelledTab(
    List<AppointmentEntity> cancelled,
    bool isDarkMode,
    Color borderColor,
    Color mutedColor,
  ) {
    if (cancelled.isEmpty) {
      return _EmptyBookingsView(
        label: 'No cancelled bookings',
        subtitle: 'Cancelled bookings and refund updates appear here.',
        mutedColor: mutedColor,
      );
    }

    final policyBg = isDarkMode ? AppColors.surfaceDark : Colors.white;

    return RefreshIndicator(
      onRefresh: () async {
        _appointmentsBloc.add(const LoadAppointmentsEvent());
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ...cancelled.map(
            (appointment) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CancelledBookingCard(
                appointment: appointment,
                onViewDetails: () => _openDetails(appointment),
                onBookAgain: () => _bookAgain(appointment),
              ),
            ),
          ),
          // The salon-cancelled refund + credit promise is not backed by the current
          // partner app flow yet.
          if (FeatureFlags.partnerV2Ready)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: policyBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              'Salon cancelled on you? You get a full refund and ₹100 GloUp credit as an apology.',
              style: TextStyle(fontSize: 12, height: 1.4, color: mutedColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBookingsView extends StatelessWidget {
  final String label;
  final String subtitle;
  final Color mutedColor;
  final VoidCallback? onExplore;
  final String actionLabel;

  const _EmptyBookingsView({
    required this.label,
    required this.subtitle,
    required this.mutedColor,
    this.onExplore,
    this.actionLabel = 'Explore salons',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 56,
              color: mutedColor.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 14),
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: mutedColor),
            ),
            if (onExplore != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onExplore,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF262A30),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorRetryView extends StatelessWidget {
  final String message;
  final Color mutedColor;
  final VoidCallback onRetry;

  const _ErrorRetryView({
    required this.message,
    required this.mutedColor,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 52, color: mutedColor),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: mutedColor),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
