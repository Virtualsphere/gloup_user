import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:tressy/core/router/salon_links.dart';
import 'package:tressy/features/home/presentation/widgets/home_upcoming_booking_banner.dart';
import 'package:tressy/features/home/presentation/widgets/no_salons_nearby_view.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/core/router/tab_events.dart';
import 'package:tressy/shared/widgets/voice_search_sheet.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:provider/provider.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/lifecycle/session_lifecycle_manager.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/services/user_location_sync_service.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/home/presentation/bloc/home_bloc.dart';
import 'package:tressy/features/home/presentation/bloc/home_event.dart';
import 'package:tressy/features/home/presentation/bloc/home_state.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/category/presentation/bloc/category_event.dart';
import 'package:tressy/features/category/presentation/bloc/category_state.dart';
import 'package:tressy/features/home/data/datasources/service_discovery_datasource.dart';
import 'package:tressy/features/home/data/models/service_category_model.dart';
import 'package:tressy/features/home/presentation/widgets/home_category_grid.dart';
import 'package:tressy/features/home/presentation/widgets/home_hero_banner.dart';
import 'package:tressy/features/home/presentation/widgets/popular_services_rail.dart';
import 'package:tressy/features/home/data/home_gender_store.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';
import 'package:tressy/features/home/domain/entities/home_gender.dart';
import 'package:tressy/features/home/data/datasources/welcome_offer_datasource.dart';
import 'package:tressy/features/home/presentation/widgets/filters_sheet.dart';
import 'package:tressy/features/home/presentation/widgets/welcome_offer_dialog.dart';
import 'package:tressy/features/home/presentation/widgets/home_salon_card.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';
import 'package:tressy/features/home/presentation/widgets/home_sort_sheet.dart';
import 'package:tressy/features/home/presentation/widgets/salon_list_header.dart';
import 'package:tressy/features/home/presentation/widgets/home_header.dart';
import 'package:tressy/features/home/presentation/widgets/home_shimmers.dart';
import 'package:tressy/features/home/presentation/widgets/home_profile_avatar.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/features/location/presentation/pages/location_page.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/core/services/firebase_notification_service.dart';
import 'package:tressy/shared/widgets/notification_permission_sheet.dart';
import 'package:tressy/shared/widgets/location_required_dialog.dart';
import 'package:tressy/shared/widgets/location_permission_dialog.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/post_booking_sheet.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/features/home/presentation/widgets/home_rate_prompt_banner.dart';
import 'package:tressy/features/my_reviews/rate_visit_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  /// GPS-off soft prompt (Figma 38 / GPS sheet) is shown at most once per app session.
  static bool _gpsPromptShownThisSession = false;

  /// Screen 39 ("Allow location in Settings") shown automatically once per session when blocked.
  static bool _blockedPromptShownThisSession = false;

  /// Location permission is permanently denied (Figma 39 banner).
  bool _locationBlocked = false;
  bool _locationRequestInFlight = false;

  /// Re-check location when the user returns from device settings.
  bool _recheckLocationOnResume = false;

  List<ServiceCategoryModel> _popularServiceItems = const [];
  bool _popularServicesLoading = true;
  final ScrollController _scrollController = ScrollController();
  HomeGender _gender = HomeGenderStore.load();
  FilterState _filters = FilterState.empty;
  bool _isLoadingLocation = true;
  bool _profileRequested = false;
  bool _homeDataRequested = false;
  bool _pendingReviewChecked = false;
  PendingReview? _pendingRateVisit;
  final Set<int> _dismissedBookingBanners = {};
  LocationProvider? _locationProvider;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<dynamic>? _appointmentsSub;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _watchConnectivity();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    TabEvents.taps.addListener(_onTabTapped);
    SalonLinks.pending.addListener(_openLinkedSalon);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openLinkedSalon());
    _loadPopularServices();
    _loadCategoriesIfNeeded();
    _getCurrentLocation().whenComplete(() async {
      await _maybeAskNotificationPermission();
      await _maybeShowWelcomeOffer();
    });
    _checkPendingReviews();
    if (sl.isRegistered<AppointmentsBloc>()) {
      _appointmentsSub = sl<AppointmentsBloc>().stream.listen((_) {
        if (mounted) setState(() {});
      });
      if (LocalStorageService.isLoggedIn) {
        sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
      }
    }
    SessionLifecycleManager.instance.sessionEpoch
        .addListener(_onSessionEpochChanged);
    PostBookingStore.pending.addListener(_onPostBookingPending);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _onPostBookingPending());
  }

  void _onSessionEpochChanged() {
    if (!mounted) return;
    _profileRequested = false;
    _pendingReviewChecked = false;
    if (!LocalStorageService.isLoggedIn) {
      if (_pendingRateVisit != null) {
        setState(() => _pendingRateVisit = null);
      }
      return;
    }
    _requestProfileIfNeeded();
    _checkPendingReviews();
  }

  void _onPostBookingPending() {
    if (!mounted) return;
    if (PostBookingStore.pending.value == null) return;
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final banner = PostBookingStore.consumeIfPending();
      if (banner == null) return;
      showPostBookingBottomSheet(
        context,
        data: banner,
        onViewBooking: () {
          sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
          GoRouter.of(context).go(RouteNames.bookings);
        },
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<LocationProvider>();
    if (_locationProvider != provider) {
      _locationProvider?.removeListener(_onLocationToastChanged);
      _locationProvider = provider;
      provider.addListener(_onLocationToastChanged);
    }
    _requestProfileIfNeeded();
    _requestHomeDataIfNeeded();
  }

  void _requestHomeDataIfNeeded() {
    final bloc = context.read<HomeBloc>();
    final state = bloc.state;

    final hasData = state.carouselBanners.isNotEmpty ||
        state.popularServices.isNotEmpty ||
        state.topSalons.isNotEmpty ||
        state.recommendedSalons.isNotEmpty;

    if (_homeDataRequested && (hasData || state.isAnyLoading)) return;

    _homeDataRequested = true;
    final locationProvider = context.read<LocationProvider>();
    bloc.add(LoadAllHomeDataEvent(
      latitude: locationProvider.latitude,
      longitude: locationProvider.longitude,
      gender: _gender.apiValue,
      filters: _listFilters,
    ));
  }

  HomeBloc get _homeBloc => context.read<HomeBloc>();

  /// List filters as query params. A gender picked in the Filters sheet
  /// overrides the header tabs for the salon list.
  Map<String, dynamic> get _listFilters => _filters.toRequest();

  Future<void> _openFilters() async {
    final picked = await FiltersSheet.show(
      context,
      initial: _filters,
      countFor: _countSalons,
      serviceOptions: FiltersSheet.optionsFromCategories(
        context.read<CategoryBloc>().state.categories,
      ),
    );
    if (picked != null) _onFiltersChanged(picked);
  }

  /// Live "Show N salons" count for a draft filter (one-item page).
  Future<int?> _countSalons(FilterState draft) async {
    final location = context.read<LocationProvider>();
    final result = await sl<GetSalonsUseCase>().callPage(GetSalonsParams(
      latitude: location.latitude,
      longitude: location.longitude,
      limit: 1,
      page: 1,
      gender: _gender.apiValue,
      filters: draft.toRequest(),
    ));
    return result.fold((_) => null, (page) => page.totalRecords);
  }

  void _reloadSalonList() {
    final location = context.read<LocationProvider>();
    _homeBloc.add(LoadRecommendedSalonsEvent(
      latitude: location.latitude,
      longitude: location.longitude,
      limit: 10,
      page: 1,
      gender: _gender.apiValue,
      filters: _listFilters,
    ));
  }

  void _onFiltersChanged(FilterState next) {
    if (next == _filters) return;
    setState(() => _filters = next);
    _reloadSalonList();
  }

  Future<void> _openSort() async {
    final picked = await HomeSortSheet.show(context, _filters.sort);
    if (picked != null) _onFiltersChanged(_filters.copyWith(sort: picked));
  }

  /// Shows "You're offline" and reloads the page when the internet is back.
  void _watchConnectivity() {
    void apply(List<ConnectivityResult> results) {
      final offline = results.every((r) => r == ConnectivityResult.none);
      if (!mounted || offline == _offline) return;
      final wasOffline = _offline;
      setState(() => _offline = offline);
      if (wasOffline && !offline) unawaited(_refresh());
    }

    Connectivity().checkConnectivity().then(apply).catchError((_) {});
    _connectivitySub = Connectivity().onConnectivityChanged.listen(apply);
  }

  Future<void> _refresh() async {
    final location = context.read<LocationProvider>();
    _homeBloc.add(LoadAllHomeDataEvent(
      latitude: location.latitude,
      longitude: location.longitude,
      gender: _gender.apiValue,
      filters: _listFilters,
    ));
    unawaited(_loadPopularServices());
    // Wait for the list to settle so the spinner matches the reload.
    await _homeBloc.stream
        .firstWhere((s) => !s.isAnyLoading)
        .timeout(const Duration(seconds: 10), onTimeout: () => _homeBloc.state);
  }

  /// Both genders map to a `sex` the top-categories API understands.
  String get _servicesSex =>
      _gender.tab == HomeGenderTab.female ? 'female' : 'male';

  void _loadCategoriesIfNeeded() {
    final bloc = context.read<CategoryBloc>();
    if (bloc.state.categories.isEmpty &&
        bloc.state.status != CategoryStatus.loading) {
      bloc.add(const LoadCategoriesEvent());
    }
  }

  Future<void> _loadPopularServices() async {
    final sex = _servicesSex;
    setState(() => _popularServicesLoading = true);
    try {
      final items =
          await sl<ServiceDiscoveryDataSource>().getTopCategories(sex: sex);
      // Ignore a stale response if the gender changed while loading.
      if (!mounted || sex != _servicesSex) return;
      setState(() => _popularServiceItems = items);
    } catch (e) {
      // Keep what is already on screen (e.g. an offline pull-to-refresh).
      debugPrint('Error fetching popular services: $e');
    } finally {
      if (mounted && sex == _servicesSex) {
        setState(() => _popularServicesLoading = false);
      }
    }
  }

  void _openPopularServiceCategory({ServiceCategoryModel? service}) {
    GoRouter.of(context).push(
      RouteNames.category,
      extra: service == null
          ? const {
              'categoryName': 'All',
              'categoryIndex': 0,
              'categoryId': 'all',
            }
          : {
              'categoryName': service.name,
              'categoryId': service.id,
            },
    );
  }

  void _requestProfileIfNeeded() {
    if (!LocalStorageService.isLoggedIn) {
      _profileRequested = false;
      return;
    }

    final profileState = context.read<ProfileBloc>().state;
    final shouldFetch = profileState is ProfileInitial ||
        profileState is ProfileLoggedOut ||
        profileState is ProfileFailure;

    if (_profileRequested && !shouldFetch) return;

    _profileRequested = true;
    context.read<ProfileBloc>().add(const GetProfileEvent());
  }

  Future<void> _checkPendingReviews() async {
    if (_pendingReviewChecked) return;
    if (!LocalStorageService.isLoggedIn) return;
    _pendingReviewChecked = true;

    // Small delay so the home page renders first
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    final pending = await ReviewService.fetchPendingReviews();
    if (pending.isEmpty || !mounted) return;

    // Skip appointments the user already dismissed with "Not Now"
    final dismissed =
        LocalStorageService.getDismissedPendingReviewAppointmentIds();
    PendingReview? item;
    for (final p in pending) {
      if (!dismissed.contains(p.appointmentId)) {
        item = p;
        break;
      }
    }
    if (item == null || !mounted) return;

    setState(() => _pendingRateVisit = item);
  }

  Future<void> _dismissRateVisitPrompt() async {
    final current = _pendingRateVisit;
    if (current == null) return;
    setState(() => _pendingRateVisit = null);
    await LocalStorageService.dismissPendingReviewAppointment(
      current.appointmentId,
    );
  }

  Future<void> _openRateVisitFlow() async {
    final current = _pendingRateVisit;
    if (current == null || !mounted) return;
    final submittedRating =
        await Navigator.of(context, rootNavigator: true).push<int?>(
      MaterialPageRoute<int?>(
        builder: (_) => RateVisitPage(
          args: RateVisitArgs.fromPendingReview(current),
        ),
      ),
    );
    if (!mounted) return;

    setState(() => _pendingRateVisit = null);
    await LocalStorageService.dismissPendingReviewAppointment(
      current.appointmentId,
    );
    if (!mounted) return;
    if (submittedRating != null) {
      CustomToast.showSuccess(context, 'Thanks for your review!');
    }
  }

  void _onLocationToastChanged() {
    if (!mounted) return;
    final provider = _locationProvider;
    if (provider == null ||
        !provider.locationJustUpdated ||
        provider.lastUpdateMessage == null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      CustomToast.showInfo(context, provider.lastUpdateMessage!);
      provider.clearUpdateFlag();
    });
  }

  Future<void> _setChennaiDefault() async {
    final locationProvider = context.read<LocationProvider>();
    await locationProvider.updateLocation(
      latitude: 13.0827,
      longitude: 80.2707,
      city: 'Chennai',
      area: '',
      silent: true,
    );
    setState(() => _isLoadingLocation = false);
  }

  /// Opens the location picker and applies the picked location, if any.
  /// [askForGps] is false when the user just chose "Enter area manually": the
  /// page opens straight to search and does not ask for location access.
  Future<void> _openLocationPicker({bool askForGps = true}) async {
    final locationProvider = context.read<LocationProvider>();
    // Root navigator: Select a location covers the bottom menu (Figma 21b).
    final result = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (context) => LocationPage(autoFetchCurrentLocation: askForGps),
      ),
    );

    // Update location if user selected one
    if (result != null && result is Map<String, dynamic>) {
      final pickedLat = (result['latitude'] as num).toDouble();
      final pickedLng = (result['longitude'] as num).toDouble();
      await locationProvider.updateLocation(
        latitude: pickedLat,
        longitude: pickedLng,
        city: result['city']?.toString(),
        area: result['area']?.toString(),
        isManual: result['isManual'] != false,
      );
      unawaited(
        UserLocationSyncService.instance.reportManual(
          lat: pickedLat,
          lng: pickedLng,
        ),
      );

      if (!mounted) return;

      // Reload home data with new location
      _homeBloc.add(LoadAllHomeDataEvent(
        latitude: locationProvider.latitude,
        longitude: locationProvider.longitude,
        gender: _gender.apiValue,
        filters: _listFilters,
      ));
    }
  }

  /// Key of the salon list header, so "Book a salon" can scroll to it.
  final GlobalKey _salonListKey = GlobalKey();

  static const String _welcomeShownStorageKey = 'welcome_offer_shown';

  /// Welcome gift pop-up (Figma 4-2): signed-in users only, once per offer
  /// window, and never an expired offer.
  Future<void> _maybeShowWelcomeOffer() async {
    if (!mounted || !LocalStorageService.isLoggedIn) return;

    final offer = await sl<WelcomeOfferDataSource>().fetch();
    if (!mounted || offer == null) return;
    if (offer.isExpired(DateTime.now())) return;
    if (LocalStorageService.getString(_welcomeShownStorageKey) ==
        offer.shownKey) {
      return;
    }

    // Record first so a crash or force-quit cannot make it nag.
    await LocalStorageService.setString(
        _welcomeShownStorageKey, offer.shownKey);
    if (!mounted) return;

    await WelcomeOfferDialog.show(
      context,
      offer: offer,
      onBookSalon: _scrollToSalonList,
      onTerms: () => context.pushNamed(RouteNames.termsConditions),
    );
  }

  void _scrollToSalonList() {
    final target = _salonListKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  /// Shows the notification soft prompt once, after the location flow.
  Future<void> _maybeAskNotificationPermission() async {
    if (!mounted) return;
    if (!await FirebaseNotificationService.shouldShowPermissionPrompt()) {
      return;
    }
    if (!mounted) return;
    final allowed = await NotificationPermissionSheet.show(context);
    await FirebaseNotificationService.markPermissionPromptShown();
    if (allowed) {
      await FirebaseNotificationService.markPermissionAllowed();
      await FirebaseNotificationService.requestPermission();
    }
  }

  Future<void> _openLocationSettingsSafe() async {
    _recheckLocationOnResume = true;
    var opened = false;
    try {
      opened = await Geolocator.openLocationSettings();
    } catch (_) {}
    if (!opened) {
      try {
        opened = await Geolocator.openAppSettings();
      } catch (_) {}
    }
    if (!opened) {
      try {
        await ph.openAppSettings();
      } catch (_) {}
    }
  }

  Future<bool> _isLocationPermanentlyDenied() async {
    try {
      return await ph.Permission.locationWhenInUse.isPermanentlyDenied;
    } catch (_) {
      return false;
    }
  }

  Future<void> _getCurrentLocation({bool forceGps = false}) async {
    // The system permission dialog pauses and resumes the app. Without this
    // guard every resume started another request, so a blocked location asked
    // again and again.
    if (_locationRequestInFlight) return;
    _locationRequestInFlight = true;
    try {
      await _fetchCurrentLocation(forceGps: forceGps);
    } finally {
      _locationRequestInFlight = false;
    }
  }

  Future<void> _fetchCurrentLocation({bool forceGps = false}) async {
    final locationProvider = context.read<LocationProvider>();
    if (!forceGps &&
        locationProvider.isManualSelection &&
        LocalStorageService.getDouble('user_latitude') != null) {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      }
      return;
    }

    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _isLoadingLocation = false;
        });
        debugPrint('Location services are disabled');
        if (!_gpsPromptShownThisSession && mounted) {
          _gpsPromptShownThisSession = true;
          final openSettings = await LocationRequiredDialog.show(
            context,
            type: LocationRequiredDialogType.serviceDisabled,
          );
          if (openSettings == true) {
            await _openLocationSettingsSafe();
          }
        }
        return;
      }

      // Check location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      var systemDialogSuppressed = false;
      if (permission == LocationPermission.denied) {
        // Show pre-permission dialog once per install
        final dialogShown =
            LocalStorageService.getBool('location_permission_dialog_shown') ??
                false;
        if (!dialogShown) {
          bool userAllowed = false;
          bool enterManually = false;
          if (!mounted) return;
          await LocationPermissionDialog.show(
            context,
            onAllow: () => userAllowed = true,
            onDeny: () => userAllowed = false,
            onEnterManually: () => enterManually = true,
          );
          await LocalStorageService.setBool(
              'location_permission_dialog_shown', true);
          if (!userAllowed) {
            await _setChennaiDefault();
            if (enterManually && mounted) {
              await _openLocationPicker(askForGps: false);
            }
            return;
          }
        }

        final sw = Stopwatch()..start();
        permission = await Geolocator.requestPermission();
        sw.stop();
        if (permission == LocationPermission.denied &&
            sw.elapsedMilliseconds < 250) {
          systemDialogSuppressed = await _isLocationPermanentlyDenied();
        }
        if (permission == LocationPermission.denied &&
            !systemDialogSuppressed) {
          await _setChennaiDefault();
          debugPrint('Location permission denied');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever ||
          systemDialogSuppressed ||
          (permission == LocationPermission.denied &&
              await _isLocationPermanentlyDenied())) {
        // Keep a location the user picked manually; otherwise fall back.
        if (LocalStorageService.getDouble('user_latitude') == null) {
          await _setChennaiDefault();
        } else {
          setState(() => _isLoadingLocation = false);
        }
        if (mounted) {
          setState(() => _locationBlocked = true);
          if (!_blockedPromptShownThisSession) {
            _blockedPromptShownThisSession = true;
            await _fixBlockedLocation();
          }
        }
        debugPrint('Location permission denied forever');
        return;
      }

      if (_locationBlocked && mounted) {
        setState(() => _locationBlocked = false);
      }

      // Get current position. High accuracy can take minutes (or never answer)
      // indoors, which left Home on the Chennai default until the user tapped
      // "Use my location": ask for a balanced fix with a time limit and fall
      // back to the last known position.
      Position position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown == null) rethrow;
        position = lastKnown;
      }

      debugPrint('Got position: ${position.latitude}, ${position.longitude}');

      // Get address from coordinates using reverse geocoding
      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        debugPrint('Placemarks count: ${placemarks.length}');

        if (placemarks.isNotEmpty) {
          Placemark place = placemarks[0];
          debugPrint('Locality: ${place.locality}');
          debugPrint('SubLocality: ${place.subLocality}');
          debugPrint('AdministrativeArea: ${place.administrativeArea}');

          final city =
              place.locality ?? place.administrativeArea ?? 'Unknown City';
          final area =
              place.subLocality ?? place.thoroughfare ?? 'Unknown Area';

          // Update LocationProvider - this will save to SharedPreferences and notify all listeners
          // Silent update (no toast) for GPS location
          await locationProvider.updateLocation(
            latitude: position.latitude,
            longitude: position.longitude,
            city: city,
            area: area,
            silent: true, // Don't show toast for GPS updates
          );
        } else {
          await locationProvider.updateLocation(
            latitude: position.latitude,
            longitude: position.longitude,
            city: '',
            area: 'Current location',
            silent: true,
          );
        }
      } catch (e) {
        debugPrint('Error getting address: $e');
        // No address (geocoder offline or missing): the position is still right,
        // so use it. Keeping the old coordinates left Home on Chennai.
        await locationProvider.updateLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          city: '',
          area: 'Current location',
          silent: true,
        );
      }

      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      }

      // Reload home data with new coordinates
      _homeBloc.add(LoadAllHomeDataEvent(
        latitude: locationProvider.latitude,
        longitude: locationProvider.longitude,
        gender: _gender.apiValue,
        filters: _listFilters,
      ));
    } catch (e) {
      debugPrint('Error getting location: $e');
      setState(() {
        _isLoadingLocation = false;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_recheckLocationOnResume) {
      _recheckLocationOnResume = false;
      _getCurrentLocation();
    } else if (_locationBlocked) {
      _retryIfPermissionGranted();
    }
  }

  /// Blocked location is only re-tried once the user has actually granted it
  /// (for example from the system settings); it never asks again by itself.
  Future<void> _retryIfPermissionGranted() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        await _getCurrentLocation();
      }
    } catch (_) {}
  }

  Future<void> _fixBlockedLocation() async {
    final area = context.read<LocationProvider>().area;
    final city = context.read<LocationProvider>().city;
    final place = area.isNotEmpty ? area : city;
    final openSettings = await LocationRequiredDialog.show(
      context,
      type: LocationRequiredDialogType.permissionDeniedForever,
      cancelLabel: place.isNotEmpty ? 'Keep using $place' : null,
    );
    if (openSettings == true) {
      _recheckLocationOnResume = true;
      var opened = false;
      try {
        opened = await Geolocator.openAppSettings();
      } catch (_) {}
      if (!opened) {
        try {
          await ph.openAppSettings();
        } catch (_) {}
      }
    }
  }

  /// "Location access is blocked" banner (Figma 39).
  Widget _buildLocationBlockedBanner(bool isDarkMode) {
    final provider = context.watch<LocationProvider>();
    final place = provider.area.isNotEmpty ? provider.area : provider.city;
    const amber = Color(0xFFB45309);

    return Padding(
      padding: EdgeInsets.only(top: AppSizes.spaceM),
      child: Material(
        color:
            const Color(0xFFF59E0B).withValues(alpha: isDarkMode ? 0.18 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusM),
          side: BorderSide(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSizes.radiusM),
          onTap: _fixBlockedLocation,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSizes.paddingM,
              vertical: AppSizes.paddingS + 2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Location access is blocked',
                        style: context.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? const Color(0xFFFCD34D) : amber,
                        ),
                      ),
                      if (place.isNotEmpty)
                        Text(
                          'Distances are estimated from $place',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: isDarkMode
                                ? AppColors.textSecondaryDark
                                : amber.withValues(alpha: 0.85),
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  'Fix',
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDarkMode ? const Color(0xFFFCD34D) : amber,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onGenderChanged(HomeGender gender) {
    if (gender == _gender) return;
    final locationProvider = context.read<LocationProvider>();

    setState(() {
      _gender = gender;
    });
    HomeGenderStore.save(gender);
    _loadPopularServices();

    final genderParam = gender.apiValue;

    // Reload popular services with new gender filter
    _homeBloc.add(LoadPopularServicesEvent(
      latitude: locationProvider.latitude,
      longitude: locationProvider.longitude,
      limit: 10, // Set limit to 10 for home screen
      gender: genderParam,
    ));

    // Reload top salons with new gender filter
    _homeBloc.add(LoadTopSalonsEvent(
      latitude: locationProvider.latitude,
      longitude: locationProvider.longitude,
      limit: 10, // Set limit to 10 for home screen
      gender: genderParam,
    ));

    // Also reload recommended salons with new gender filter
    _homeBloc.add(LoadRecommendedSalonsEvent(
      latitude: locationProvider.latitude,
      longitude: locationProvider.longitude,
      limit: 10,
      page: 1, // Reset to page 1 when filter changes
      gender: genderParam,
      isLoadMore: false, // This is a fresh load, not load more
      filters: _listFilters,
    ));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SessionLifecycleManager.instance.sessionEpoch
        .removeListener(_onSessionEpochChanged);
    PostBookingStore.pending.removeListener(_onPostBookingPending);
    _locationProvider?.removeListener(_onLocationToastChanged);
    TabEvents.taps.removeListener(_onTabTapped);
    SalonLinks.pending.removeListener(_openLinkedSalon);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _connectivitySub?.cancel();
    _appointmentsSub?.cancel();
    super.dispose();
  }

  /// The next booking worth a countdown card (within 24 hours, not dismissed).
  AppointmentEntity? get _bannerBooking {
    if (!LocalStorageService.isLoggedIn || !sl.isRegistered<AppointmentsBloc>()) {
      return null;
    }
    final upcoming = sl<AppointmentsBloc>().state.upcoming;
    AppointmentEntity? best;
    DateTime? bestStart;
    for (final a in upcoming) {
      if (_dismissedBookingBanners.contains(a.id)) continue;
      if (HomeUpcomingBookingBanner.timeLeft(a) == null) continue;
      final start = BookingFormatters.appointmentStart(a);
      if (start == null) continue;
      if (bestStart == null || start.isBefore(bestStart)) {
        best = a;
        bestStart = start;
      }
    }
    return best;
  }

  /// No salons at this location: nearby areas that have salons, Change
  /// location and Notify me (Figma 34).
  Widget _buildNoSalonsNearby(BuildContext context) {
    final loc = context.read<LocationProvider>();
    return NoSalonsNearbyView(
      area: loc.area,
      city: loc.city,
      latitude: loc.latitude,
      longitude: loc.longitude,
      onChangeLocation: _openLocationPicker,
      onPickArea: (a) async {
        await loc.updateLocation(
          latitude: a.latitude,
          longitude: a.longitude,
          city: a.city,
          area: a.area,
          isManual: true,
        );
        if (!mounted) return;
        _homeBloc.add(LoadAllHomeDataEvent(
          latitude: a.latitude,
          longitude: a.longitude,
          gender: _gender.apiValue,
          filters: _listFilters,
        ));
      },
    );
  }

  /// A shared salon link was opened: show that salon.
  void _openLinkedSalon() {
    if (!mounted || SalonLinks.pending.value == null) return;
    final id = SalonLinks.take();
    if (id == null) return;
    GoRouter.of(context).push(RouteNames.salonDetails, extra: {'salonId': id});
  }

  /// Tapping Home always opens the page at its starting section.
  void _onTabTapped() {
    final tap = TabEvents.taps.value;
    if (tap == null || tap.index != 0 || !_scrollController.hasClients) return;
    if (_scrollController.offset <= 0) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    // Infinite scroll for recommended salons
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    const double scrollThreshold = 200.0; // Load more when 200px from bottom

    if (maxScroll - currentScroll <= scrollThreshold) {
      final locationProvider = context.read<LocationProvider>();
      _homeBloc.add(LoadRecommendedSalonsEvent(
        latitude: locationProvider.latitude,
        longitude: locationProvider.longitude,
        limit: 10,
        gender: _gender.apiValue,
        isLoadMore: true,
        filters: _listFilters,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state is ProfileLoggedOut) {
          _profileRequested = false;
        }
      },
      child: BlocListener<FavoritesBloc, FavoritesState>(
        listener: (context, state) {
          if (state.status == FavoritesStatus.failure &&
              state.lastToggledStoreId != null) {
            CustomToast.showError(
                context, 'Failed to update favorite. Please try again.');
          }
        },
        child: Scaffold(
          backgroundColor: isDarkMode
              ? AppColors.backgroundDark
              : HomeDesignTokens.pageBackground,
          body: Column(
            children: [
              Container(
                height: MediaQuery.of(context).padding.top,
                color: isDarkMode
                    ? AppColors.surfaceDark
                    : HomeDesignTokens.surface,
              ),
              if (_offline)
                Container(
                  key: const Key('home_offline_strip'),
                  width: double.infinity,
                  color: const Color(0xFFF3F4F6),
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  child: Text(
                    "You're offline · Reconnecting…",
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: Stack(
                    children: [
                      BlocBuilder<HomeBloc, HomeState>(
                        builder: (context, state) {
                          return RefreshIndicator(
                            onRefresh: _refresh,
                            child: CustomScrollView(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                // Header: location, wallet, search, gender
                                SliverToBoxAdapter(
                                  child: BlocBuilder<ProfileBloc, ProfileState>(
                                    builder: (context, profileState) {
                                      final wallet =
                                          LocalStorageService.isLoggedIn
                                              ? HomeHeader.formatWallet(
                                                  switch (profileState) {
                                                    ProfileLoaded(
                                                      :final profile
                                                    ) =>
                                                      profile.wallet,
                                                    ProfileUpdating(
                                                      :final profile
                                                    ) =>
                                                      profile.wallet,
                                                    ProfileUpdateSuccess(
                                                      :final profile
                                                    ) =>
                                                      profile.wallet,
                                                    ProfileUpdateFailure(
                                                      :final profile
                                                    ) =>
                                                      profile.wallet,
                                                    _ => null,
                                                  },
                                                )
                                              : null;
                                      return Consumer<LocationProvider>(
                                        builder:
                                            (context, locationProvider, _) {
                                          final area =
                                              locationProvider.area.trim();
                                          final city =
                                              locationProvider.city.trim();
                                          return HomeHeader(
                                            title:
                                                area.isNotEmpty ? area : city,
                                            subtitle: area.isNotEmpty &&
                                                    city.isNotEmpty
                                                ? (_locationBlocked
                                                    ? '$city (set manually)'
                                                    : city)
                                                : '',
                                            isLoadingLocation:
                                                _isLoadingLocation,
                                            onLocationTap: _openLocationPicker,
                                            walletLabel: wallet,
                                            onWalletTap: () => context
                                                .pushNamed(RouteNames.wallet),
                                            avatar: const HomeProfileAvatar(),
                                            onSearchTap: () =>
                                                GoRouter.of(context).push(
                                                    RouteNames.salonSearch),
                                            onMicTap: () async {
                                              final spoken =
                                                  await showVoiceSearch(
                                                      context);
                                              if (!context.mounted ||
                                                  spoken == null ||
                                                  spoken.trim().isEmpty) {
                                                return;
                                              }
                                              GoRouter.of(context).push(
                                                RouteNames.salonSearch,
                                                extra: {'query': spoken.trim()},
                                              );
                                            },
                                            gender: _gender,
                                            onGenderChanged: _onGenderChanged,
                                            banner: _locationBlocked
                                                ? _buildLocationBlockedBanner(
                                                    isDarkMode)
                                                : null,
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),

                                // Hero banner carousel
                                SliverToBoxAdapter(
                                  child: HomeHeroBanner(
                                    banners: state.carouselBanners,
                                    isLoading: state.isCarouselLoading,
                                    onBannerTap: (banner) {
                                      GoRouter.of(context).push(
                                        RouteNames.bannerOffers,
                                        extra: {
                                          'bannerId': banner.id,
                                          'bannerTitle': banner.name,
                                        },
                                      );
                                    },
                                  ),
                                ),

                                // "What are you looking for?" category grid
                                SliverToBoxAdapter(
                                  child:
                                      BlocBuilder<CategoryBloc, CategoryState>(
                                    builder: (context, categoryState) =>
                                        HomeCategoryGrid(
                                      categories: categoryState.categories,
                                      isLoading: categoryState.status ==
                                          CategoryStatus.loading,
                                      error: categoryState.errorMessage,
                                      onRetry: () => context
                                          .read<CategoryBloc>()
                                          .add(const LoadCategoriesEvent()),
                                      onSeeAll: () => GoRouter.of(context).push(
                                        RouteNames.category,
                                        extra: const {
                                          'categoryName': 'All',
                                          'categoryIndex': 0,
                                        },
                                      ),
                                      onCategoryTap: (category, index) {
                                        GoRouter.of(context).push(
                                          RouteNames.category,
                                          extra: {
                                            'categoryName': category.label,
                                            'categoryIndex': index + 1,
                                            'categoryId': category.id,
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                ),

                                // Popular services nearby (price + struck-through MRP)
                                SliverToBoxAdapter(
                                  child: PopularServicesRail(
                                    services: _popularServiceItems,
                                    isLoading: _popularServicesLoading,
                                    onSeeAll: _openPopularServiceCategory,
                                    onServiceTap: (service) =>
                                        _openPopularServiceCategory(
                                            service: service),
                                  ),
                                ),

                                // "N salons around you" with filter chips
                                SliverToBoxAdapter(
                                  child: SalonListHeader(
                                    key: _salonListKey,
                                    totalRecords: state.recommendedTotalRecords,
                                    // One "Sort: Nearest" button, as on Category and Search.
                                    showNearestChip: false,
                                    showQuickPicks: true,
                                    filters: _filters,
                                    onChanged: _onFiltersChanged,
                                    onSortTap: _openSort,
                                    onFiltersTap: _openFilters,
                                  ),
                                ),

                                SliverToBoxAdapter(
                                    child: SizedBox(height: 16.h)),

                                // Vertical Full-Width Salon Cards with infinite scroll
                                state.isRecommendedSalonsLoading &&
                                        state.recommendedSalons.isEmpty
                                    ? SliverPadding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: HomeDesignTokens
                                                .screenGutter.w),
                                        sliver: SliverList(
                                          delegate: SliverChildBuilderDelegate(
                                            (context, index) => Padding(
                                              padding:
                                                  EdgeInsets.only(bottom: 16.h),
                                              child: HomeShimmers
                                                  .buildVerticalSalonCardShimmer(
                                                      context),
                                            ),
                                            childCount: 3,
                                          ),
                                        ),
                                      )
                                    : state.recommendedSalons.isEmpty
                                        ? SliverToBoxAdapter(
                                            child: _filters.activeCount > 0 ||
                                                    _filters.sort !=
                                                        SalonSort.relevance
                                                ? Padding(
                                                    padding: EdgeInsets.all(
                                                        AppSizes.paddingXL),
                                                    child: const Center(
                                                      child: Text(
                                                          'No salons match these filters'),
                                                    ),
                                                  )
                                                : _buildNoSalonsNearby(context),
                                          )
                                        : SliverPadding(
                                            padding: EdgeInsets.symmetric(
                                                horizontal: HomeDesignTokens
                                                    .screenGutter.w),
                                            sliver: SliverList(
                                              delegate:
                                                  SliverChildBuilderDelegate(
                                                (context, index) {
                                                  final salon = state
                                                      .recommendedSalons[index];
                                                  return Padding(
                                                    padding: EdgeInsets.only(
                                                        bottom: 16.h),
                                                    child: HomeSalonCard(
                                                      salon: salon,
                                                      onTap: () {
                                                        GoRouter.of(context)
                                                            .push(
                                                          RouteNames
                                                              .salonDetails,
                                                          extra: {
                                                            'salonId': salon.id,
                                                            'salonName':
                                                                salon.salonName,
                                                          },
                                                        );
                                                      },
                                                    ),
                                                  );
                                                },
                                                childCount: state
                                                    .recommendedSalons.length,
                                              ),
                                            ),
                                          ),

                                // Loading indicator for infinite scroll
                                if (state.isLoadingMoreRecommended)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding:
                                          EdgeInsets.all(AppSizes.paddingM),
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            isDarkMode
                                                ? AppColors.primaryDark
                                                : AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // Bottom spacing
                                SliverToBoxAdapter(
                                  child: SizedBox(
                                    height: (_pendingRateVisit != null ||
                                            _bannerBooking != null)
                                        ? 84.h
                                        : 24.h,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      if (_pendingRateVisit != null)
                        Positioned(
                          left: 16.w,
                          right: 16.w,
                          bottom: 12.h,
                          child: HomeRatePromptBanner(
                            pendingReview: _pendingRateVisit!,
                            onRate: _openRateVisitFlow,
                            onDismiss: _dismissRateVisitPrompt,
                          ),
                        )
                      else if (_bannerBooking != null)
                        Positioned(
                          left: 16.w,
                          right: 16.w,
                          bottom: 12.h,
                          child: HomeUpcomingBookingBanner(
                            appointment: _bannerBooking!,
                            onView: () {
                              GoRouter.of(context).go(RouteNames.bookings);
                            },
                            onDismiss: () => setState(
                              () => _dismissedBookingBanners
                                  .add(_bannerBooking!.id),
                            ),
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
