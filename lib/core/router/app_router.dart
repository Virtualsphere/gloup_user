import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/router/root_back_handler.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/analytics_route_observer.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/slot_booking/presentation/bloc/slot_bloc.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_bloc.dart';
import 'package:tressy/features/auth/presentation/pages/about_you_page.dart';
import 'package:tressy/features/auth/presentation/pages/confirm_location_page.dart';
import 'package:tressy/features/auth/presentation/pages/location_access_page.dart';
import 'package:tressy/features/auth/presentation/pages/login_page.dart';
import 'package:tressy/features/auth/presentation/pages/otp_page.dart';
import 'package:tressy/features/bookings/presentation/pages/bookings_page.dart';
import 'package:tressy/features/explore/presentation/pages/explore_page.dart';
import 'package:tressy/features/favorites/presentation/pages/favorites_page.dart';
import 'package:tressy/features/home/presentation/pages/home_page.dart';
import 'package:tressy/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:tressy/features/profile/presentation/pages/invite_and_earn.dart';
import 'package:tressy/features/profile/presentation/pages/my_profile.dart';
import 'package:tressy/features/my_reviews/my_reviews.dart';
import 'package:tressy/features/profile/presentation/pages/profile_page.dart';
import 'package:tressy/features/profile/presentation/pages/settings.dart';
import 'package:tressy/features/profile/presentation/pages/support.dart';
import 'package:tressy/features/profile/presentation/pages/notifications_page.dart';
import 'package:tressy/features/profile/presentation/pages/saved_guests_page.dart';
import 'package:tressy/features/profile/presentation/pages/support_screens/cancellation.dart';
import 'package:tressy/features/profile/presentation/pages/support_screens/dev_info.dart';
import 'package:tressy/features/profile/presentation/pages/support_screens/faq.dart';
import 'package:tressy/features/profile/presentation/pages/support_screens/privacy_policy.dart';
import 'package:tressy/features/profile/presentation/pages/support_screens/terms_conditions.dart';
import 'package:tressy/features/profile/presentation/pages/wallet.dart';
import 'package:tressy/features/salon_details/presentation/pages/salon_details_page.dart';
import 'package:tressy/features/slot_booking/presentation/pages/slot_booking_page.dart';
import 'package:tressy/features/booking_confirmation/presentation/pages/review_confirm_page.dart';
import 'package:tressy/features/salon_search/presentation/pages/salon_search_page.dart';
import 'package:tressy/features/app_launch/domain/entities/app_launch_status.dart';
import 'package:tressy/features/app_launch/presentation/pages/app_launch_flow_page.dart';
import 'package:tressy/features/category/presentation/pages/category_page.dart';
import 'package:tressy/features/banner_offers/presentation/pages/banner_offer_page.dart';
import 'package:tressy/shared/widgets/main_scaffold.dart';

class AppRouter {
  AppRouter._();

  static const Set<String> _protectedPaths = {
    '/wallet',
    '/notifications',
    '/saved-guests',
    '/invite_and_earn',
    '/settings',
    '/profile',
    '/edit_profile',
    '/reviews',
    RouteNames.reviewConfirm,
  };

  static bool _hasAuthSession() {
    try {
      return LocalStorageService.isLoggedIn || LocalStorageService.hasActiveToken;
    } catch (_) {
      // LocalStorageService may be uninitialized in isolated router unit tests.
      return false;
    }
  }

  /// Centralized redirect guard for protected account/checkout routes.
  @visibleForTesting
  static String? guardRedirect({
    required String matchedLocation,
    required bool isAuthenticated,
  }) {
    if (!isAuthenticated && _protectedPaths.contains(matchedLocation)) {
      return RouteNames.login;
    }
    return null;
  }

  static Map<String, dynamic>? _extraMap(Object? extra) {
    if (extra is Map<String, dynamic>) return extra;
    if (extra is Map) return Map<String, dynamic>.from(extra);
    return null;
  }

  static ProfileEntity? _resolveProfileExtra(Object? extra) {
    if (extra is ProfileEntity) return extra;
    if (!sl.isRegistered<ProfileBloc>()) return null;
    final state = sl<ProfileBloc>().state;
    return switch (state) {
      ProfileLoaded(:final profile) => profile,
      ProfileUpdating(:final profile) => profile,
      ProfileUpdateSuccess(:final profile) => profile,
      ProfileUpdateFailure(:final profile) => profile,
      _ => null,
    };
  }

  static final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>();
  static final RootBackHandler _rootBackHandler =
      RootBackHandler(_rootNavigatorKey)..attach();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: RouteNames.splash,
    debugLogDiagnostics: true,
    observers: [AnalyticsRouteObserver(), _rootBackHandler],
    routes: _routes,
    errorBuilder: (context, state) => _ErrorPage(error: state.error),
    redirect: (context, state) => guardRedirect(
      matchedLocation: state.matchedLocation,
      isAuthenticated: _hasAuthSession(),
    ),
  );

  static final List<RouteBase> _routes = [
    // Splash / App Launch Flow
    GoRoute(
      path: RouteNames.splash,
      name: RouteNames.splash,
      builder: (context, state) => const AppLaunchFlowPage(),
    ),
    // Preview routes for individual launch screens
    GoRoute(
      path: RouteNames.launchFirstOpen,
      name: RouteNames.launchFirstOpen,
      builder: (context, state) => const AppLaunchFlowPage(
        forcedPhase: AppLaunchPhase.firstOpen,
      ),
    ),
    GoRoute(
      path: RouteNames.launchChairLoader,
      name: RouteNames.launchChairLoader,
      builder: (context, state) => const AppLaunchFlowPage(
        forcedPhase: AppLaunchPhase.chairLoading,
      ),
    ),
    GoRoute(
      path: RouteNames.launchSlowNetwork,
      name: RouteNames.launchSlowNetwork,
      builder: (context, state) => const AppLaunchFlowPage(
        forcedPhase: AppLaunchPhase.slowNetwork,
      ),
    ),
    GoRoute(
      path: RouteNames.launchFailure,
      name: RouteNames.launchFailure,
      builder: (context, state) => const AppLaunchFlowPage(
        forcedPhase: AppLaunchPhase.failure,
      ),
    ),
    GoRoute(
      path: RouteNames.launchHomeSkeleton,
      name: RouteNames.launchHomeSkeleton,
      builder: (context, state) => const AppLaunchFlowPage(
        forcedPhase: AppLaunchPhase.homeSkeleton,
      ),
    ),
    // Onboarding route
    GoRoute(
      path: RouteNames.onboarding,
      name: RouteNames.onboarding,
      builder: (context, state) => const OnboardingPage(),
    ),
    // Login route
    GoRoute(
      path: RouteNames.login,
      name: RouteNames.login,
      builder: (context, state) => const LoginPage(),
    ),
    // OTP route
    GoRoute(
      path: RouteNames.otp,
      name: RouteNames.otp,
      builder: (context, state) {
        // Get phone from extra data passed during navigation
        final phone = state.extra as String? ?? '';
        return OtpPage(
          phone: phone,
        );
      },
    ),
    GoRoute(
      path: RouteNames.aboutYou,
      name: RouteNames.aboutYou,
      builder: (context, state) => const AboutYouPage(),
    ),
    GoRoute(
      path: RouteNames.locationAccess,
      name: RouteNames.locationAccess,
      builder: (context, state) => const LocationAccessPage(),
    ),
    GoRoute(
      path: RouteNames.confirmLocation,
      name: RouteNames.confirmLocation,
      builder: (context, state) {
        // extra: {'latitude': double, 'longitude': double}; falls back to the
        // stored app location (Chennai by default).
        final extra = state.extra is Map ? state.extra as Map : const {};
        final provider = context.read<LocationProvider>();
        return ConfirmLocationPage(
          latitude:
              (extra['latitude'] as num?)?.toDouble() ?? provider.latitude,
          longitude:
              (extra['longitude'] as num?)?.toDouble() ?? provider.longitude,
        );
      },
    ),

    // Main app with bottom navigation (Figma: Home, Bookings, Favorites, Profile)
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainScaffold(navigationShell: navigationShell);
      },
      branches: [
        // Home branch
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.home,
              name: RouteNames.home,
              builder: (context, state) => const HomePage(),
            ),
          ],
        ),
        // Bookings branch
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.bookings,
              name: RouteNames.bookings,
              builder: (context, state) => const BookingsPage(),
            ),
          ],
        ),
        // Favorites branch
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.favorites,
              name: RouteNames.favorites,
              builder: (context, state) => const FavoritesPage(),
            ),
          ],
        ),
        // Profile branch
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/personal_profile',
              name: RouteNames.personalProfile,
              builder: (context, state) => const ProfilePage(),
            ),
          ],
        ),
      ],
    ),

    // Explore route
    GoRoute(
      path: RouteNames.explore,
      name: RouteNames.explore,
      builder: (context, state) => const ExplorePage(),
    ),
    // Salon Details route
    GoRoute(
      path: RouteNames.salonDetails,
      name: RouteNames.salonDetails,
      builder: (context, state) {
        final salonData = _extraMap(state.extra);
        final salonId = salonData?['salonId']?.toString() ??
            salonData?['store_id']?.toString() ??
            state.uri.queryParameters['salonId'] ??
            state.uri.queryParameters['storeId'] ??
            state.uri.queryParameters['store_id'];
        return SalonDetailsPageWrapper(salonId: salonId);
      },
      routes: [
        // Slot Booking route (child of salon details)
        GoRoute(
          path: 'slot-booking',
          name: RouteNames.slotBooking,
          builder: (context, state) {
            final data = _extraMap(state.extra);
            return BlocProvider(
              create: (context) => sl<SlotBloc>(),
              child: SlotBookingPage(bookingData: data),
            );
          },
          routes: [
            // Review & Confirm route (child of slot booking)
            GoRoute(
              path: 'review-confirm',
              name: RouteNames.reviewConfirm,
              builder: (context, state) {
                final data = _extraMap(state.extra);
                return BlocProvider(
                  create: (context) => sl<GuestBloc>(),
                  child: ReviewConfirmPage(bookingData: data),
                );
              },
            ),
          ],
        ),
      ],
    ),

    // Category route
    GoRoute(
      path: RouteNames.category,
      name: RouteNames.category,
      builder: (context, state) {
        final categoryData = _extraMap(state.extra);
        return CategoryPage(
          categoryName: categoryData?['categoryName'] as String? ??
              state.uri.queryParameters['categoryName'],
          categoryIndex: (categoryData?['categoryIndex'] as num?)?.toInt() ??
              int.tryParse(state.uri.queryParameters['categoryIndex'] ?? ''),
          categoryId: categoryData?['categoryId']?.toString() ??
              state.uri.queryParameters['categoryId'],
        );
      },
    ),

    // Salon Search route
    GoRoute(
        path: RouteNames.salonSearch,
        name: RouteNames.salonSearch,
        builder: (context, state) => SalonSearchPage(
              initialQuery: _extraMap(state.extra)?['query']?.toString(),
            )),

    // Banner Offers route
    GoRoute(
      path: RouteNames.bannerOffers,
      name: RouteNames.bannerOffers,
      builder: (context, state) {
        final data = _extraMap(state.extra);
        return BannerOfferPage(
          bannerId: data?['bannerId']?.toString() ??
              state.uri.queryParameters['bannerId'],
        );
      },
    ),

    //support
    GoRoute(
      path: '/support',
      name: RouteNames.support,
      builder: (context, state) => Support(),
      routes: [
        GoRoute(
          path: 'privacy_policy',
          name: RouteNames.privacyPolicy,
          builder: (context, state) => PrivacyPolicy(),
        ),
        GoRoute(
          path: 'terms_conditions',
          name: RouteNames.termsConditions,
          builder: (context, state) => TermsConditions(),
        ),
        GoRoute(
          path: 'cancellation',
          name: RouteNames.cancellation,
          builder: (context, state) => Cancellation(),
        ),
        GoRoute(
          path: 'dev_info',
          name: RouteNames.devInfo,
          builder: (context, state) => DevInfo(),
        ),
        GoRoute(
          path: 'faqs',
          name: RouteNames.faqs,
          builder: (context, state) => Faq(),
        ),
      ],
    ),

    //wallet
    GoRoute(
      path: '/wallet',
      name: RouteNames.wallet,
      builder: (context, state) => Wallet(),
    ),
    GoRoute(
      path: '/notifications',
      name: RouteNames.notifications,
      builder: (context, state) => const NotificationsPage(),
    ),
    GoRoute(
      path: '/saved-guests',
      name: RouteNames.savedGuests,
      builder: (context, state) => const SavedGuestsPage(),
    ),
    //Invite And Earn
    GoRoute(
      path: '/invite_and_earn',
      name: RouteNames.inviteAndEarn,
      builder: (context, state) => InviteAndEarn(),
    ),

    //Settings
    GoRoute(
      path: '/settings',
      name: RouteNames.settings,
      builder: (context, state) {
        final profile = _resolveProfileExtra(state.extra);
        if (profile == null) {
          return const ProfilePage();
        }
        return Settings(profile: profile);
      },
    ),

    //Profile & edit profile alias
    GoRoute(
      path: '/profile',
      name: RouteNames.profile,
      builder: (context, state) => const MyProfile(),
    ),
    GoRoute(
      path: '/edit_profile',
      name: RouteNames.editProfile,
      builder: (context, state) => const MyProfile(),
    ),

    //Review
    GoRoute(
      path: '/reviews',
      name: RouteNames.reviews,
      builder: (context, state) => MyReviews(),
    ),
  ];
}

// Error page
class _ErrorPage extends StatelessWidget {
  final Exception? error;

  const _ErrorPage({this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Error'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 80,
              color: Colors.red,
            ),
            const SizedBox(height: 24),
            Text(
              'Page Not Found',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => context.go(RouteNames.home),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    );
  }
}
