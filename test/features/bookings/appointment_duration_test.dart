import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';

AppointmentEntity _appointment(List<String> durations) => AppointmentEntity(
      id: 1,
      bookingDate: '2026-12-20',
      totalAmount: 100,
      discountedAmount: 0,
      appointmentStatus: 'booked',
      slotFrom: '11:30:00',
      slotTo: '12:00:00',
      storeId: 1,
      salonName: 'Salon',
      images: const [],
      addressLine1: '',
      addressLine2: '',
      district: '',
      city: '',
      latitude: '0',
      longitude: '0',
      averageRating: 0,
      status: 'upcoming',
      items: [
        for (final d in durations)
          AppointmentItemEntity(
            amount: 1,
            serviceId: 1,
            serviceName: 'Service',
            serviceDuration: d,
          ),
      ],
    );

void main() {
  test('reads server HH:MM:SS durations as hours and minutes', () {
    expect(_appointment(['00:45:00', '02:00:00']).totalDurationMinutes, 165);
  });

  test('still reads "45 min" and "1 hr 30 min" style durations', () {
    expect(_appointment(['45 min', '1 hr 30 min']).totalDurationMinutes, 135);
  });
}
