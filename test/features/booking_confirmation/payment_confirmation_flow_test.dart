import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:tressy/features/booking_confirmation/presentation/pages/booking_confirmed_page.dart';
import 'package:tressy/features/booking_confirmation/presentation/pages/payment_failed_page.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/payment_pending_view.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/post_booking_sheet.dart';

void main() {
  // These screens show the Service PIN, which is held back until the new partner app ships.
  setUp(() => FeatureFlags.setForTest(partnerV2Ready: true));
  tearDown(FeatureFlags.setForTest);

  testWidgets('PaymentPendingView shows steps, ref, Check status now and My bookings',
      (tester) async {
    var checked = false;
    var wentBookings = false;

    await tester.pumpWidget(MaterialApp(
      home: PaymentPendingView(
        amount: 1757,
        paymentMethodLabel: 'GPay UPI',
        orderRef: 'order_4021',
        startedAt: DateTime(2026, 11, 5, 9, 38),
        onCheckStatusNow: () => checked = true,
        onGoToMyBookings: () => wentBookings = true,
      ),
    ));

    expect(find.text('Confirming your payment'), findsOneWidget);
    expect(find.text('Payment started'), findsOneWidget);
    expect(find.text('Waiting for bank confirmation'), findsOneWidget);
    expect(find.text('Booking confirmed'), findsOneWidget);
    expect(find.textContaining('order_4021'), findsOneWidget);

    await tester.tap(find.text('Check status now'));
    await tester.tap(find.text('Go to My bookings'));

    expect(checked, isTrue);
    expect(wentBookings, isTrue);
  });

  testWidgets('PaymentFailedPage shows hold timer, reason, retry and alternate method',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PaymentFailedPage(
        amount: 1757,
        reason: 'Bank server not responding',
        salonName: 'Glamour Studio',
        slotSummary: 'Thu, 5 Nov · 11:30 AM',
      ),
    ));

    expect(find.text('Payment failed'), findsOneWidget);
    expect(find.text('Your slot is held for you'), findsOneWidget);
    expect(find.text('Bank server not responding'), findsOneWidget);
    expect(find.text('Retry ₹1,757'), findsOneWidget);
    expect(find.text('Pay using another method'), findsOneWidget);
    expect(find.text('Need help? Contact support'), findsOneWidget);
  });

  testWidgets('BookingConfirmedPage renders PIN, booking ID, route card and CTAs',
      (tester) async {
    var viewedBooking = false;
    var wentHome = false;

    await tester.pumpWidget(MaterialApp(
      home: BookingConfirmedPage(
        args: BookingConfirmedArgs(
          bookingCode: 'GLU-48213',
          servicePin: '8347',
          salonName: 'Glamour Studio',
          salonAddress: '12, 2nd Ave, Anna Nagar',
          salonPhone: '9876543210',
          selectedDate: '2026-11-05',
          selectedTime: '11:30 AM',
          customerName: 'Priya Sharma',
          customerPhone: '9876543210',
          services: const [
            {
              'name': 'Haircut & blow dry',
              'duration': '45 min',
              'price': 349,
            },
            {
              'name': 'Global hair colour',
              'duration': '120 min',
              'price': 1499,
            },
          ],
          optionalServices: const [
            {
              'name': 'Hair spa mask',
              'duration': '30 min',
              'price': 499,
              'discountPercentage': '20%',
            },
          ],
          couponDiscount: 100,
          couponCode: 'GLOWNEW',
          platformFee: 9,
          totalPaid: 1757,
          paidAt: DateTime(2026, 11, 5, 9, 41),
        ),
        onViewMyBooking: () => viewedBooking = true,
        onBackToHome: () => wentHome = true,
      ),
    ));

    expect(find.text('Booking confirmed'), findsOneWidget);
    expect(find.text('Start your service with PIN'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('GLU-48213'), findsOneWidget);
    expect(find.text('Getting there'), findsOneWidget);
    expect(find.text('Start navigation'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('Before your visit'), findsOneWidget);
    expect(find.text('Hair spa mask · ₹499'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('View my booking'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('View my booking'));
    await tester.tap(find.text('Back to home'));

    expect(viewedBooking, isTrue);
    expect(wentHome, isTrue);
  });

  testWidgets('PostBookingStore queues once per booking and sheet shows greeting and PIN',
      (tester) async {
    const data = PostBookingBannerData(
      bookingCode: 'GLU-99101',
      servicePin: '8347',
      customerName: 'Priya Sharma',
      salonName: 'Glamour Studio',
      selectedDate: '2026-11-05',
      selectedTime: '11:30 AM',
      primaryServiceName: 'Haircut & blow dry',
      totalServicesCount: 2,
    );

    PostBookingStore.queue(data);
    final first = PostBookingStore.consumeIfPending();
    final second = PostBookingStore.consumeIfPending();
    PostBookingStore.queue(data);
    final duplicate = PostBookingStore.consumeIfPending();

    expect(first, isNotNull);
    expect(second, isNull);
    expect(duplicate, isNull);

    var viewed = false;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () {
              showPostBookingBottomSheet(
                context,
                data: data,
                onViewBooking: () => viewed = true,
              );
            },
            child: const Text('Show Sheet'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Show Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Booking confirmed'), findsOneWidget);
    expect(find.text('See you Thursday, Priya'), findsOneWidget);
    expect(find.text('Haircut & blow dry + 1 more'), findsOneWidget);
    expect(find.text('8 3 4 7'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);
    expect(find.text('View booking'), findsOneWidget);

    await tester.tap(find.text('View booking'));
    await tester.pumpAndSettle();
    expect(viewed, isTrue);
  });
}
