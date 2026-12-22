import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/router/root_back_handler.dart';
import 'package:tressy/shared/widgets/main_scaffold.dart';

/// The phone Back button across the bottom tabs and pages pushed over them,
/// with the same wiring as AppRouter (root key + RootBackHandler + MainScaffold).
void main() {
  late GlobalKey<NavigatorState> rootKey;
  late GoRouter router;
  late int appExits;
  bool? frameworkHandlesBack;

  setUp(() {
    appExits = 0;
    frameworkHandlesBack = null;
    rootKey = GlobalKey<NavigatorState>();
    final handler = RootBackHandler(rootKey)..attach();
    addTearDown(() => WidgetsBinding.instance.removeObserver(handler));

    Widget page(String name) => Scaffold(
          body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('page:$name'),
              TextButton(
                onPressed: () =>
                    router.push('/details', extra: name),
                child: const Text('open details'),
              ),
            ]),
          ),
        );

    router = GoRouter(
      navigatorKey: rootKey,
      initialLocation: '/home',
      observers: [handler],
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => MainScaffold(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/home', builder: (_, __) => page('home')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/bookings', builder: (_, __) => page('bookings')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/favorites', builder: (_, __) => page('favorites')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/profile', builder: (_, __) => page('profile')),
            ]),
          ],
        ),
        GoRoute(
          path: '/details',
          builder: (_, state) => Scaffold(body: Text('details:${state.extra}')),
        ),
      ],
    );
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') appExits++;
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          frameworkHandlesBack = call.arguments as bool;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp.router(
        routerConfig: router,
        onNavigationNotification: RootBackHandler.onNavigationNotification,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('Back from Favorites goes to Home, then leaves the app',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('page:favorites'), findsOneWidget);

    await back(tester);
    expect(find.text('page:home'), findsOneWidget);
    expect(appExits, 0);

    await back(tester);
    expect(appExits, 1);
  });

  testWidgets('Back returns along the tabs that were visited', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(find.text('page:bookings'), findsOneWidget);

    await back(tester);
    expect(find.text('page:profile'), findsOneWidget);
    expect(appExits, 0);
  });

  testWidgets('Back from a page opened over Favorites returns to Favorites',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open details'));
    await tester.pumpAndSettle();
    expect(find.text('details:favorites'), findsOneWidget);

    await back(tester);
    expect(find.text('page:favorites'), findsOneWidget);
    expect(appExits, 0);
  });

  testWidgets(
      'Android predictive back: the framework owns Back on every tab but a clean Home',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpApp(tester);
    // Clean Home: the system may close the app.
    expect(frameworkHandlesBack, isNot(true));

    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    // Otherwise the system would close the app before our handler runs.
    expect(frameworkHandlesBack, isTrue);

    await back(tester);
    expect(find.text('page:home'), findsOneWidget);
    expect(frameworkHandlesBack, isNot(true));
    debugDefaultTargetPlatformOverride = null;
  });
}
