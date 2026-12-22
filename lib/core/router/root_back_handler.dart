import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Phone Back button for pages pushed with `Navigator.of(context,
/// rootNavigator: true).push(...)` over the bottom menu.
///
/// go_router sends Back to the deepest navigator it knows about, which is the
/// one inside the bottom menu, so it closed the page *behind* (Select a
/// location) and left the page on top (Add address). This closes the top-most
/// pushed page on the root navigator first.
class RootBackHandler extends NavigatorObserver with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> navigatorKey;
  final List<Route<dynamic>> _pushed = [];

  RootBackHandler(this.navigatorKey);

  /// Set by the bottom-menu scaffold: handles Back on a tab's first page
  /// (returns true), which go_router 13 would otherwise answer by closing the
  /// app.
  static bool Function()? onTabRootBack;

  /// True while Back has somewhere to go inside the bottom menu (any tab but a
  /// clean Home). Set by the bottom-menu scaffold.
  static bool tabBackPending = false;

  /// Pass as `MaterialApp.router(onNavigationNotification: ...)`.
  ///
  /// With Android's predictive back the system closes the app unless Flutter
  /// says it will handle Back. Each Navigator reports on its own ("I have one
  /// page, I can't pop") and the last report wins, so the tab pages' own
  /// handling was overwritten and Back from Bookings or Favorites left the app.
  static bool onNavigationNotification(NavigationNotification notification) {
    SystemNavigator.setFrameworkHandlesBack(
      notification.canHandlePop || tabBackPending,
    );
    return true;
  }

  /// Starts listening for the phone Back button.
  void attach() => WidgetsBinding.instance.addObserver(this);

  // go_router's own pages carry a `Page`; anything else was pushed by hand.
  bool _isPushedByHand(Route<dynamic> route) => route.settings is! Page;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPushedByHand(route)) _pushed.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _pushed.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _pushed.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _pushed.remove(oldRoute);
    if (newRoute != null && _isPushedByHand(newRoute)) _pushed.add(newRoute);
  }

  @override
  Future<bool> didPopRoute() async {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return false;
    if (_pushed.isNotEmpty) {
      await navigator.maybePop();
      return true;
    }
    final router = GoRouter.maybeOf(navigator.context);
    if (router != null && router.canPop()) return false;
    return onTabRootBack?.call() ?? false;
  }
}
