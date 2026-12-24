import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tressy/core/constants/keys.dart';
import 'package:tressy/core/utils/access_token_migration.dart';

/// Service for managing local storage.
///
/// Non-sensitive flags use [SharedPreferences]. The auth access token uses
/// [FlutterSecureStorage] (Keychain / EncryptedSharedPreferences).
class LocalStorageService {
  LocalStorageService._();

  static const String _keyOnboardingCompleted = 'onboarding_completed';
  static const String _keyFirstOpenCompleted = 'first_open_completed';
  static const String _keyIsLoggedIn = 'is_logged_in';
  static const String _legacyAccessTokenKey = 'access_token';
  static const String _secureAccessTokenKey = 'access_token';

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static SharedPreferences? _preferences;
  static String? _cachedAccessToken;
  static bool _accessTokenCacheReady = false;

  /// Incremented whenever auth tokens or login state mutate so mounted
  /// widgets (e.g. persistent tabs) can react immediately.
  static final ValueNotifier<int> authRevision = ValueNotifier<int>(0);

  static void _notifyAuthChanged() {
    authRevision.value++;
  }

  /// Initialize preferences, migrate any legacy token, and warm the token cache.
  static Future<void> init() async {
    _preferences = await SharedPreferences.getInstance();
    await _migrateLegacyAccessTokenIfNeeded();
    await _refreshAccessTokenCache();
    _notifyAuthChanged();
  }

  /// Check if preferences are initialized.
  static SharedPreferences get _prefs {
    if (_preferences == null) {
      throw Exception(
        'LocalStorageService not initialized. Call init() first.',
      );
    }
    return _preferences!;
  }

  // Onboarding
  static bool get hasCompletedOnboarding =>
      _prefs.getBool(_keyOnboardingCompleted) ?? false;

  static Future<void> setOnboardingCompleted(bool value) async {
    await _prefs.setBool(_keyOnboardingCompleted, value);
  }

  // First open launch
  static bool get hasCompletedFirstOpen =>
      _prefs.getBool(_keyFirstOpenCompleted) ?? false;

  static Future<void> setFirstOpenCompleted(bool value) async {
    await _prefs.setBool(_keyFirstOpenCompleted, value);
  }

  // Authentication
  static bool get isLoggedIn => _prefs.getBool(_keyIsLoggedIn) ?? false;

  /// Set when the user skips login; launches then go straight to Home.
  static const String guestModeKey = 'guest_mode_chosen';
  static bool get choseGuestMode => _prefs.getBool(guestModeKey) ?? false;

  static Future<void> setLoggedIn(bool value) async {
    await _prefs.setBool(_keyIsLoggedIn, value);
    _notifyAuthChanged();
  }

  /// True when an access token is cached in memory (and Preferences exist if initialized).
  static bool get hasActiveToken =>
      _cachedAccessToken != null && _cachedAccessToken!.isNotEmpty;

  // Token management (secure storage + in-memory cache for sync reads)
  static String? get accessToken {
    if (!_accessTokenCacheReady) return null;
    return _cachedAccessToken;
  }

  static Future<void> setAccessToken(String token) async {
    await _secureStorage.write(key: _secureAccessTokenKey, value: token);
    _cachedAccessToken = token;
    _accessTokenCacheReady = true;
    await _prefs.remove(_legacyAccessTokenKey);
    _notifyAuthChanged();
  }

  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: _secureAccessTokenKey);
    _cachedAccessToken = null;
    _accessTokenCacheReady = true;
    await _prefs.remove(_legacyAccessTokenKey);
    _notifyAuthChanged();
  }

  /// Clear user/session state on logout, deletion, or 401 expiry while
  /// preserving device/install state (onboarding, first-open, saved location,
  /// attribution sent, permission prompt history, offline analytics queue).
  static Future<void> clearSession() async {
    await _secureStorage.delete(key: _secureAccessTokenKey);
    _cachedAccessToken = null;
    _accessTokenCacheReady = true;
    await _prefs.remove(_legacyAccessTokenKey);
    await _prefs.remove(_keyIsLoggedIn);
    await _prefs.remove(guestModeKey);
    await _prefs.remove(Keys.userName);
    await _prefs.remove('selected_gender');
    await _prefs.remove(_keyDismissedPendingReviews);
    await _prefs.remove(_keyReadNotificationIds);
    await _prefs.remove('bookings_offline_cache_v1');
    await _prefs.remove('pending_payment_bookings_v1');
    final anniversaryKeys = _prefs
        .getKeys()
        .where((key) => key.startsWith('user_anniversary_'))
        .toList();
    for (final key in anniversaryKeys) {
      await _prefs.remove(key);
    }
    _notifyAuthChanged();
  }

  /// Clear all data (full reset).
  static Future<void> clearAll() async {
    await _prefs.clear();
    await _secureStorage.delete(key: _secureAccessTokenKey);
    _cachedAccessToken = null;
    _accessTokenCacheReady = true;
    _notifyAuthChanged();
  }

  // Generic methods (SharedPreferences only)
  static Future<void> setString(String key, String value) async {
    await _prefs.setString(key, value);
  }

  static String? getString(String key) {
    return _prefs.getString(key);
  }

  static Future<void> setBool(String key, bool value) async {
    await _prefs.setBool(key, value);
  }

  static bool? getBool(String key) {
    return _prefs.getBool(key);
  }

  static Future<void> setInt(String key, int value) async {
    await _prefs.setInt(key, value);
  }

  static int? getInt(String key) {
    return _prefs.getInt(key);
  }

  static Future<void> setDouble(String key, double value) async {
    await _prefs.setDouble(key, value);
  }

  static double? getDouble(String key) {
    return _prefs.getDouble(key);
  }

  static Future<void> remove(String key) async {
    await _prefs.remove(key);
  }

  /// Appointment IDs for which the home review prompt was dismissed ("Not Now").
  static const String _keyDismissedPendingReviews =
      'dismissed_pending_review_appointment_ids';

  static Set<int> getDismissedPendingReviewAppointmentIds() {
    final raw = _prefs.getString(_keyDismissedPendingReviews);
    if (raw == null || raw.isEmpty) return <int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <int>{};
      return decoded
          .map((e) => e is num ? e.toInt() : int.tryParse(e.toString()))
          .whereType<int>()
          .toSet();
    } catch (_) {
      return <int>{};
    }
  }

  static Future<void> dismissPendingReviewAppointment(int appointmentId) async {
    final ids = getDismissedPendingReviewAppointmentIds()..add(appointmentId);
    await _prefs.setString(
      _keyDismissedPendingReviews,
      jsonEncode(ids.toList()),
    );
  }

  static Future<void> clearDismissedPendingReviews() async {
    await _prefs.remove(_keyDismissedPendingReviews);
  }

  static const String _keyReadNotificationIds = 'read_notification_ids';
  static const String _keyPreferredLanguage = 'preferred_language';

  static Set<String> getReadNotificationIds() {
    final raw = _prefs.getString(_keyReadNotificationIds);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>{};
      return decoded.map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> markNotificationsRead(Iterable<String> ids) async {
    final current = getReadNotificationIds()..addAll(ids);
    await _prefs.setString(
      _keyReadNotificationIds,
      jsonEncode(current.toList()),
    );
  }

  static String getPreferredLanguage() {
    return _prefs.getString(_keyPreferredLanguage) ?? 'English';
  }

  static Future<void> setPreferredLanguage(String language) async {
    await _prefs.setString(_keyPreferredLanguage, language);
  }

  static String getAnniversary(int userId) {
    if (userId <= 0) return '';
    return _prefs.getString('user_anniversary_$userId') ?? '';
  }

  static Future<void> setAnniversary(int userId, String value) async {
    if (userId <= 0) return;
    if (value.trim().isEmpty) {
      await _prefs.remove('user_anniversary_$userId');
    } else {
      await _prefs.setString('user_anniversary_$userId', value.trim());
    }
  }

  static Future<void> _migrateLegacyAccessTokenIfNeeded() async {
    await migrateLegacyAccessToken(
      legacyToken: _prefs.getString(_legacyAccessTokenKey),
      readSecure: () => _secureStorage.read(key: _secureAccessTokenKey),
      writeSecure: (token) =>
          _secureStorage.write(key: _secureAccessTokenKey, value: token),
      removeLegacy: () => _prefs.remove(_legacyAccessTokenKey),
    );
  }

  static Future<void> _refreshAccessTokenCache() async {
    _cachedAccessToken = await _secureStorage.read(key: _secureAccessTokenKey);
    _accessTokenCacheReady = true;
  }
}
