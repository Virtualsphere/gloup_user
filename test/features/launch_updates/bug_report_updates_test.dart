import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/router/salon_links.dart';
import 'package:tressy/core/router/tab_events.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/directions/data/route_service.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';
import 'package:tressy/features/home/presentation/widgets/home_upcoming_booking_banner.dart';
import 'package:tressy/features/home/presentation/widgets/salon_list_header.dart';

AppointmentEntity _at(DateTime start) => AppointmentEntity(
      id: 1,
      bookingDate:
          '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}',
      totalAmount: 100,
      discountedAmount: 0,
      appointmentStatus: 'booked',
      slotFrom:
          '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}:00',
      slotTo: '23:59:00',
      storeId: 2,
      salonName: 'Glow',
      images: const [],
      addressLine1: '',
      addressLine2: '',
      district: '',
      city: '',
      latitude: '',
      longitude: '',
      averageRating: 4,
      status: 'upcoming',
      storePhone: '',
      bookingCode: 'GLU-1',
      servicePin: '1234',
      platformFee: 0,
      userRating: 0,
      items: const [],
    );

void main() {
  test('time left: minutes, hours, and nothing when far away or started', () {
    final now = DateTime(2026, 12, 24, 10, 0);
    expect(
        HomeUpcomingBookingBanner.timeLeft(_at(DateTime(2026, 12, 24, 10, 25)),
            now: now),
        '25 min');
    expect(
        HomeUpcomingBookingBanner.timeLeft(_at(DateTime(2026, 12, 24, 12, 0)),
            now: now),
        '2 hrs');
    expect(
        HomeUpcomingBookingBanner.timeLeft(_at(DateTime(2026, 12, 24, 11, 15)),
            now: now),
        '1 hr 15 min');
    expect(
        HomeUpcomingBookingBanner.timeLeft(_at(DateTime(2026, 12, 25, 11, 0)),
            now: now),
        isNull);
    expect(
        HomeUpcomingBookingBanner.timeLeft(_at(DateTime(2026, 12, 24, 9, 0)),
            now: now),
        isNull);
  });

  test('salon link round trip', () {
    final url = SalonLinks.urlFor(42);
    expect(url, 'https://api.v1.gloup.in/download?salon=42');
    expect(SalonLinks.salonIdFrom(Uri.parse(url)), '42');
    expect(SalonLinks.handle(Uri.parse('https://api.v1.gloup.in/download')),
        isFalse);
    expect(SalonLinks.handle(Uri.parse(url)), isTrue);
    expect(SalonLinks.take(), '42');
    expect(SalonLinks.take(), isNull);
  });

  test('tab taps notify listeners every time', () {
    var calls = 0;
    void listener() => calls++;
    TabEvents.taps.addListener(listener);
    TabEvents.tapped(0, wasCurrent: true);
    TabEvents.tapped(0, wasCurrent: true);
    TabEvents.taps.removeListener(listener);
    expect(calls, 2);
    expect(TabEvents.taps.value!.index, 0);
  });

  test('polyline decodes to points', () {
    final pts = RouteService.decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(pts.length, 3);
    expect(pts.first.latitude, closeTo(38.5, 0.001));
  });

  test('premium and distance filters reach the request', () {
    const f = FilterState(premium: true, maxDistanceKm: 3);
    expect(f.toRequest(), containsPair('premium', true));
    expect(f.toRequest(), containsPair('maxDistance', 3.0));
    expect(f.activeCount, 2);
  });

  testWidgets('Home quick picks: premium, under 5 km, men\'s salon',
      (tester) async {
    var filters = const FilterState();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SalonListHeader(
              totalRecords: 3,
              filters: filters,
              showNearestChip: false,
              showQuickPicks: true,
              onSortTap: () {},
              onChanged: (f) => setState(() => filters = f),
            ),
          ),
        ),
      ),
    ));
    await tester.ensureVisible(find.byKey(const Key('chip_premium')));
    await tester.tap(find.byKey(const Key('chip_premium')));
    await tester.pump();
    expect(filters.premium, isTrue);
    await tester.ensureVisible(find.byKey(const Key('chip_under_5km')));
    await tester.tap(find.byKey(const Key('chip_under_5km')));
    await tester.pump();
    expect(filters.maxDistanceKm, 5);
    await tester.ensureVisible(find.byKey(const Key('chip_salon_male')));
    await tester.tap(find.byKey(const Key('chip_salon_male')));
    await tester.pump();
    expect(filters.gender, GenderFilter.male);
    await tester.ensureVisible(find.byKey(const Key('chip_salon_male')));
    await tester.tap(find.byKey(const Key('chip_salon_male')));
    await tester.pump();
    expect(filters.gender, isNull);
  });
}
