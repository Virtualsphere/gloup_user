import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/lifecycle/app_lifecycle_coordinator.dart';
import 'package:tressy/core/lifecycle/session_lifecycle_manager.dart';
import 'package:tressy/core/network/auth_session_manager.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/domain/usecases/get_all_appointments_usecase.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_state.dart';
import 'package:tressy/features/favorites/domain/usecases/get_favorites_usecase.dart';
import 'package:tressy/features/favorites/domain/usecases/toggle_favorite_usecase.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/features/profile/domain/usecases/get_profile_usecase.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/shared/widgets/login_required_widget.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_fixtures.dart';
import '../../helpers/widget_test_helpers.dart';

class _RecordingLifecycleDelegate implements LifecycleServiceDelegate {
  int resumedCount = 0;
  int backgroundedCount = 0;
  int connectivityRestoredCount = 0;
  final List<bool> forceUpdateCalls = [];
  Duration? lastAwayDuration;

  @override
  void onResumed(Duration? awayDuration) {
    resumedCount++;
    lastAwayDuration = awayDuration;
  }

  @override
  void onBackgrounded() {
    backgroundedCount++;
  }

  @override
  void onConnectivityRestored() {
    connectivityRestoredCount++;
  }

  @override
  Future<void> onForceUpdateCheck({required bool force}) async {
    forceUpdateCalls.add(force);
  }
}

class _MockGetFavorites extends Mock implements GetFavoritesUseCase {}

class _MockToggleFavorite extends Mock implements ToggleFavoriteUseCase {}

class _MockGetAppointments extends Mock implements GetAllAppointmentsUseCase {}

class _MockGetProfile extends Mock implements GetProfileUseCase {}

class _MockUpdateProfile extends Mock implements UpdateProfileUseCase {}

class _MockLogout extends Mock implements LogoutUseCase {}

class _MockDeleteProfile extends Mock implements DeleteProfileUseCase {}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initWidgetTestStorage(
      preferences: {
        'onboarding_completed': true,
        'first_open_completed': true,
        'user_latitude': 22.7196,
        'user_longitude': 75.8577,
        'user_city': 'Indore',
        'preferred_language': 'Hindi',
      },
    );
  });

  tearDown(() async {
    await AppLifecycleCoordinator.instance.resetForTesting();
    AppAnalyticsService.instance.resetForTesting();
    SessionLifecycleManager.instance.onAfterSessionClearedForTest = null;
    SessionLifecycleManager.instance.onLoginHooksForTest = null;
    SessionLifecycleManager.onSessionExpiredRedirect = null;
    await sl.reset();
  });

  group('AppLifecycleCoordinator', () {
    test('coalesces inactive -> hidden -> paused into one background event',
        () async {
      final delegate = _RecordingLifecycleDelegate();
      final coordinator = AppLifecycleCoordinator.instance
        ..initialize(delegate: delegate, attachObserver: false);

      coordinator.didChangeAppLifecycleState(AppLifecycleState.inactive);
      expect(delegate.backgroundedCount, 0);
      expect(coordinator.isInForeground, isTrue);

      coordinator.didChangeAppLifecycleState(AppLifecycleState.hidden);
      coordinator.didChangeAppLifecycleState(AppLifecycleState.paused);
      coordinator.didChangeAppLifecycleState(AppLifecycleState.detached);
      expect(delegate.backgroundedCount, 1);
      expect(coordinator.isInForeground, isFalse);

      // Returning from background triggers resumed once + throttled update check.
      coordinator.didChangeAppLifecycleState(AppLifecycleState.resumed);
      coordinator.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(delegate.resumedCount, 1);
      expect(delegate.forceUpdateCalls, [false]);
      expect(coordinator.isInForeground, isTrue);
    });

    test('triggers connectivity recovery only on offline -> online while foregrounded',
        () async {
      final delegate = _RecordingLifecycleDelegate();
      final controller = StreamController<List<ConnectivityResult>>();
      final coordinator = AppLifecycleCoordinator.instance
        ..initialize(delegate: delegate, attachObserver: false);

      await coordinator.startBackgroundServices(
        connectivityStream: controller.stream,
        enablePlatformPlugins: false,
      );

      controller.add([ConnectivityResult.none]);
      await Future<void>.delayed(Duration.zero);
      expect(delegate.connectivityRestoredCount, 0);

      controller.add([ConnectivityResult.wifi]);
      await Future<void>.delayed(Duration.zero);
      expect(delegate.connectivityRestoredCount, 1);

      // Duplicate online emission does not re-trigger recovery.
      controller.add([ConnectivityResult.mobile]);
      await Future<void>.delayed(Duration.zero);
      expect(delegate.connectivityRestoredCount, 1);

      // Offline -> online while backgrounded must not fire foreground recovery.
      coordinator.didChangeAppLifecycleState(AppLifecycleState.paused);
      controller.add([ConnectivityResult.none]);
      await Future<void>.delayed(Duration.zero);
      controller.add([ConnectivityResult.wifi]);
      await Future<void>.delayed(Duration.zero);
      expect(delegate.connectivityRestoredCount, 1);

      await controller.close();
    });
  });

  group('AppAnalyticsService lifecycle deduplication', () {
    test('records screen_view only once across hidden + paused via coordinator',
        () async {
      final analytics = AppAnalyticsService.instance..resetForTesting();
      analytics.setCurrentScreen('bookings');
      // Fake an older open timestamp so durationMs > 200.
      await Future<void>.delayed(const Duration(milliseconds: 220));

      analytics.onAppBackgrounded();
      analytics.onAppBackgrounded();

      expect(analytics.queuedEventCount, 1);
    });
  });

  group('SessionLifecycleManager', () {
    test(
        'preserves device settings, resets user BLoCs, and deduplicates 401 expiry',
        () async {
      await LocalStorageService.setAccessToken('tok-user-a');
      await LocalStorageService.setLoggedIn(true);
      await LocalStorageService.setOnboardingCompleted(true);
      await LocalStorageService.setFirstOpenCompleted(true);
      await LocalStorageService.setDouble('user_latitude', 22.7196);
      await LocalStorageService.setPreferredLanguage('Hindi');
      await LocalStorageService.dismissPendingReviewAppointment(42);

      final favoritesBloc = FavoritesBloc(
        getFavoritesUseCase: _MockGetFavorites(),
        toggleFavoriteUseCase: _MockToggleFavorite(),
      )..emit(const FavoritesState(optimisticUpdates: {101: true}));
      final appointmentsBloc = AppointmentsBloc(
        getAllAppointmentsUseCase: _MockGetAppointments(),
      )..emit(
          const AppointmentsState(
            upcoming: [
              AppointmentEntity(
                id: 1,
                bookingDate: '2026-12-01',
                totalAmount: 500,
                discountedAmount: 450,
                appointmentStatus: 'confirmed',
                slotFrom: '10:00',
                slotTo: '10:30',
                storeId: 10,
                salonName: 'Studio',
                images: [],
                addressLine1: '',
                addressLine2: '',
                district: 'Indore',
                city: 'Indore',
                latitude: '22.7',
                longitude: '75.8',
                averageRating: 4.5,
                status: 'upcoming',
                items: [],
              ),
            ],
          ),
        );
      final profileBloc = ProfileBloc(
        getProfileUseCase: _MockGetProfile(),
        updateProfileUseCase: _MockUpdateProfile(),
        logoutUseCase: _MockLogout(),
        deleteProfileUseCase: _MockDeleteProfile(),
      )..emit(const ProfileLoaded(testProfile));

      sl.registerSingleton<FavoritesBloc>(favoritesBloc);
      sl.registerSingleton<AppointmentsBloc>(appointmentsBloc);
      sl.registerSingleton<ProfileBloc>(profileBloc);

      var redirectCalls = 0;
      SessionLifecycleManager.instance.onAfterSessionClearedForTest = () async {
        redirectCalls++;
      };

      // Simultaneous 401 calls coalesce cleanly.
      await Future.wait([
        AuthSessionManager.handleSessionExpired(),
        AuthSessionManager.handleSessionExpired(),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(redirectCalls, 1);
      expect(LocalStorageService.isLoggedIn, isFalse);
      expect(LocalStorageService.accessToken, isNull);
      expect(
        LocalStorageService.getDismissedPendingReviewAppointmentIds(),
        isEmpty,
      );

      // Device/install preferences survive session expiry & logout.
      expect(LocalStorageService.hasCompletedOnboarding, isTrue);
      expect(LocalStorageService.hasCompletedFirstOpen, isTrue);
      expect(LocalStorageService.getDouble('user_latitude'), 22.7196);
      expect(LocalStorageService.getPreferredLanguage(), 'Hindi');

      // User-scoped singletons are reset.
      expect(favoritesBloc.state.optimisticUpdates, isEmpty);
      expect(appointmentsBloc.state.upcoming, isEmpty);
      expect(profileBloc.state, const ProfileInitial());

      await favoritesBloc.close();
      await appointmentsBloc.close();
      await profileBloc.close();
    });
  });

  group('LoginRequiredWidget reactive auth lifecycle', () {
    testWidgets('unlocks and relocks mounted tabs when auth state mutates',
        (tester) async {
      await LocalStorageService.clearSession();
      var loginSuccessCount = 0;

      await tester.pumpWidget(
        buildTestMaterialApp(
          child: LoginRequiredWidget(
            title: 'Login Required',
            message: 'Sign in to continue',
            onLoginSuccess: () => loginSuccessCount++,
            child: const Scaffold(body: Text('Authenticated Content')),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Login Required'), findsOneWidget);
      expect(find.text('Authenticated Content'), findsNothing);

      // Authenticate from another screen while tab stays mounted.
      await LocalStorageService.setAccessToken('fresh-token');
      await LocalStorageService.setLoggedIn(true);
      await tester.pump();

      expect(find.text('Authenticated Content'), findsOneWidget);
      expect(loginSuccessCount, 1);

      // Session expires in background / interceptor -> mounted tab locks again.
      await LocalStorageService.clearSession();
      await tester.pump();

      expect(find.text('Authenticated Content'), findsNothing);
      expect(find.text('Login Required'), findsOneWidget);
    });
  });
}
