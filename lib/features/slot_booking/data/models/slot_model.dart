import 'package:tressy/features/slot_booking/domain/entities/slot_entity.dart';

/// Data model for time slot
class SlotModel extends SlotEntity {
  const SlotModel({
    required super.salonId,
    required super.time,
    required super.status,
    super.endTime,
    super.capacity = 1,
    super.remaining = 1,
    super.fillingFast = false,
  });

  /// Create SlotModel from JSON
  factory SlotModel.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString() ?? 'available';
    return SlotModel(
      salonId: json['id'] ?? 0,
      time: json['time']?.toString() ?? '',
      status: status,
      endTime: json['to']?.toString(),
      capacity: (json['capacity'] as num?)?.toInt() ?? 1,
      remaining: (json['remaining'] as num?)?.toInt() ??
          (status.toLowerCase() == 'available' ? 1 : 0),
      fillingFast: json['filling_fast'] == true,
    );
  }

  /// Convert SlotModel to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': salonId,
      'time': time,
      'status': status,
      if (endTime != null) 'to': endTime,
      'capacity': capacity,
      'remaining': remaining,
      'filling_fast': fillingFast,
    };
  }

  /// Convert to entity
  SlotEntity toEntity() {
    return SlotEntity(
      salonId: salonId,
      time: time,
      status: status,
      endTime: endTime,
      capacity: capacity,
      remaining: remaining,
      fillingFast: fillingFast,
    );
  }
}
