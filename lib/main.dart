import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:tressy/core/router/root_back_handler.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/constants/app_strings.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/lifecycle/app_lifecycle_coordinator.dart';
import 'package:tressy/core/network/auth_session_manager.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/app_router.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/analytics_tap_tracker.dart';
import 'package:tressy/core/services/app_version_service.dart';
import 'package:tressy/core/services/firebase_notification_service.dart';
import 'package:tressy/core/theme/app_theme.dart';
import 'package:tressy/core/theme/theme_provider.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/home/presentation/bloc/home_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/firebase_options.dart';
import 'package:upgrader/upgrader.dart';

/// Phase 1 bootstrap: synchronous/local-only prerequisites required before
/// mounting the widget tree. Network, GPS, Play Referrer, and FCM token
/// retries run asynchronously via [AppLifecycleCoordinator] so cold launch
/// never blocks on slow/offline connections.
Future<void> bootstrapApp() async {
  WidgetsFlutterBinding.ensureInitialized();

  await LocalStorageService.init();

  AuthSessionManager.onSessionExpired = () async {
    AppRouter.router.go(RouteNames.login);
  };

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await initializeLocalNotifications();
  await AppVersionService.initialize();
  await initializeDependencies();
  await FeatureFlags.init();
  unawaited(FeatureFlags.refresh());

  AppLifecycleCoordinator.instance.initialize();
  unawaited(AppLifecycleCoordinator.instance.startBackgroundServices());
}

void main() async {
  await bootstrapApp();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    // Idempotent re-attach in case an Android Activity restarted the UI tree
    // on a warm Dart isolate after an earlier `detached` teardown.
    AppLifecycleCoordinator.instance.initialize();
    unawaited(AppLifecycleCoordinator.instance.startBackgroundServices());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppLifecycleCoordinator.instance.onFirstFrameRendered();
    });
  }

  @override
  void dispose() {
    unawaited(AppLifecycleCoordinator.instance.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        // Global CategoryBloc - shared across all screens
        BlocProvider<CategoryBloc>.value(
          value: sl<CategoryBloc>(),
        ),
        // Global FavoritesBloc - manages favorite state across all screens
        BlocProvider<FavoritesBloc>.value(
          value: sl<FavoritesBloc>(),
        ),
        // Global HomeBloc - shared home feed state across tab switches
        BlocProvider<HomeBloc>.value(
          value: sl<HomeBloc>(),
        ),
        // Global ProfileBloc - shared singleton profile state across tabs and session resets
        BlocProvider<ProfileBloc>.value(
          value: sl<ProfileBloc>(),
        ),
      ],
      child: MultiProvider(
        providers: [
          // Theme Provider - manages app theme
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          // Location Provider - manages user location globally
          ChangeNotifierProvider(create: (_) => LocationProvider()),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, themeProvider, _) {
            return ScreenUtilInit(
              designSize: const Size(390, 844),
              minTextAdapt: true,
              splitScreenMode: true,
              builder: (context, child) {
                return MaterialApp.router(
                  title: AppStrings.appName,
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: themeProvider.themeMode,
                  routerConfig: AppRouter.router,
                  onNavigationNotification:
                      RootBackHandler.onNavigationNotification,
                  builder: (context, child) {
                    final content = child ?? const SizedBox.shrink();
                    // Dart-only forced update dialog. Required for older Play
                    // builds (e.g. 2.8.8) that lack the native in_app_update
                    // plugin — Shorebird can still patch this path. Newer
                    // builds also get Play Immediate via ForceUpdateService.
                    // Large system font sizes made fixed-height buttons, pills and
                    // sheets look half cut (wallet, Gold). Text still grows with
                    // the setting, up to 1.2x.
                    final media = MediaQuery.of(context);
                    return MediaQuery(
                      data: media.copyWith(
                        textScaler: media.textScaler.clamp(
                          maxScaleFactor: 1.2,
                        ),
                      ),
                      child: AnalyticsTapTracker(
                        child: UpgradeAlert(
                          showIgnore: false,
                          showLater: false,
                          barrierDismissible: false,
                          shouldPopScope: () => false,
                          dialogStyle: UpgradeDialogStyle.cupertino,
                          upgrader: Upgrader(
                            durationUntilAlertAgain: Duration.zero,
                          ),
                          child: content,
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
