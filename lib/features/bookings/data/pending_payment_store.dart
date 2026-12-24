import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';

/// A booking Razorpay reported as paid that the server has not confirmed yet.
class PendingPaymentBooking {
  const PendingPaymentBooking({
    required this.orderId,
    required this.storeId,
    required this.salonName,
    required this.bookingDate,
    required this.slotLabel,
    required this.amount,
    required this.savedAt,
  });

  final String orderId;
  final int? storeId;
  final String salonName;

  /// `yyyy-MM-dd`, as sent to the server.
  final String bookingDate;

  /// "Sat, 14 Nov · 5:00 PM".
  final String slotLabel;
  final double amount;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'orderId': orderId,
        'storeId': storeId,
        'salonName': salonName,
        'bookingDate': bookingDate,
        'slotLabel': slotLabel,
        'amount': amount,
        'savedAt': savedAt.toIso8601String(),
      };

  static PendingPaymentBooking? fromJson(Map<String, dynamic> j) {
    final savedAt = DateTime.tryParse(j['savedAt']?.toString() ?? '');
    final orderId = j['orderId']?.toString() ?? '';
    if (savedAt == null || orderId.isEmpty) return null;
    return PendingPaymentBooking(
      orderId: orderId,
      storeId: (j['storeId'] as num?)?.toInt(),
      salonName: j['salonName']?.toString() ?? 'Salon',
      bookingDate: j['bookingDate']?.toString() ?? '',
      slotLabel: j['slotLabel']?.toString() ?? '',
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      savedAt: savedAt,
    );
  }

  /// The confirmed booking in the server's list is this one.
  bool matches(AppointmentEntity a) =>
      a.storeId == storeId &&
      bookingDate.isNotEmpty &&
      a.bookingDate.startsWith(bookingDate);
}

/// Paid-but-unconfirmed bookings, so My bookings can show a "Payment pending"
/// card (Figma 22) instead of nothing while the server confirms the payment.
/// Unpaid checkouts are never saved: only Razorpay's success callback adds one.
abstract final class PendingPaymentStore {
  static const String storageKey = 'pending_payment_bookings_v1';

  /// Confirmation normally takes seconds; after this the card is dropped and
  /// the refund/confirmation follows through support.
  static const Duration keepFor = Duration(hours: 3);

  static final ValueNotifier<List<PendingPaymentBooking>> items =
      ValueNotifier<List<PendingPaymentBooking>>(_read());

  static List<PendingPaymentBooking> _read() {
    try {
      final raw = LocalStorageService.getString(storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final now = DateTime.now();
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => PendingPaymentBooking.fromJson(Map<String, dynamic>.from(e)))
          .whereType<PendingPaymentBooking>()
          .where((p) => now.difference(p.savedAt) < keepFor)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Re-reads the phone's copy (after log in / log out).
  static void reload() => items.value = _read();

  static Future<void> _write(List<PendingPaymentBooking> list) async {
    items.value = List.unmodifiable(list);
    try {
      await LocalStorageService.setString(
        storageKey,
        jsonEncode(list.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<void> add(PendingPaymentBooking booking) => _write([
        ...items.value.where((p) => p.orderId != booking.orderId),
        booking,
      ]);

  static Future<void> remove(String orderId) =>
      _write(items.value.where((p) => p.orderId != orderId).toList());

  /// Drops entries the server now lists as booked, and old ones.
  static Future<void> reconcile(List<AppointmentEntity> upcoming) async {
    final now = DateTime.now();
    final keep = items.value
        .where((p) => now.difference(p.savedAt) < keepFor)
        .where((p) => !upcoming.any(p.matches))
        .toList();
    if (keep.length != items.value.length) await _write(keep);
  }
}
