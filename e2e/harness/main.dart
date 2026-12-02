/// Web-only entry point for the Playwright suites. Never shipped: the app's
/// entry point is lib/main.dart.
///
/// Runs the real launch and sign-up routes (AppLaunchFlowPage, login, OTP,
/// about you, location access, confirm location), the location picker, the
/// permission sheets, their blocs, repositories, theme, and DI. Only what
/// cannot run in a browser is replaced: Firebase startup is skipped,
/// AuthInterceptor is bypassed (it reads dart:io Platform), GPS, geocoding and
/// the map are scripted (fake_device.dart), and the pages the flows end on
/// (/home, legal pages) are stubs.
///
/// Discovery mode (pref `e2e_discovery`, see support/discovery.ts) runs the
/// real bottom bar, Home, Favorites, Category and Explore instead, with the
/// same root blocs as lib/main.dart; pages outside ticket #7 stay stubs.
///
/// Talks to support/launch-app.ts through these globals:
///   __gloup            {platform, errors: [{message, view}], log, calls, ready}
///   __gloupShow(json)  switch screen and mode without reloading the page
///   __gloupDevice      GPS, permission and address state (set by the test)
///   __gloupPanMap(lat, lng)  drag every open map to a spot
///   __gloupBack()      the Android Back button; logs `appClosed` when
///                      nothing is left to pop
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/auth_interceptor.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/app_router.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/theme/app_theme.dart';
import 'package:tressy/core/theme/theme_provider.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/app_launch/presentation/bloc/app_launch_event.dart';
import 'package:tressy/features/app_launch/presentation/bloc/app_launch_state.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/pages/favorites_page.dart';
import 'package:tressy/features/home/presentation/bloc/home_bloc.dart';
import 'package:tressy/features/home/presentation/pages/home_page.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/shared/widgets/main_scaffold.dart';

import 'fake_device.dart';
import 'host_pages.dart';

const _blank = '/e2e-blank';

/// App routes the harness runs for real.
const _realRoutes = {
  RouteNames.splash,
  RouteNames.login,
  RouteNames.otp,
  RouteNames.aboutYou,
  RouteNames.locationAccess,
  RouteNames.confirmLocation,
};

final List<Map<String, String>> _errors = [];
final List<Map<String, Object>> _log = [];
final Stopwatch _clock = Stopwatch()..start();
final ValueNotifier<Mode> _mode = ValueNotifier(const Mode());
final ThemeProvider _theme = ThemeProvider();
bool _ready = false;

/// What the operating system would tell the app about the device.
class Mode {
  const Mode({
    this.insets = EdgeInsets.zero,
    this.textScale = 1,
    this.freeze = false,
  });

  factory Mode.fromJson(Map<String, dynamic> json) {
    final i = (json['insets'] as List?)?.cast<num>() ?? const [0, 0, 0, 0];
    return Mode(
      // Sent as top, right, bottom, left.
      insets: EdgeInsets.fromLTRB(
        i[3].toDouble(),
        i[0].toDouble(),
        i[1].toDouble(),
        i[2].toDouble(),
      ),
      textScale: (json['textScale'] as num?)?.toDouble() ?? 1,
      freeze: json['freeze'] == true,
    );
  }

  final EdgeInsets insets;
  final double textScale;

  /// Holds every animation at its first frame, for stable screenshots.
  final bool freeze;
}

void _publish() {
  globalContext['__gloup'] = {
    'platform': defaultTargetPlatform.name,
    'errors': _errors,
    'log': _log,
    'calls': deviceCalls,
    'ready': _ready,
  }.jsify();
}

/// Which AppLaunch...View an overflow happened in, or '' if none.
String _launchViewOf(FlutterErrorDetails details) {
  var view = '';
  for (final node
      in details.informationCollector?.call() ?? const <DiagnosticsNode>[]) {
    final value = node.value;
    final creator = value is RenderObject ? value.debugCreator : null;
    if (creator is! DebugCreator) continue;
    creator.element.visitAncestorElements((element) {
      final name = element.widget.runtimeType.toString();
      if (name.startsWith('AppLaunch') && name.endsWith('View')) view = name;
      return view.isEmpty;
    });
  }
  return view;
}

Future<void> _settle() async {
  for (var i = 0; i < 2; i++) {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
  }
  await GoogleFonts.pendingFonts();
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

/// Leaves the current screen, applies the mode, then opens the new screen, so
/// every screen is built from scratch in its mode.
Future<void> _show(String request) async {
  final json = jsonDecode(request) as Map<String, dynamic>;
  _router.go(_blank);
  _mode.value = Mode.fromJson(json);
  await _theme.setThemeMode(
    json['theme'] == 'dark' ? ThemeMode.dark : ThemeMode.light,
  );
  await _settle();
  _errors.clear();
  _router.go(json['path'] as String, extra: json['extra']);
  await _settle();
  _publish();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    _errors.add({
      'message': details.exceptionAsString(),
      'view': _launchViewOf(details),
    });
    _publish();
  };

  Bloc.observer = _LaunchLog();

  // Exposes Flutter's semantics tree as DOM nodes, which is what Playwright's
  // role and text locators see.
  SemanticsBinding.instance.ensureSemantics();

  installFakeDevice(onCall: _publish);

  await LocalStorageService.init();
  await initializeDependencies();
  sl.unregister<DioClient>();
  sl.registerLazySingleton<DioClient>(
    () => DioClient(
      authInterceptor: _BrowserAuthInterceptor(),
      loggerInterceptor: sl(),
    ),
  );

  // A signed-in session: the token lives in secure storage, which a test
  // cannot seed directly.
  final token = LocalStorageService.getString('e2e_access_token');
  if (token != null && token.isNotEmpty) {
    await LocalStorageService.setAccessToken(token);
  }

  _discovery = LocalStorageService.getBool('e2e_discovery') ?? false;
  _router = _buildRouter();

  globalContext['__gloupShow'] =
      ((JSString request) => _show(request.toDart).toJS).toJS;

  // The Android Back button: the router pops what it can; if nothing is left
  // to pop, Android would close the app.
  globalContext['__gloupBack'] = (() => _router.routerDelegate
      .popRoute()
      .then((handled) {
        if (!handled) deviceCalls.add('appClosed');
        _publish();
        return handled.toJS;
      }).toJS).toJS;

  runApp(const LaunchHarness());

  await _settle();
  _ready = true;
  _publish();
}

/// Timestamps what AppLaunchBloc does, so tests can check its timing without
/// depending on how fast the browser paints.
class _LaunchLog extends BlocObserver {
  void _add(String what) {
    _log.add({'what': what, 'ms': _clock.elapsedMilliseconds});
    _publish();
  }

  @override
  void onEvent(Bloc bloc, Object? event) {
    super.onEvent(bloc, event);
    if (event is AppLaunchEvent && event is! AppLaunchTick) {
      _add('event ${event.runtimeType}');
    }
  }

  @override
  void onChange(BlocBase bloc, Change change) {
    super.onChange(bloc, change);
    final from = change.currentState;
    final to = change.nextState;
    if (from is! AppLaunchState || to is! AppLaunchState) return;
    if (to.elapsedSeconds == 1 && from.elapsedSeconds == 0) _add('tick 1');
    if (from.phase != to.phase) _add('phase ${to.phase.name}');
  }
}

class _BrowserAuthInterceptor extends AuthInterceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) =>
      handler.next(options);

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) =>
      handler.next(err);
}

/// Discovery mode (pref `e2e_discovery`): the real bottom bar, Home,
/// Favorites, Category and Explore, for the Home & discovery suite. Off, /home
/// is a stub the sign-up flows end on.
bool _discovery = false;

late final GoRouter _router;

Widget _stub(String what) =>
    Scaffold(body: Center(child: Text('E2E stub $what')));

GoRouter _buildRouter() => GoRouter(
  routes: [
    if (_discovery) ...[
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainScaffold(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: RouteNames.home,
              name: RouteNames.home,
              builder: (_, __) => const HomePage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RouteNames.bookings,
              name: RouteNames.bookings,
              builder: (_, __) => _stub('bookings'),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RouteNames.favorites,
              name: RouteNames.favorites,
              builder: (_, __) => const FavoritesPage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/personal_profile',
              name: RouteNames.personalProfile,
              builder: (_, __) => _stub('profile'),
            ),
          ]),
        ],
      ),
      for (final route in AppRouter.router.configuration.routes
          .whereType<GoRoute>()
          .where((r) =>
              r.path == RouteNames.category || r.path == RouteNames.explore))
        GoRoute(path: route.path, name: route.name, builder: route.builder),
      GoRoute(
        path: RouteNames.salonDetails,
        name: RouteNames.salonDetails,
        builder: (_, state) => _stub(
            'salon details: ${(state.extra as Map?)?['salonName'] ?? '?'}'),
      ),
      GoRoute(
        path: RouteNames.salonSearch,
        name: RouteNames.salonSearch,
        builder: (_, __) => _stub('salon search'),
      ),
      GoRoute(
        path: '/wallet',
        name: RouteNames.wallet,
        builder: (_, __) => _stub('wallet'),
      ),
    ],
    for (final route in AppRouter.router.configuration.routes
        .whereType<GoRoute>()
        .where((r) =>
            _realRoutes.contains(r.path) || r.path.startsWith('/launch/')))
      GoRoute(
        path: route.path,
        name: route.name,
        // No transition: it would never finish while animations are frozen.
        pageBuilder: (context, state) => NoTransitionPage(
          child: ValueListenableBuilder(
            valueListenable: _mode,
            builder: (context, mode, child) =>
                TickerMode(enabled: !mode.freeze, child: child!),
            child: route.builder!(context, state),
          ),
        ),
      ),
    for (final path in [if (!_discovery) RouteNames.home, _blank])
      GoRoute(
        path: path,
        pageBuilder: (_, __) => NoTransitionPage(
          child: Scaffold(body: Center(child: Text('E2E stub $path'))),
        ),
      ),
    // Login's legal links push these by name.
    for (final name in [RouteNames.termsConditions, RouteNames.privacyPolicy])
      GoRoute(
        path: '/$name',
        name: name,
        builder: (_, __) =>
            Scaffold(body: Center(child: Text('E2E stub $name'))),
      ),
    GoRoute(
      path: LocationPickerHost.path,
      pageBuilder: (_, __) =>
          const NoTransitionPage(child: LocationPickerHost()),
    ),
    GoRoute(
      path: PermissionPromptsHost.path,
      pageBuilder: (_, __) =>
          const NoTransitionPage(child: PermissionPromptsHost()),
    ),
  ],
);

class LaunchHarness extends StatelessWidget {
  const LaunchHarness({super.key});

  @override
  Widget build(BuildContext context) {
    // Mirrors MyApp in lib/main.dart.
    return MultiBlocProvider(
      providers: [
        BlocProvider<CategoryBloc>.value(value: sl<CategoryBloc>()),
        BlocProvider<FavoritesBloc>.value(value: sl<FavoritesBloc>()),
        BlocProvider<HomeBloc>.value(value: sl<HomeBloc>()),
        BlocProvider<ProfileBloc>(create: (_) => sl<ProfileBloc>()),
      ],
      child: MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _theme),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) => ScreenUtilInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (context, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: theme.themeMode,
            routerConfig: _router,
            builder: (context, child) => ValueListenableBuilder(
              valueListenable: _mode,
              builder: (context, mode, _) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: mode.insets,
                  viewPadding: mode.insets,
                  textScaler: TextScaler.linear(mode.textScale),
                ),
                child: child!,
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
