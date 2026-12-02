/// Web-only entry point for the Playwright launch-flow suite. Never shipped:
/// the app's entry point is lib/main.dart.
///
/// Runs the real launch routes, AppLaunchFlowPage, AppLaunchBloc, repository,
/// theme, and DI. Only what cannot run in a browser is replaced: Firebase
/// startup is skipped, AuthInterceptor is bypassed (it reads dart:io Platform),
/// and the destination pages (/login, /home) are stubs.
///
/// Talks to support/launch-app.ts through two globals:
///   __gloup            {platform, errors: [{message, view}], log, ready}
///   __gloupShow(json)  switch screen and mode without reloading the page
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
import 'package:tressy/core/router/app_router.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/theme/app_theme.dart';
import 'package:tressy/core/theme/theme_provider.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/app_launch/presentation/bloc/app_launch_event.dart';
import 'package:tressy/features/app_launch/presentation/bloc/app_launch_state.dart';

const _blank = '/e2e-blank';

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
    'ready': _ready,
  }.jsify();
}

/// Which AppLaunch...View an overflow happened in, or '' if none.
String _launchViewOf(FlutterErrorDetails details) {
  var view = '';
  for (final node in details.informationCollector?.call() ?? const []) {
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
  _router.go(json['path'] as String);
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

  await LocalStorageService.init();
  await initializeDependencies();
  sl.unregister<DioClient>();
  sl.registerLazySingleton<DioClient>(
    () => DioClient(
      authInterceptor: _BrowserAuthInterceptor(),
      loggerInterceptor: sl(),
    ),
  );

  globalContext['__gloupShow'] =
      ((JSString request) => _show(request.toDart).toJS).toJS;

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

final GoRouter _router = GoRouter(
  routes: [
    for (final route in AppRouter.router.configuration.routes
        .whereType<GoRoute>()
        .where((r) =>
            r.path == RouteNames.splash || r.path.startsWith('/launch/')))
      GoRoute(
        path: route.path,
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
    for (final path in [RouteNames.login, RouteNames.home, _blank])
      GoRoute(
        path: path,
        pageBuilder: (_, __) => NoTransitionPage(
          child: Scaffold(body: Center(child: Text('E2E stub $path'))),
        ),
      ),
  ],
);

class LaunchHarness extends StatelessWidget {
  const LaunchHarness({super.key});

  @override
  Widget build(BuildContext context) {
    // Mirrors MyApp in lib/main.dart.
    return ChangeNotifierProvider.value(
      value: _theme,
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
    );
  }
}
