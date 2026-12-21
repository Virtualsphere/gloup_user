class AppointmentItemEntity {
  final double amount;
  final int serviceId;
  final String serviceName;
  final String serviceDuration;

  /// Price before the salon's own discount (null when the server doesn't send it).
  final double? listAmount;

  /// 'male' / 'female' / 'unisex' when known.
  final String? serviceFor;

  const AppointmentItemEntity({
    required this.amount,
    required this.serviceId,
    required this.serviceName,
    required this.serviceDuration,
    this.listAmount,
    this.serviceFor,
  });
}

class AppointmentEntity {
  final int id;
  final String bookingDate;
  final double totalAmount;
  final double discountedAmount;
  final String appointmentStatus;
  final String slotFrom;
  final String slotTo;
  final int storeId;
  final String salonName;
  final List<String> images;
  final String addressLine1;
  final String addressLine2;
  final String district;
  final String city;
  final String latitude;
  final String longitude;
  final double averageRating;
  final String status; // "upcoming" | "completed" | "cancelled"
  final List<AppointmentItemEntity> items;
  final int? slotId;
  final String? storePhone;
  final String? bookingCode;
  final String? servicePin;
  final double gst;
  final double platformFee;
  final bool isWallet;
  final double walletUsed;
  final String? couponCode;
  final String? paymentId;
  final double userRating;
  final double? refundAmount;
  final String? refundMethod;
  final String? refundStatus;
  final String? cancelReason;
  final bool? refundToWallet;

  const AppointmentEntity({
    required this.id,
    required this.bookingDate,
    required this.totalAmount,
    required this.discountedAmount,
    required this.appointmentStatus,
    required this.slotFrom,
    required this.slotTo,
    required this.storeId,
    required this.salonName,
    required this.images,
    required this.addressLine1,
    required this.addressLine2,
    required this.district,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.averageRating,
    required this.status,
    required this.items,
    this.slotId,
    this.storePhone,
    this.bookingCode,
    this.servicePin,
    this.gst = 0,
    this.platformFee = 3,
    this.isWallet = false,
    this.walletUsed = 0,
    this.couponCode,
    this.paymentId,
    this.userRating = 0,
    this.refundAmount,
    this.refundMethod,
    this.refundStatus,
    this.cancelReason,
    this.refundToWallet,
  });

  String get effectiveBookingCode =>
      (bookingCode != null && bookingCode!.isNotEmpty)
          ? bookingCode!
          : 'GLU-$id';

  String get effectiveServicePin {
    if (servicePin != null && servicePin!.trim().length == 4) {
      return servicePin!.trim();
    }
    return (((id * 7919 + storeId * 104729) % 9000) + 1000).toString();
  }

  double get payableAmount {
    if (totalAmount > 0) return totalAmount;
    final itemsSum = items.fold<double>(0, (s, i) => s + i.amount);
    final computed = itemsSum - discountedAmount + gst + platformFee;
    return computed > 0 ? computed : 0;
  }

  int get totalDurationMinutes {
    var total = 0;
    for (final item in items) {
      final raw = item.serviceDuration.toLowerCase().trim();
      if (raw.isEmpty) continue;
      // The server sends "HH:MM:SS" (e.g. "02:00:00"): read as hours and minutes.
      final clock = RegExp(r'^(\d+):(\d{1,2})(?::\d{1,2})?$').firstMatch(raw);
      if (clock != null) {
        total += (int.parse(clock.group(1)!) * 60) + int.parse(clock.group(2)!);
        continue;
      }
      final hrMatch = RegExp(r'(\d+)\s*(h|hr|hrs|hour|hours)').firstMatch(raw);
      final minMatch = RegExp(r'(\d+)\s*(m|min|mins|minute|minutes)').firstMatch(raw);
      if (hrMatch != null || minMatch != null) {
        total += (int.tryParse(hrMatch?.group(1) ?? '0') ?? 0) * 60;
        total += int.tryParse(minMatch?.group(1) ?? '0') ?? 0;
      } else {
        total += int.tryParse(RegExp(r'\d+').firstMatch(raw)?.group(0) ?? '0') ?? 0;
      }
    }
    return total;
  }

  String get shortAddress {
    final parts = [addressLine1, district, city]
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    return parts.join(', ');
  }
}
