import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/core/services/attribution_service.dart';
import 'package:tressy/core/services/firebase_notification_service.dart';
import 'package:tressy/core/services/presence_heartbeat_service.dart';
import 'package:tressy/core/services/user_location_sync_service.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';

/// Why the current authenticated session ended.
enum SessionEndReason {
  logout,
  accountDeleted,
  sessionExpired,
}

typedef AsyncVoidCallback = Future<void> Function();

/// Centralized coordinator for login, logout, account deletion, and 401 expiry.
///
/// Ensures:
/// - Background services (`PresenceHeartbeatService`, `UserLocationSyncService`,
///   `FirebaseNotificationService`, `AttributionService`, `AppAnalyticsService`)
///   start/stop consistently across all login/logout paths.
/// - User-scoped singleton BLoCs (`FavoritesBloc`, `AppointmentsBloc`,
///   `ProfileBloc`) are reset on session termination so Account B never sees
///   Account A's cached state.
/// - Simultaneous 401 responses coalesce into a single session teardown.
class SessionLifecycleManager {
  SessionLifecycleManager._();

  static final SessionLifecycleManager instance = SessionLifecycleManager._();

  /// Increments on every completed login/logout transition so pages with
  /// per-session guards (e.g. pending-review prompt) know to reset cleanly.
  final ValueNotifier<int> sessionEpoch = ValueNotifier<int>(0);

  bool _endingSession = false;

  @visibleForTesting
  AsyncVoidCallback? onAfterSessionClearedForTest;

  @visibleForTesting
  VoidCallback? onLoginHooksForTest;

  /// Invoked from `AuthSessionManager.onSessionExpired` on `sessionExpired`.
  static AsyncVoidCallback? onSessionExpiredRedirect;

  /// Call right after persisting the new token & `isLoggedIn = true`.
  Future<void> onUserLoggedIn({bool refreshUserBlocs = true}) async {
    sessionEpoch.value++;

    if (onLoginHooksForTest != null) {
      onLoginHooksForTest!.call();
      return;
    }

    unawaited(PresenceHeartbeatService.onUserLogin());
    unawaited(UserLocationSyncService.onUserLogin());
    unawaited(FirebaseNotificationService.onUserLogin());
    unawaited(AttributionService.onUserLogin());
    unawaited(AppAnalyticsService.instance.flush());

    if (refreshUserBlocs) {
      _refreshUserScopedBlocs();
    }
  }

  /// Ends the active user session cleanly for logout, deletion, or 401 expiry.
  Future<void> endSession({required SessionEndReason reason}) async {
    if (_endingSession) return;
    _endingSession = true;

    try {
      sessionEpoch.value++;

      if (onAfterSessionClearedForTest != null) {
        await LocalStorageService.clearSession();
        _resetUserScopedBlocs(resetProfile: reason == SessionEndReason.sessionExpired);
        await onAfterSessionClearedForTest!();
        return;
      }

      if (reason == SessionEndReason.logout) {
        // Flush queued analytics while the token is still valid.
        await AppAnalyticsService.instance.flush();
        await PresenceHeartbeatService.onUserLogout();
      } else {
        await PresenceHeartbeatService.instance.stop(markOffline: false);
      }

      await UserLocationSyncService.onUserLogout();
      FirebaseNotificationService.clearPendingLaunchMessage();
      await LocalStorageService.clearSession();

      // ProfileBloc itself emits ProfileLoggedOut/ProfileDeleted when triggered
      // via explicit user action; only reset ProfileBloc directly on 401 expiry
      // (unless already reset elsewhere).
      _resetUserScopedBlocs(
        resetProfile: reason == SessionEndReason.sessionExpired,
      );

      if (reason == SessionEndReason.sessionExpired) {
        final callback = onSessionExpiredRedirect;
        if (callback != null) {
          await callback();
        }
      }
    } finally {
      _endingSession = false;
    }
  }

  void _refreshUserScopedBlocs() {
    if (sl.isRegistered<ProfileBloc>()) {
      sl<ProfileBloc>().add(const GetProfileEvent());
    }
    if (sl.isRegistered<FavoritesBloc>()) {
      sl<FavoritesBloc>().add(const LoadFavoritesEvent());
    }
    if (sl.isRegistered<AppointmentsBloc>()) {
      sl<AppointmentsBloc>().add(const LoadAppointmentsEvent());
    }
  }

  void _resetUserScopedBlocs({required bool resetProfile}) {
    if (sl.isRegistered<FavoritesBloc>()) {
      sl<FavoritesBloc>().add(const ResetFavoritesEvent());
    }
    if (sl.isRegistered<AppointmentsBloc>()) {
      sl<AppointmentsBloc>().add(const ResetAppointmentsEvent());
    }
    if (resetProfile && sl.isRegistered<ProfileBloc>()) {
      sl<ProfileBloc>().add(const ResetProfileEvent());
    }
  }
}
