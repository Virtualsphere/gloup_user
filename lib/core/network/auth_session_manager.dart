import 'package:tressy/core/lifecycle/session_lifecycle_manager.dart';

typedef SessionExpiredCallback = Future<void> Function();

/// Coordinates forced logout when the API returns 401 on protected routes.
class AuthSessionManager {
  AuthSessionManager._();

  static SessionExpiredCallback? get onSessionExpired =>
      SessionLifecycleManager.onSessionExpiredRedirect;

  static set onSessionExpired(SessionExpiredCallback? callback) {
    SessionLifecycleManager.onSessionExpiredRedirect = callback;
  }

  static Future<void> handleSessionExpired() =>
      SessionLifecycleManager.instance
          .endSession(reason: SessionEndReason.sessionExpired);
}
