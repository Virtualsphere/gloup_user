import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_services_section.dart';
import 'package:tressy/features/salon_details/presentation/widgets/services_filter_sheet.dart';

import '../../helpers/widget_test_helpers.dart';

SalonDetailEntity _buildSalonDetail() {
  return const SalonDetailEntity(
    id: 1,
    name: 'Glamour Studio',
    isNew: false,
    isPremium: false,
    rating: 4.5,
    reviewCount: 120,
    gender: 'Unisex',
    address: 'Vijay Nagar, Indore',
    isOpen: true,
    openingTime: '09:00',
    closingTime: '21:00',
    languages: ['English', 'Hindi'],
    images: [],
    about: 'Full-service salon',
    services: [
      ServiceEntity(
        id: 1,
        name: 'Quick Beard Trim',
        duration: '15 min',
        price: 49,
        originalPrice: 99,
        discountPercentage: '51%',
        isPopular: true,
        category: 'Hair',
        serviceFor: 'male',
      ),
      ServiceEntity(
        id: 2,
        name: 'Express Eyebrow Shaping',
        duration: '15 min',
        price: 89,
        originalPrice: 120,
        discountPercentage: '26%',
        isPopular: false,
        category: 'Skin',
        serviceFor: 'female',
      ),
      ServiceEntity(
        id: 3,
        name: 'Head & Shoulder Massage',
        duration: '45 min',
        price: 299,
        originalPrice: 600,
        discountPercentage: '50%',
        isPopular: true,
        category: 'Spa',
        serviceFor: 'unisex',
      ),
      ServiceEntity(
        id: 4,
        name: 'Global Hair Colour',
        duration: '120 min',
        price: 1499,
        originalPrice: null,
        discountPercentage: null,
        isPopular: false,
        category: 'Hair',
        serviceFor: 'unisex',
      ),
    ],
    ambients: [],
    teamMembers: [],
    reviews: [],
    openingHours: {},
    location: LocationEntity(
      latitude: 22.7533,
      longitude: 75.8937,
      address: 'Vijay Nagar, Indore',
    ),
  );
}

void main() {
  group('ServiceFilterState.apply', () {
    final salon = _buildSalonDetail();

    test('filters Highly booked (popularOnly)', () {
      final result = ServiceFilterState.apply(
        salon.services,
        filter: const ServiceFilterState(popularOnly: true),
        salonGender: salon.gender,
      );

      expect(result.map((s) => s.id), [1, 3]);
    });

    test('filters Top offers and sorts highest discount % first', () {
      final result = ServiceFilterState.apply(
        salon.services,
        filter: const ServiceFilterState(withOffersOnly: true),
        salonGender: salon.gender,
      );

      // 51% (#1) > 50% (#3) > 26% (#2); non-discounted (#4) excluded.
      expect(result.map((s) => s.id), [1, 3, 2]);
    });

    test('filters Under ₹49 and Under ₹99 price ceilings', () {
      final under49 = ServiceFilterState.apply(
        salon.services,
        filter: const ServiceFilterState(maxPrice: 49),
        salonGender: salon.gender,
      );
      final under99 = ServiceFilterState.apply(
        salon.services,
        filter: const ServiceFilterState(maxPrice: 99),
        salonGender: salon.gender,
      );

      expect(under49.map((s) => s.id), [1]);
      expect(under99.map((s) => s.id), [1, 2]);
    });
  });

  group('SalonServicesSection inline filter bar', () {
    testWidgets(
        'renders Highly booked, Top offers, Under ₹49, Under ₹99 and filters services',
        (tester) async {
      setWidgetTestScreenSize(tester, size: const Size(420, 900));
      final salon = _buildSalonDetail();

      await tester.pumpWidget(
        buildTestMaterialApp(
          child: Scaffold(
            body: SingleChildScrollView(
              child: SalonServicesSection(
                isDarkMode: false,
                salonDetail: salon,
                selectedServices: const {},
                activeServiceCategoryIndex: 0,
                onServiceCategoryChanged: (_) {},
                onToggleService: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Highly booked'), findsOneWidget);
      expect(find.text('Top offers'), findsOneWidget);
      expect(find.text('Under ₹49'), findsOneWidget);
      expect(find.text('Under ₹99'), findsOneWidget);

      // Initially all 4 services are shown.
      expect(find.text('Global Hair Colour'), findsOneWidget);
      expect(find.text('Express Eyebrow Shaping'), findsOneWidget);

      // Tap Under ₹49 -> only Quick Beard Trim (₹49) remains.
      await tester.ensureVisible(find.text('Under ₹49'));
      await tester.tap(find.text('Under ₹49'));
      await tester.pump();

      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Express Eyebrow Shaping'), findsNothing);
      expect(find.text('Global Hair Colour'), findsNothing);

      // Switch to Under ₹99 -> Quick Beard Trim (₹49) + Express Eyebrow Shaping (₹89).
      await tester.ensureVisible(find.text('Under ₹99'));
      await tester.tap(find.text('Under ₹99'));
      await tester.pump();

      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Express Eyebrow Shaping'), findsOneWidget);
      expect(find.text('Head & Shoulder Massage'), findsNothing);

      // Clear Under ₹99 and tap Highly booked -> Quick Beard Trim + Head & Shoulder Massage.
      await tester.ensureVisible(find.text('Under ₹99'));
      await tester.tap(find.text('Under ₹99'));
      await tester.ensureVisible(find.text('Highly booked'));
      await tester.tap(find.text('Highly booked'));
      await tester.pump();

      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Head & Shoulder Massage'), findsOneWidget);
      expect(find.text('Express Eyebrow Shaping'), findsNothing);
      expect(find.text('Global Hair Colour'), findsNothing);

      // Combine with Top offers -> non-discounted excluded.
      await tester.tap(find.text('Highly booked'));
      await tester.ensureVisible(find.text('Top offers'));
      await tester.tap(find.text('Top offers'));
      await tester.pump();

      expect(find.text('Global Hair Colour'), findsNothing);
      expect(find.text('Head & Shoulder Massage'), findsOneWidget);
    });

    testWidgets('ServicesFilterSheet opens cleanly with new quick picks & prices',
        (tester) async {
      setWidgetTestScreenSize(tester, size: const Size(420, 900));
      final salon = _buildSalonDetail();

      await tester.pumpWidget(
        buildTestMaterialApp(
          child: Scaffold(
            body: SalonServicesSection(
              isDarkMode: false,
              salonDetail: salon,
              selectedServices: const {},
              activeServiceCategoryIndex: 0,
              onServiceCategoryChanged: (_) {},
              onToggleService: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();

      expect(find.text('Sort & filter'), findsOneWidget);
      // Quick picks in sheet
      expect(find.text('Highly booked'), findsNWidgets(2));
      expect(find.text('Top offers'), findsNWidgets(2));

      // Switch to Price pane and confirm Under ₹49 / Under ₹99 options.
      await tester.tap(find.text('Price'));
      await tester.pump();
      expect(find.text('MAX PRICE'), findsOneWidget);
      expect(find.text('Under ₹49'), findsWidgets);
      expect(find.text('Under ₹99'), findsWidgets);
    });
  });
}
