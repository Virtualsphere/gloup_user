import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/router/app_router.dart';
import 'package:tressy/core/router/notification_routes.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/firebase_notification_service.dart'
    show decodeNotificationPayload;

void main() {
  group('NotificationRoutes.resolve', () {
    test('returns null for empty data', () {
      expect(NotificationRoutes.resolve({}), isNull);
    });

    test('maps booking type to bookings tab', () {
      final target = NotificationRoutes.resolve({'type': 'booking'});
      expect(target?.location, RouteNames.bookings);
      expect(target?.extra, isNull);
    });

    test('maps salon type with store_id to salon details', () {
      final target = NotificationRoutes.resolve({
        'type': 'salon',
        'store_id': '42',
        'salon_name': 'Glow Spa',
      });

      expect(target?.location, RouteNames.salonDetails);
      expect(target?.extra, isA<Map<String, dynamic>>());
      expect((target!.extra! as Map)['salonId'], '42');
      expect((target.extra! as Map)['salonName'], 'Glow Spa');
    });

    test('maps direct route path', () {
      final target = NotificationRoutes.resolve({'route': '/wallet'});
      expect(target?.location, '/wallet');
    });

    test('maps promotion type to home', () {
      final target = NotificationRoutes.resolve({'type': 'promotion'});
      expect(target?.location, RouteNames.home);
    });

    test('maps category type with metadata', () {
      final target = NotificationRoutes.resolve({
        'type': 'category',
        'category_name': 'Hair',
        'category_index': '2',
      });

      expect(target?.location, RouteNames.category);
      expect((target!.extra! as Map)['categoryName'], 'Hair');
      expect((target.extra! as Map)['categoryIndex'], 2);
    });

    test('defaults unknown type to home', () {
      final target = NotificationRoutes.resolve({'type': 'unknown_event'});
      expect(target?.location, RouteNames.home);
    });
  });

  group('decodeNotificationPayload', () {
    test('decodes JSON notification payload for local tap', () {
      final data = decodeNotificationPayload(
        '{"type":"booking","appointment_id":"99"}',
      );
      expect(data['type'], 'booking');
      expect(data['appointment_id'], '99');
    });
  });

  group('Extended notification & router guard coverage', () {
    test('resolves notifications, reviews, support, saved_guests, edit_profile',
        () {
      expect(
        NotificationRoutes.resolve({'type': 'notifications'})?.location,
        '/notifications',
      );
      expect(
        NotificationRoutes.resolve({'type': 'rate_visit'})?.location,
        '/reviews',
      );
      expect(
        NotificationRoutes.resolve({'type': 'support'})?.location,
        '/support',
      );
      expect(
        NotificationRoutes.resolve({'type': 'saved_guests'})?.location,
        '/saved-guests',
      );
      expect(
        NotificationRoutes.resolve({'route': 'edit_profile'})?.location,
        '/profile',
      );
    });

    testWidgets(
        'navigateFromData anchors on Home before pushing detail route from launch',
        (tester) async {
      final router = GoRouter(
        initialLocation: RouteNames.splash,
        routes: [
          GoRoute(
            path: RouteNames.splash,
            builder: (_, __) => const Scaffold(body: Text('Splash')),
          ),
          GoRoute(
            path: RouteNames.home,
            builder: (_, __) => const Scaffold(body: Text('Home')),
          ),
          GoRoute(
            path: '/wallet',
            builder: (_, __) => const Scaffold(body: Text('Wallet')),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(find.text('Splash'), findsOneWidget);

      NotificationRoutes.navigateFromData(router, {'type': 'wallet'});
      await tester.pumpAndSettle();
      expect(find.text('Wallet'), findsOneWidget);

      // Popping from Wallet must return to Home, not Splash.
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);

      router.dispose();
    });

    test('AppRouter.guardRedirect protects account/checkout routes only', () {
      expect(
        AppRouter.guardRedirect(
          matchedLocation: '/wallet',
          isAuthenticated: false,
        ),
        RouteNames.login,
      );
      expect(
        AppRouter.guardRedirect(
          matchedLocation: '/settings',
          isAuthenticated: false,
        ),
        RouteNames.login,
      );
      expect(
        AppRouter.guardRedirect(
          matchedLocation: RouteNames.reviewConfirm,
          isAuthenticated: false,
        ),
        RouteNames.login,
      );
      expect(
        AppRouter.guardRedirect(
          matchedLocation: '/wallet',
          isAuthenticated: true,
        ),
        isNull,
      );
      // Guest-compatible and public legal/browse routes remain open.
      expect(
        AppRouter.guardRedirect(
          matchedLocation: RouteNames.home,
          isAuthenticated: false,
        ),
        isNull,
      );
      expect(
        AppRouter.guardRedirect(
          matchedLocation: RouteNames.bookings,
          isAuthenticated: false,
        ),
        isNull,
      );
      expect(
        AppRouter.guardRedirect(
          matchedLocation: '/support/privacy_policy',
          isAuthenticated: false,
        ),
        isNull,
      );
    });
  });
}
