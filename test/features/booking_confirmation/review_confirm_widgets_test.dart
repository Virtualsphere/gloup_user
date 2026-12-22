import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/booking_confirmation/domain/entities/guest_entity.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/billing_summary_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/booking_for_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/cancellation_policy_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/coupons_bottom_sheet.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_booking_summary_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_coupon_section.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/selected_services_card.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  testWidgets('BookingForCard renders Myself, guest chips, and + Add guest',
      (tester) async {
    var tappedMyself = false;
    int? tappedGuestIndex;
    var tappedAddGuest = false;

    await tester.pumpWidget(wrap(
      BookingForCard(
        selectedBookingFor: 'myself',
        selectedGuestIndex: null,
        guests: const [
          GuestEntity(
            guestId: 1,
            name: 'Mom',
            gender: 'Female',
            age: 48,
            phone: '9876543210',
            status: 'active',
          ),
        ],
        isLoadingGuests: false,
        onSelectMyself: () => tappedMyself = true,
        onSelectGuest: (i) => tappedGuestIndex = i,
        onAddGuest: () => tappedAddGuest = true,
      ),
    ));

    expect(find.text('WHO IS THIS BOOKING FOR?'), findsOneWidget);
    expect(find.text('Myself'), findsOneWidget);
    expect(find.text('Mom'), findsOneWidget);
    expect(find.text('+ Add guest'), findsOneWidget);

    await tester.tap(find.text('Mom'));
    await tester.tap(find.text('+ Add guest'));
    await tester.tap(find.text('Myself'));

    expect(tappedGuestIndex, 0);
    expect(tappedAddGuest, isTrue);
    expect(tappedMyself, isTrue);
  });

  testWidgets('ReviewBookingSummaryCard renders date, duration, stylist and Change',
      (tester) async {
    var changed = false;
    await tester.pumpWidget(wrap(
      ReviewBookingSummaryCard(
        salonName: 'Glamour Studio',
        address: 'Anna Nagar, Chennai',
        rating: 4.5,
        selectedDate: '2026-11-05',
        selectedTime: '11:30 AM',
        services: const [
          {'name': 'Haircut & blow dry', 'duration': '45 min', 'price': 349},
          {'name': 'Global hair colour', 'duration': '120 min', 'price': 1499},
        ],
        stylistName: null,
        onChangePressed: () => changed = true,
      ),
    ));

    expect(find.text('Glamour Studio'), findsOneWidget);
    expect(find.textContaining('Anna Nagar'), findsOneWidget);
    expect(find.textContaining('4.5'), findsOneWidget);
    expect(find.text('Thu, 5 Nov · 11:30 AM'), findsOneWidget);
    expect(find.text('165 min · Stylist: any available'), findsOneWidget);

    await tester.tap(find.text('Change'));
    expect(changed, isTrue);
  });

  testWidgets('ReviewBookingSummaryCard shows area, distance, rating and HH:MM:SS minutes',
      (tester) async {
    await tester.pumpWidget(wrap(
      ReviewBookingSummaryCard(
        salonName: 'Glamour Studio',
        address: '2nd Ave, Anna Nagar, Chennai',
        rating: 4.5,
        distanceKm: 1.2,
        selectedDate: '2026-11-05',
        selectedTime: '11:30 AM',
        services: const [
          {'name': 'Haircut', 'duration': '00:45:00', 'price': 349},
          {'name': 'Colour', 'duration': '02:00:00', 'price': 1499},
        ],
        onChangePressed: () {},
      ),
    ));

    expect(find.text('2nd Ave · 1.2 km · 4.5 ★'), findsOneWidget);
    expect(find.text('165 min · Stylist: any available'), findsOneWidget);
  });

  testWidgets('SelectedServicesCard shows SERVICES count, prices and + Add more',
      (tester) async {
    var addMoreTapped = false;
    await tester.pumpWidget(wrap(
      SelectedServicesCard(
        services: const [
          {
            'name': 'Haircut & blow dry',
            'price': 349,
            'originalPrice': 499,
            'duration': '45 min',
          },
          {
            'name': 'Global hair colour',
            'price': 1499,
            'duration': '120 min',
          },
        ],
        onAddMore: () => addMoreTapped = true,
      ),
    ));

    expect(find.text('SERVICES (2)'), findsOneWidget);
    expect(find.text('+ Add more'), findsOneWidget);
    expect(find.text('Haircut & blow dry'), findsOneWidget);
    expect(find.text('₹499'), findsOneWidget);
    expect(find.text('₹349'), findsOneWidget);
    expect(find.text('Global hair colour'), findsOneWidget);
    expect(find.text('₹1,499'), findsOneWidget);

    await tester.tap(find.text('+ Add more'));
    expect(addMoreTapped, isTrue);
  });

  testWidgets('BillingSummaryCard treats the wallet as payment, not a saving',
      (tester) async {
    await tester.pumpWidget(wrap(
      const BillingSummaryCard(
        serviceAmount: 600,
        serviceDiscount: 50,
        couponDiscount: 100,
        gstPercentage: 5.0,
        platformFee: 3.0,
        gloupCash: 500,
      ),
    ));

    // Base 450 + GST 23 (22.5 rounds up) + fee 3 = 476 → wallet covers it all.
    expect(find.text('GST (5%)'), findsOneWidget);
    expect(find.text('Paid via GloUp Wallet'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget);
    expect(find.text("You're saving ₹150 on this booking"), findsOneWidget);
  });

  testWidgets('BillingSummaryCard shows BILL DETAILS and exact To pay + savings pill',
      (tester) async {
    await tester.pumpWidget(wrap(
      const BillingSummaryCard(
        serviceAmount: 1998,
        serviceDiscount: 150,
        couponDiscount: 100,
        appliedCouponCode: 'GLOWNEW',
        gstPercentage: 5.0,
        platformFee: 3.0,
      ),
    ));

    expect(find.text('BILL DETAILS'), findsOneWidget);
    expect(find.text('Item total'), findsOneWidget);
    expect(find.text('₹1,998'), findsOneWidget);
    expect(find.text('Salon discount'), findsOneWidget);
    expect(find.text('− ₹150'), findsOneWidget);
    expect(find.text('Coupon (GLOWNEW)'), findsOneWidget);
    expect(find.text('− ₹100'), findsOneWidget);
    expect(find.text('GST (5%)'), findsOneWidget);
    expect(find.text('Platform fee'), findsOneWidget);
    expect(find.text('To pay'), findsOneWidget);
    expect(find.text("You're saving ₹250 on this booking"), findsOneWidget);
  });

  testWidgets('ReviewCouponSection & CancellationPolicyCard render expected UI',
      (tester) async {
    await tester.pumpWidget(wrap(
      Column(
        children: [
          ReviewCouponSection(
            isLoggedIn: true,
            appliedCouponCode: 'GLOWNEW',
            appliedSavings: 100,
            availableCount: 3,
            onOpenCouponsSheet: () {},
            onRemoveCoupon: () {},
          ),
          const SizedBox(height: 12),
          const CancellationPolicyCard(),
        ],
      ),
    ));

    expect(find.text('GLOWNEW applied'), findsOneWidget);
    expect(find.text('You saved ₹100 with this coupon'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
    expect(find.text('View all coupons'), findsOneWidget);
    expect(find.text('Cancellation policy'), findsOneWidget);
  });

  testWidgets('Coupons bottom sheet renders code input and ticket states',
      (tester) async {
    String? returnedCode;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              returnedCode = await showCouponsBottomSheet(
                context,
                coupons: [
                  CouponData(
                    id: 1,
                    couponCode: 'GLOWNEW',
                    discountAmount: 100,
                    discountType: 'flat',
                    description: '₹100 off on your first booking',
                  ),
                  CouponData(
                    id: 2,
                    couponCode: 'COLOR20',
                    discountAmount: 20,
                    discountType: 'percentage',
                    description: '20% off on hair colour',
                    expiryDate: DateTime(2026, 11, 30),
                  ),
                  CouponData(
                    id: 3,
                    couponCode: 'GLAM250',
                    discountAmount: 2500,
                    discountType: 'flat',
                    description: 'Flat ₹250 off on bookings above ₹2,500',
                  ),
                ],
                selectedCouponCode: 'GLOWNEW',
                serviceAmount: 1848,
              );
            },
            child: const Text('Open Coupons'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Coupons'));
    await tester.pumpAndSettle();

    expect(find.text('Coupons & offers'), findsOneWidget);
    expect(find.text('Enter coupon code'), findsOneWidget);
    expect(find.text('BEST FOR THIS BOOKING'), findsOneWidget);
    expect(find.text('GLOWNEW'), findsOneWidget);
    expect(find.text('Applied'), findsOneWidget);
    expect(find.text('COLOR20'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
    expect(find.text('GLAM250'), findsOneWidget);
    expect(find.text('Locked'), findsOneWidget);

    await tester.tap(find.text('COLOR20'));
    await tester.pumpAndSettle();
    expect(returnedCode, 'COLOR20');
  });
}
