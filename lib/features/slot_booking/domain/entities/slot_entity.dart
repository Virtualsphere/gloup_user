/// Domain entity for time slot
class SlotEntity {
  final int salonId;
  final String time;
  final String status; // "available", "booked", or "blocked"
  final String? endTime;
  final int capacity;
  final int remaining;
  final bool fillingFast;

  const SlotEntity({
    required this.salonId,
    required this.time,
    required this.status,
    this.endTime,
    this.capacity = 1,
    this.remaining = 1,
    this.fillingFast = false,
  });

  /// Check if slot is available
  bool get isAvailable => status.toLowerCase() == 'available';

  /// Check if slot is booked
  bool get isBooked => status.toLowerCase() == 'booked';

  /// Check if slot is blocked (partner block or holiday)
  bool get isBlocked => status.toLowerCase() == 'blocked';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SlotEntity &&
          runtimeType == other.runtimeType &&
          time == other.time &&
          status == other.status;

  @override
  int get hashCode => time.hashCode ^ status.hashCode;
}
