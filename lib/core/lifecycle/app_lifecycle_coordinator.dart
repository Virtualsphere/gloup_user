import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:tressy/core/network/connectivity_status.dart';
import 'package:tressy/core/router/salon_links.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/core/services/attribution_service.dart';
import 'package:tressy/core/services/firebase_notification_service.dart';
import 'package:tressy/core/services/force_update_service.dart';
import 'package:tressy/core/services/presence_heartbeat_service.dart';
import 'package:tressy/core/services/user_location_sync_service.dart';
import 'package:tressy/core/utils/local_storage_service.dart';

/// Callbacks notified by [AppLifecycleCoordinator] for unit testing or custom
/// lifecycle subscribers without registering extra [WidgetsBindingObserver]s.
abstract interface class LifecycleServiceDelegate {
  void onResumed(Duration? awayDuration);
  void onBackgrounded();
  void onConnectivityRestored();
  Future<void> onForceUpdateCheck({required bool force});
}

class _DefaultLifecycleServiceDelegate implements LifecycleServiceDelegate {
  const _DefaultLifecycleServiceDelegate();

  @override
  void onResumed(Duration? awayDuration) {
    PresenceHeartbeatService.instance.onAppResumed();
    UserLocationSyncService.instance.onAppResumed();
    AppAnalyticsService.instance.onAppResumed();
  }

  @override
  void onBackgrounded() {
    AppAnalyticsService.instance.onAppBackgrounded();
    PresenceHeartbeatService.instance.onAppBackgrounded();
    UserLocationSyncService.instance.onAppBackgrounded();
  }

  @override
  void onConnectivityRestored() {
    if (LocalStorageService.isLoggedIn) {
      PresenceHeartbeatService.instance.onConnectivityRestored();
      unawaited(AttributionService.onUserLogin());
      unawaited(AppAnalyticsService.instance.flush());
    }
  }

  @override
  Future<void> onForceUpdateCheck({required bool force}) =>
      ForceUpdateService.checkAndForceUpdate(force: force);
}

/// Centralized OS & runtime lifecycle coordinator for the application.
///
/// Replaces scattered [WidgetsBindingObserver] registrations across services so:
/// 1. Only ONE observer handles `resumed -> inactive -> hidden -> paused -> detached`.
/// 2. Background transitions (`hidden` + `paused` + `detached`) coalesce into a
///    single background event, preventing duplicate offline pings, duplicate
///    analytics `screen_view` flushes, and background GPS stream leaks.
/// 3. Network connectivity restoration triggers analytics/presence catch-up.
/// 4. Deep-link stream subscriptions are managed and disposed cleanly.
class AppLifecycleCoordinator with WidgetsBindingObserver {
  AppLifecycleCoordinator._();

  static final AppLifecycleCoordinator instance = AppLifecycleCoordinator._();

  bool _initialized = false;
  bool _backgroundServicesStarted = false;
  bool _observerAttached = false;
  bool _isBackgrounded = false;
  bool _isConnected = true;
  DateTime? _backgroundedAt;
  AppLifecycleState _currentState = AppLifecycleState.resumed;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<Uri>? _deepLinkSub;

  LifecycleServiceDelegate _delegate = const _DefaultLifecycleServiceDelegate();

  AppLifecycleState get currentState => _currentState;
  bool get isInForeground => !_isBackgrounded;
  bool get isInitialized => _initialized;

  /// Attach the single app-level [WidgetsBindingObserver] safely (idempotent).
  void initialize({
    LifecycleServiceDelegate? delegate,
    bool attachObserver = true,
  }) {
    if (delegate != null) {
      _delegate = delegate;
    }
    if (_initialized) return;
    _initialized = true;
    _isBackgrounded = false;
    _currentState = AppLifecycleState.resumed;

    if (attachObserver && !_observerAttached) {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    }
  }

  /// Start non-blocking runtime listeners (connectivity, deep links, push,
  /// analytics, presence, location sync, and cold-launch update check).
  ///
  /// Called once after pre-frame DI initialization / first frame scheduling so
  /// network/GPS/Play retries never block `runApp()`.
  Future<void> startBackgroundServices({
    Stream<List<ConnectivityResult>>? connectivityStream,
    bool enablePlatformPlugins = true,
  }) async {
    if (_backgroundServicesStarted) return;
    _backgroundServicesStarted = true;

    if (enablePlatformPlugins) {
      await AppAnalyticsService.initialize();
      unawaited(AttributionService.initialize());
      await FirebaseNotificationService.initialize();
      unawaited(PresenceHeartbeatService.initialize());
      unawaited(UserLocationSyncService.initialize());

      _deepLinkSub ??= AppLinks().uriLinkStream.listen(
        (uri) {
          debugPrint('App Link Received: $uri');
          SalonLinks.handle(uri);
        },
        onError: (Object error) => debugPrint('App Link Error: $error'),
      );
    }

    final stream = connectivityStream ?? Connectivity().onConnectivityChanged;
    await _connectivitySub?.cancel();
    _connectivitySub = stream.listen(_onConnectivityChanged);
  }

  /// Invoked after the first UI frame renders to run deferred foreground checks.
  void onFirstFrameRendered() {
    unawaited(_delegate.onForceUpdateCheck(force: true));
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    final nowConnected = hasActiveConnectivity(results);
    final restored = !_isConnected && nowConnected;
    _isConnected = nowConnected;

    if (restored && isInForeground) {
      _delegate.onConnectivityRestored();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _currentState = state;
    switch (state) {
      case AppLifecycleState.resumed:
        if (_isBackgrounded) {
          _isBackgrounded = false;
          final awayDuration = _backgroundedAt == null
              ? null
              : DateTime.now().difference(_backgroundedAt!);
          _backgroundedAt = null;
          _delegate.onResumed(awayDuration);
          unawaited(_delegate.onForceUpdateCheck(force: false));
        }
      case AppLifecycleState.inactive:
        // Transient interruptions (e.g. OS dialog, permission sheet, UPI overlay)
        // must not immediately mark the user offline or flush screen sessions.
        break;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        if (!_isBackgrounded) {
          _isBackgrounded = true;
          _backgroundedAt = DateTime.now();
          _delegate.onBackgrounded();
        }
        if (state == AppLifecycleState.detached) {
          unawaited(dispose());
        }
    }
  }

  Future<void> dispose() async {
    if (_observerAttached) {
      WidgetsBinding.instance.removeObserver(this);
      _observerAttached = false;
    }
    await _connectivitySub?.cancel();
    _connectivitySub = null;
    await _deepLinkSub?.cancel();
    _deepLinkSub = null;
    _initialized = false;
    _backgroundServicesStarted = false;
  }

  @visibleForTesting
  void simulateConnectivityForTest(List<ConnectivityResult> results) =>
      _onConnectivityChanged(results);

  @visibleForTesting
  Future<void> resetForTesting() async {
    await dispose();
    _isBackgrounded = false;
    _isConnected = true;
    _backgroundedAt = null;
    _currentState = AppLifecycleState.resumed;
    _delegate = const _DefaultLifecycleServiceDelegate();
  }
}
