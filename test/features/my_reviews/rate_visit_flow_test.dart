import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/features/home/presentation/widgets/home_rate_prompt_banner.dart';
import 'package:tressy/features/my_reviews/rate_visit_page.dart';

void main() {
  test('PendingReview.fromJson parses slot and service items', () {
    final review = PendingReview.fromJson({
      'store_id': '946',
      'appointment_id': 5584,
      'booking_date': '2026-11-28T00:00:00.000Z',
      'slot_from': '11:30:00',
      'slot_to': '12:00:00',
      'store_name': 'Glamour Studio',
      'store_images': ['/store/67/images/sample.png'],
      'service_count': 2,
      'items': [
        {
          'service_id': 11,
          'service_name': 'Haircut & blow dry',
          'amount': '349',
          'service_duration': '00:45:00',
          'service_for': 'female',
        },
        {
          'service_id': 12,
          'service_name': 'Global hair colour',
          'amount': 1499,
          'service_duration': '02:00:00',
          'service_for': 'unisex',
        },
      ],
    });

    expect(review.storeId, 946);
    expect(review.appointmentId, 5584);
    expect(review.slotFrom, '11:30:00');
    expect(review.serviceCount, 2);
    expect(review.items, hasLength(2));
    expect(review.items.first.serviceName, 'Haircut & blow dry');
    expect(review.items.first.amount, 349.0);
  });

  testWidgets('HomeRatePromptBanner renders Figma copy and triggers callbacks',
      (tester) async {
    var rateTapped = false;
    var dismissTapped = false;

    final pending = PendingReview(
      storeId: 946,
      appointmentId: 5584,
      storeName: 'Glamour Studio',
      serviceCount: 2,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HomeRatePromptBanner(
              pendingReview: pending,
              onRate: () => rateTapped = true,
              onDismiss: () => dismissTapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('How was your visit?'), findsOneWidget);
    expect(find.text('Glamour Studio · 2 services'), findsOneWidget);
    expect(find.text('RATE'), findsOneWidget);

    await tester.tap(find.text('RATE'));
    await tester.tap(find.byIcon(Icons.close_rounded));

    expect(rateTapped, isTrue);
    expect(dismissTapped, isTrue);
  });

  testWidgets(
      'RateVisitPage renders sections, updates state and submits payload',
      (tester) async {
    int? submittedStoreId;
    double? submittedRating;
    String? submittedDesc;
    List<String>? submittedTags;
    Map<int, int>? submittedServiceRatings;

    final args = RateVisitArgs(
      storeId: 946,
      appointmentId: 5584,
      salonName: 'Glamour Studio',
      bookingDate: '2026-11-05',
      slotFrom: '11:30:00',
      services: const [
        RateVisitServiceLine(
          serviceId: 101,
          name: 'Haircut & blow dry',
          duration: '00:45:00',
          amount: 349,
          serviceFor: 'female',
        ),
        RateVisitServiceLine(
          serviceId: 102,
          name: 'Global hair colour',
          duration: '02:00:00',
          amount: 1499,
          serviceFor: 'female',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RateVisitPage(
          args: args,
          onSubmit: ({
            required int storeId,
            required double rating,
            required String description,
            required List<String> tags,
            required Map<int, int> serviceRatings,
          }) async {
            submittedStoreId = storeId;
            submittedRating = rating;
            submittedDesc = description;
            submittedTags = tags;
            submittedServiceRatings = serviceRatings;
            return true;
          },
        ),
      ),
    );

    expect(find.text('Rate your visit'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Glamour Studio'), findsOneWidget);
    expect(find.text('Thu, 5 Nov · 11:30 AM · 2 services'), findsOneWidget);
    expect(find.text('How was your overall experience?'), findsOneWidget);
    expect(find.text('What stood out?'), findsOneWidget);
    expect(find.text('Rate each service'), findsOneWidget);
    expect(find.text('45 min · ₹349'), findsOneWidget);
    expect(find.text('120 min · ₹1,499'), findsOneWidget);
    expect(find.text('0 / 500'), findsOneWidget);

    // Tap 4th overall star (index 3 among the first 5 big stars).
    await tester.tap(find.byIcon(Icons.star_rounded).at(3));
    await tester.pump();
    expect(find.text('Good · tell us what went well'), findsOneWidget);

    // Select highlight tags.
    await tester.tap(find.text('Hygiene'));
    await tester.tap(find.text('Skilled staff'));
    await tester.pump();

    // Tap 5th star on first service row (stars 5..9 belong to service 1).
    final service1Star5 = find.byIcon(Icons.star_rounded).at(9);
    await tester.ensureVisible(service1Star5);
    await tester.pumpAndSettle();
    await tester.tap(service1Star5);
    await tester.pump();

    // Enter feedback text.
    final field = find.byType(TextField);
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'Very clean and punctual!');
    await tester.pump();
    expect(find.text('24 / 500'), findsOneWidget);

    await tester.tap(find.text('Submit feedback'));
    await tester.pumpAndSettle();

    expect(submittedStoreId, 946);
    expect(submittedRating, 4.0);
    expect(submittedDesc, 'Very clean and punctual!');
    expect(submittedTags, ['Hygiene', 'Skilled staff']);
    expect(submittedServiceRatings, {101: 5});
  });
}
