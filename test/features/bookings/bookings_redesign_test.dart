import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/pages/booking_details_page.dart';
import 'package:tressy/features/bookings/presentation/pages/cancel_booking_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/cancelled_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/past_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/upcoming_booking_card.dart';

void main() {
  AppointmentEntity sampleAppointment({
    String status = 'upcoming',
    double userRating = 0,
    String? refundStatus,
  }) {
    return AppointmentEntity(
      id: 48213,
      bookingDate: '2026-12-10',
      totalAmount: 1998,
      discountedAmount: 1757,
      appointmentStatus: status == 'cancelled' ? 'cancelled' : 'booked',
      slotFrom: '11:30:00',
      slotTo: '14:15:00',
      storeId: 12,
      salonName: 'Glamour Studio',
      images: const [],
      addressLine1: '12, 2nd Ave',
      addressLine2: '',
      district: 'Anna Nagar',
      city: 'Chennai',
      latitude: '13.085',
      longitude: '80.210',
      averageRating: 4.5,
      status: status,
      storePhone: '9876543210',
      bookingCode: 'GLU-48213',
      servicePin: '8347',
      userRating: userRating,
      refundStatus: refundStatus,
      refundToWallet: true,
      items: const [
        AppointmentItemEntity(
          amount: 349,
          serviceId: 1,
          serviceName: 'Haircut & blow dry',
          serviceDuration: '45 min',
        ),
        AppointmentItemEntity(
          amount: 1499,
          serviceId: 2,
          serviceName: 'Global hair colour',
          serviceDuration: '120 min',
        ),
      ],
    );
  }

  Widget wrap(Widget child) {
    return ChangeNotifierProvider(
      create: (_) => LocationProvider(),
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  testWidgets('UpcomingBookingCard renders PIN, actions and handles taps',
      (tester) async {
    var directionsTapped = false;
    var callTapped = false;
    var rescheduleTapped = false;
    var detailsTapped = false;

    await tester.pumpWidget(wrap(
      SingleChildScrollView(
        child: UpcomingBookingCard(
          appointment: sampleAppointment(),
          onGetDirections: () => directionsTapped = true,
          onCallSalon: () => callTapped = true,
          onReschedule: () => rescheduleTapped = true,
          onViewDetails: () => detailsTapped = true,
        ),
      ),
    ));

    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('Glamour Studio'), findsNWidgets(2));
    expect(find.text('Get directions'), findsOneWidget);
    expect(find.text('Service PIN'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);

    await tester.tap(find.text('Get directions'));
    await tester.tap(find.text('Call salon'));
    await tester.tap(find.text('Reschedule'));
    await tester.tap(find.text('View details'));

    expect(directionsTapped, isTrue);
    expect(callTapped, isTrue);
    expect(rescheduleTapped, isTrue);
    expect(detailsTapped, isTrue);
  });

  testWidgets('PastBookingCard renders unrated stars and You rated states',
      (tester) async {
    int? ratedStars;
    await tester.pumpWidget(wrap(
      Column(
        children: [
          PastBookingCard(
            appointment: sampleAppointment(status: 'completed', userRating: 0),
            canRate: true,
            onRate: (s) => ratedStars = s,
            onBookAgain: () {},
            onTapCard: () {},
          ),
          const SizedBox(height: 12),
          PastBookingCard(
            appointment: sampleAppointment(status: 'completed', userRating: 5),
            canRate: false,
            onRate: (_) {},
            onBookAgain: () {},
            onTapCard: () {},
          ),
        ],
      ),
    ));

    expect(find.text('Rate'), findsOneWidget);
    expect(find.text('You rated'), findsOneWidget);
    expect(find.text('5 ★'), findsOneWidget);
    expect(find.text('Book again'), findsNWidgets(2));

    await tester.tap(find.text('Rate'));
    expect(ratedStars, 0);
  });

  testWidgets('CancelledBookingCard shows refund status and footer actions',
      (tester) async {
    await tester.pumpWidget(wrap(
      CancelledBookingCard(
        appointment: sampleAppointment(
          status: 'cancelled',
          refundStatus: 'approved',
        ),
        onViewDetails: () {},
        onBookAgain: () {},
      ),
    ));

    expect(find.text('Cancelled by you'), findsOneWidget);
    expect(find.text('Refund ₹1,757 to GloUp wallet'), findsOneWidget);
    expect(find.text('Refunded'), findsOneWidget);
    expect(find.text('View details'), findsOneWidget);
    expect(find.text('Book again'), findsOneWidget);
  });

  testWidgets('BookingDetailsPage shows ID, tracker, PIN and bottom actions',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocationProvider(),
        child: MaterialApp(
          home: BookingDetailsPage(appointment: sampleAppointment()),
        ),
      ),
    );

    expect(find.text('Booking details'), findsOneWidget);
    expect(find.text('ID GLU-48213'), findsOneWidget);
    expect(find.text('Help'), findsOneWidget);
    expect(find.text('Start your service with PIN'), findsOneWidget);
    expect(find.text('Cancel booking'), findsOneWidget);
    expect(find.text('Reschedule'), findsOneWidget);
  });

  testWidgets('CancelBookingPage renders reasons and refund method selector',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CancelBookingPage(appointment: sampleAppointment()),
      ),
    );

    expect(find.text('Why are you cancelling?'), findsOneWidget);
    expect(find.text('My plans changed'), findsOneWidget);
    expect(find.text('Refund summary'), findsOneWidget);
    expect(find.text('GloUp wallet'), findsOneWidget);
    expect(find.text('Original payment method'), findsOneWidget);
    expect(find.text('Keep booking'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Original payment method'), 200);
    await tester.tap(find.text('Original payment method'));
    await tester.pump();
  });
}
