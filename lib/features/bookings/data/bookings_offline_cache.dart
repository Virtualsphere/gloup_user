import 'dart:convert';

import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/data/models/appointment_model.dart';

/// The last bookings list the server sent, kept on the phone so My bookings and
/// the service PIN still open without internet (Figma 36 "No internet").
/// Removed on log out with the rest of the session.
abstract final class BookingsOfflineCache {
  static const String storageKey = 'bookings_offline_cache_v1';

  /// Saves the `data` object of `get all appointments`. Never throws.
  static Future<void> save(Map<String, dynamic> data) async {
    try {
      await LocalStorageService.setString(
        storageKey,
        jsonEncode({
          'savedAt': DateTime.now().toIso8601String(),
          'data': data,
        }),
      );
    } catch (_) {
      // Storage not ready (tests) or full: the cache is only a convenience.
    }
  }

  /// The saved lists and when they were saved, or null when nothing is saved.
  static ({Map<String, List<AppointmentModel>> lists, DateTime savedAt})?
      read() {
    try {
      final raw = LocalStorageService.getString(storageKey);
      if (raw == null || raw.isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final data = json['data'] as Map<String, dynamic>;
      List<AppointmentModel> list(String key) => (data[key] as List? ?? [])
          .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
          .toList();
      return (
        lists: {
          'upcoming': list('upcoming'),
          'completed': list('completed'),
          'cancelled': list('cancelled'),
        },
        savedAt: DateTime.tryParse(json['savedAt']?.toString() ?? '') ??
            DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  static bool get hasBookings {
    final saved = read();
    return saved != null && saved.lists.values.any((l) => l.isNotEmpty);
  }
}
