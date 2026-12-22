import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/bookings/data/models/appointment_model.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/pages/booking_details_page.dart';
import 'package:tressy/features/bookings/presentation/pages/cancel_booking_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/cancelled_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/past_booking_card.dart';
import 'package:tressy/features/bookings/presentation/widgets/upcoming_booking_card.dart';

void main() {
  // These screens show the Service PIN, which is held back until the new partner app ships.
  setUp(() => FeatureFlags.setForTest(partnerV2Ready: true));
  tearDown(FeatureFlags.setForTest);

  String futureYmd([int daysAhead = 5]) {
    final d = DateTime.now().add(Duration(days: daysAhead));
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  AppointmentEntity sampleAppointment({
    String status = 'upcoming',
    double userRating = 0,
    String? refundStatus,
  }) {
    return AppointmentEntity(
      id: 48213,
      bookingDate: futureYmd(),
      totalAmount: 1757,
      discountedAmount: 100,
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
      platformFee: 9,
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

  testWidgets('UpcomingBookingCard and BookingDetailsPage hide the PIN until the new partner app ships',
      (tester) async {
    FeatureFlags.setForTest(); // default: off
    await tester.pumpWidget(wrap(
      SingleChildScrollView(
        child: UpcomingBookingCard(
          appointment: sampleAppointment(),
          onGetDirections: () {},
          onCallSalon: () {},
          onReschedule: () {},
          onViewDetails: () {},
        ),
      ),
    ));
    expect(find.text('Service PIN'), findsNothing);
    expect(find.text('Call salon'), findsOneWidget);

    await tester.pumpWidget(wrap(BookingDetailsPage(appointment: sampleAppointment())));
    await tester.pump();
    expect(find.text('Start your service with PIN'), findsNothing);
    expect(find.text('Share this PIN at the salon reception when you arrive'), findsNothing);
  });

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

  test('AppointmentModel.fromJson parses DECIMAL string numbers cleanly', () {
    final model = AppointmentModel.fromJson({
      'common_data': {
        'id': '5587',
        'booking_date': '2026-11-15T00:00:00.000Z',
        'total_amount': '317',
        'discounted_amount': '299',
        'appointment_status': 'refunded',
        'slot_from': '12:00:00',
        'slot_to': '12:30:00',
        'slot_id': '64710',
        'store_id': '949',
        'name': 'Urban Scissors Family Salon',
        'images': ['/store/49/images/sample.png'],
        'addressLine1': 'G-3, LIG Square',
        'addressLine2': '',
        'district': 'Indore',
        'city': 'Indore',
        'latitude': '22.734100',
        'longitude': '75.890200',
        'averagerating': '4.50',
        'user_rating': '5',
        'status': 'cancelled',
        'gst': '15.00',
        'platform_fee': '3.00',
        'refund_amount': '317.00',
        'refund_method': 'razorpay',
        'refund_status': 'approved',
        'refund_to_wallet': '0',
      },
      'items': [
        {
          'amount': '299.00',
          'service_id': '19784',
          'service_name': 'Fruit Clean-Up',
          'service_duration': '00:30:00',
        },
      ],
    });

    expect(model.id, 5587);
    expect(model.storeId, 949);
    expect(model.slotId, 64710);
    expect(model.totalAmount, 317.0);
    expect(model.discountedAmount, 299.0);
    expect(model.gst, 15.0);
    expect(model.platformFee, 3.0);
    expect(model.refundAmount, 317.0);
    expect(model.averageRating, 4.5);
    expect(model.userRating, 5.0);
    expect(model.refundToWallet, isFalse);
    expect(model.items.single.serviceId, 19784);
    expect(model.items.single.amount, 299.0);
  });

  testWidgets(
      'E3 BookingDetailsPage adds Item total - Coupon + GST + Fee = Paid total',
      (tester) async {
    final appt = AppointmentEntity(
      id: 5614,
      bookingDate: futureYmd(),
      totalAmount: 1701,
      discountedAmount: 150,
      couponCode: 'GLOUP20',
      appointmentStatus: 'confirmed',
      slotFrom: '11:30:00',
      slotTo: '13:00:00',
      storeId: 953,
      salonName: 'Velvet & Crown Hair Lounge',
      images: const [],
      addressLine1: 'Vijay Nagar',
      addressLine2: '',
      district: 'Indore',
      city: 'Indore',
      latitude: '22.75',
      longitude: '75.89',
      averageRating: 4.6,
      status: 'upcoming',
      bookingCode: 'GLU-5614',
      servicePin: '1234',
      gst: 0,
      platformFee: 3,
      items: const [
        AppointmentItemEntity(
          amount: 1848,
          serviceId: 10,
          serviceName: 'Global Hair Colour',
          serviceDuration: '01:30:00',
        ),
      ],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocationProvider(),
        child: MaterialApp(home: BookingDetailsPage(appointment: appt)),
      ),
    );

    expect(find.text('Coupon discount (GLOUP20)'), findsOneWidget);
    expect(find.text('- ₹150'), findsOneWidget);
    expect(find.text('₹1,701'), findsOneWidget);
  });

  testWidgets('N5 CancelledBookingCard shows Pending for an open wallet refund',
      (tester) async {
    await tester.pumpWidget(wrap(
      CancelledBookingCard(
        appointment: sampleAppointment(
          status: 'cancelled',
          refundStatus: 'pending',
        ),
        onViewDetails: () {},
        onBookAgain: () {},
      ),
    ));

    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('In 3–5 days'), findsNothing);
  });
}
