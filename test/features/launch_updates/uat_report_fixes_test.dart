import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/bookings/data/bookings_offline_cache.dart';
import 'package:tressy/features/bookings/data/pending_payment_store.dart';
import 'package:tressy/features/home/presentation/widgets/no_salons_nearby_view.dart';
import 'package:tressy/features/location/domain/location_algorithms.dart';

import '../../helpers/widget_test_helpers.dart';

Map<String, dynamic> _booking(int id, int storeId, String date) => {
      'common_data': {
        'id': id,
        'store_id': storeId,
        'name': 'Glow',
        'booking_date': date,
        'slot_from': '11:30:00',
        'slot_to': '12:15:00',
        'status': 'upcoming',
        'appointment_status': 'booked',
        'service_pin': '8347',
        'images': [],
      },
      'items': [],
    };

void main() {
  setUp(() => initWidgetTestStorage());

  test('offline cache keeps the last bookings list with its PINs', () async {
    expect(BookingsOfflineCache.read(), isNull);
    await BookingsOfflineCache.save({
      'upcoming': [_booking(7, 3, '2026-12-30')],
      'completed': [],
      'cancelled': [],
    });
    final saved = BookingsOfflineCache.read()!;
    expect(
        saved.lists['upcoming']!.single.toEntity().effectiveServicePin, '8347');
    expect(BookingsOfflineCache.hasBookings, isTrue);
  });

  test('payment pending stays until the server lists the booking', () async {
    PendingPaymentStore.reload();
    await PendingPaymentStore.add(PendingPaymentBooking(
      orderId: 'order_1',
      storeId: 3,
      salonName: 'Glow',
      bookingDate: '2026-12-30',
      slotLabel: 'Wed, 30 Dec · 11:30 AM',
      amount: 499,
      savedAt: DateTime.now(),
    ));
    expect(PendingPaymentStore.items.value, hasLength(1));
    await PendingPaymentStore.reconcile(const []);
    expect(PendingPaymentStore.items.value, hasLength(1));

    final confirmed = BookingsOfflineCache.read();
    expect(confirmed, isNull); // unrelated store, fresh prefs
    await BookingsOfflineCache.save({
      'upcoming': [_booking(9, 3, '2026-12-30')],
    });
    final upcoming = BookingsOfflineCache.read()!
        .lists['upcoming']!
        .map((m) => m.toEntity())
        .toList();
    await PendingPaymentStore.reconcile(upcoming);
    expect(PendingPaymentStore.items.value, isEmpty);
  });

  testWidgets('no salons nearby shows areas with salons and both actions',
      (tester) async {
    NearbyLocalityItem? picked;
    var changed = false;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NoSalonsNearbyView(
              area: 'Kolathur',
              city: 'Chennai',
              latitude: 13.12,
              longitude: 80.21,
              onPickArea: (a) => picked = a,
              onChangeLocation: () => changed = true,
              fetchAreas: (_, __) async => const [
                NearbyLocalityItem(
                  area: 'Anna Nagar',
                  city: 'Chennai',
                  displayName: 'Anna Nagar',
                  latitude: 13.08,
                  longitude: 80.21,
                  distanceKm: 3,
                  salonCount: 24,
                ),
                NearbyLocalityItem(
                  area: 'Empty Area',
                  city: 'Chennai',
                  displayName: 'Empty Area',
                  latitude: 13.1,
                  longitude: 80.2,
                  distanceKm: 2,
                  salonCount: 0,
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('No salons here yet'), findsOneWidget);
    expect(find.textContaining("We're not in Kolathur yet"), findsOneWidget);
    expect(find.text('Anna Nagar · 24'), findsOneWidget);
    expect(find.textContaining('Empty Area'), findsNothing);
    await tester.ensureVisible(find.text('Anna Nagar · 24'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anna Nagar · 24'));
    expect(picked?.area, 'Anna Nagar');
    await tester.ensureVisible(find.byKey(const Key('no_salons_change_location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('no_salons_change_location')));
    expect(changed, isTrue);
    await tester.ensureVisible(find.byKey(const Key('no_salons_notify_me')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('no_salons_notify_me')));
    await tester.pump();
    expect(find.text("You're on the list"), findsOneWidget);
  });
}
