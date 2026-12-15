import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/utils/local_storage_service.dart';

/// Pings [ApiRoutes.heartbeat] so admin live stats can count this user as active
/// while the app is in the foreground.
///
/// Backend Redis presence TTL is ~90s; interval stays under that with margin.
/// Lifecycle transitions are driven centrally by `AppLifecycleCoordinator`.
class PresenceHeartbeatService {
  PresenceHeartbeatService._();

  static final PresenceHeartbeatService instance = PresenceHeartbeatService._();

  static const Duration _interval = Duration(seconds: 25);

  Timer? _timer;
  bool _started = false;
  bool _inForeground = true;

  /// Start heartbeats without blocking cold start when already logged in.
  static Future<void> initialize() async {
    if (LocalStorageService.isLoggedIn) {
      unawaited(instance.start());
    }
  }

  /// Call right after a successful login (token saved).
  static Future<void> onUserLogin() => instance.start();

  /// Call before clearing the session on logout.
  static Future<void> onUserLogout() => instance.stop(markOffline: true);

  Future<void> start() async {
    if (!LocalStorageService.isLoggedIn) return;
    _started = true;
    _inForeground = true;
    await _setOnline(true);
    _restartTimer();
  }

  Future<void> stop({bool markOffline = true}) async {
    _started = false;
    _timer?.cancel();
    _timer = null;
    if (markOffline) {
      await _setOnline(false);
    }
  }

  /// Triggered once by `AppLifecycleCoordinator` when returning to foreground.
  void onAppResumed() {
    _inForeground = true;
    if (!LocalStorageService.isLoggedIn) return;
    _started = true;
    unawaited(_setOnline(true));
    _restartTimer();
  }

  /// Triggered once per foreground->background transition by `AppLifecycleCoordinator`.
  void onAppBackgrounded() {
    _inForeground = false;
    _timer?.cancel();
    _timer = null;
    if (_started && LocalStorageService.isLoggedIn) {
      unawaited(_setOnline(false));
    }
  }

  /// Re-pings online presence when network connectivity returns in foreground.
  void onConnectivityRestored() {
    if (_inForeground && _started && LocalStorageService.isLoggedIn) {
      unawaited(_setOnline(true));
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) {
      if (_inForeground && _started && LocalStorageService.isLoggedIn) {
        unawaited(_setOnline(true));
      }
    });
  }

  Future<void> _setOnline(bool online) async {
    final accessToken = LocalStorageService.accessToken;
    if (accessToken == null || accessToken.isEmpty) return;

    try {
      await sl<DioClient>().post(
        ApiRoutes.heartbeat,
        data: {
          'online': online,
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
      );
    } catch (e) {
      debugPrint('[Presence] Heartbeat failed (online=$online): $e');
    }
  }
}
