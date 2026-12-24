import 'package:flutter/foundation.dart';

/// Links that point at one salon: `https://api.v1.gloup.in/download?salon=12`.
/// The link opens the Play Store when the app is missing and the salon page
/// when it is installed.
abstract final class SalonLinks {
  static const String _base = 'https://api.v1.gloup.in/download';

  /// A salon opened from a link, waiting for the Home page to show it.
  static final ValueNotifier<String?> pending = ValueNotifier<String?>(null);

  static String urlFor(Object salonId) => Uri.parse(_base)
      .replace(queryParameters: {'salon': '$salonId'}).toString();

  static String? salonIdFrom(Uri uri) {
    final id = uri.queryParameters['salon']?.trim();
    return (id == null || id.isEmpty) ? null : id;
  }

  /// Remembers the salon of an incoming link; returns false for other links.
  static bool handle(Uri uri) {
    final id = salonIdFrom(uri);
    if (id == null) return false;
    pending.value = id;
    return true;
  }

  /// Takes the waiting salon (once).
  static String? take() {
    final id = pending.value;
    pending.value = null;
    return id;
  }
}
