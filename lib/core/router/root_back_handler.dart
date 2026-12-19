import 'package:flutter/material.dart';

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
    if (_pushed.isEmpty || navigator == null) return false;
    await navigator.maybePop();
    return true;
  }
}
