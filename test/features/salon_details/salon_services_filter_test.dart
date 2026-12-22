import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/salon_details/data/models/salon_detail_model.dart';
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
        'renders the ticket #78 quick picks and filters services',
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

      // Ticket #78 quick picks, then the Figma 10 ones.
      for (final label in [
        'Highly booked',
        'Top offers',
        'Under ₹49',
        'Under ₹99',
        'Under ₹500',
        'Under 30 min',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      // Male selector is active by default (#3): male + unisex services are shown.
      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Global Hair Colour'), findsOneWidget);
      expect(find.text('Express Eyebrow Shaping'), findsNothing);

      // Tapping Male again must NOT unselect both (#3).
      await tester.tap(find.text('Male · 3'));
      await tester.pump();
      expect(find.text('Quick Beard Trim'), findsOneWidget);

      Future<void> toggle(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
      }

      // Under ₹49 -> only Quick Beard Trim (₹49) remains.
      await toggle('Under ₹49');
      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Global Hair Colour'), findsNothing);
      await toggle('Under ₹49');

      // Under ₹99 on the female list -> Express Eyebrow Shaping (₹89).
      await tester.tap(find.text('Female · 3'));
      await tester.pump();
      await toggle('Under ₹99');
      expect(find.text('Express Eyebrow Shaping'), findsOneWidget);
      expect(find.text('Head & Shoulder Massage'), findsNothing);
      await toggle('Under ₹99');

      // Back to male: Highly booked -> Quick Beard Trim + Head & Shoulder Massage.
      await tester.tap(find.text('Male · 3'));
      await tester.pump();
      await toggle('Highly booked');
      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Head & Shoulder Massage'), findsOneWidget);
      expect(find.text('Global Hair Colour'), findsNothing);

      // Combined with Top offers -> non-discounted ones stay out.
      await toggle('Top offers');
      expect(find.text('Head & Shoulder Massage'), findsOneWidget);
      await toggle('Top offers');
      await toggle('Highly booked');

      // Under 30 min -> only the 15 min beard trim; Under ₹500 drops the colour.
      await toggle('Under 30 min');
      expect(find.text('Quick Beard Trim'), findsOneWidget);
      expect(find.text('Head & Shoulder Massage'), findsNothing);
      await toggle('Under 30 min');
      await toggle('Under ₹500');
      expect(find.text('Head & Shoulder Massage'), findsOneWidget);
      expect(find.text('Global Hair Colour'), findsNothing);
    });

    testWidgets('ServicesFilterSheet opens cleanly with new quick picks & prices',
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

    testWidgets(
        'renders Hair, Skin, Spa category pills and expandable accordions below Popular (Figma 116-279)',
        (tester) async {
      setWidgetTestScreenSize(tester, size: const Size(390, 900));
      final salon = _buildSalonDetail();
      var selectedCategoryIndex = 0;

      await tester.pumpWidget(
        buildTestMaterialApp(
          child: StatefulBuilder(
            builder: (_, setState) => Scaffold(
              body: SingleChildScrollView(
                child: SalonServicesSection(
                  isDarkMode: false,
                  salonDetail: salon,
                  selectedServices: const {},
                  activeServiceCategoryIndex: selectedCategoryIndex,
                  onServiceCategoryChanged: (idx) =>
                      setState(() => selectedCategoryIndex = idx),
                  onToggleService: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Category pills reflect active Male selection: Popular · 3, Hair · 2, Spa · 1.
      expect(find.text('Popular · 3'), findsOneWidget);
      expect(find.text('Hair · 2'), findsOneWidget);
      expect(find.text('Spa · 1'), findsOneWidget);

      // Collapsed category accordions card appears below Popular card.
      expect(find.byKey(const Key('category_accordion_Hair')), findsOneWidget);
      expect(find.byKey(const Key('category_accordion_Spa')), findsOneWidget);
      expect(find.text('2 services'), findsOneWidget);

      // Expanding Hair accordion shows Hair services beneath it.
      await tester.ensureVisible(find.byKey(const Key('category_accordion_Hair')));
      await tester.tap(find.byKey(const Key('category_accordion_Hair')));
      await tester.pump();
      expect(find.text('Quick Beard Trim'), findsNWidgets(2));
      expect(find.text('Global Hair Colour'), findsNWidgets(2));

      // Switch to Female · 3 and tap Skin · 1 pill to focus Skin services.
      await tester.ensureVisible(find.text('Female · 3'));
      await tester.tap(find.text('Female · 3'));
      await tester.pump();
      await tester.ensureVisible(find.text('Skin · 1'));
      await tester.tap(find.text('Skin · 1'));
      await tester.pump();
      expect(find.text('Express Eyebrow Shaping'), findsOneWidget);
      expect(find.text('Global Hair Colour'), findsNothing);
    });
  });

  test('ServiceModel normalizes raw backend categories into Hair, Skin, Spa', () {
    expect(
      ServiceModel.fromJson({
        'id': 1,
        'name': 'Haircut & blow dry',
        'price': 299,
        'duration': '45 min',
        'category': 'Hair cut -M',
      }).category,
      'Hair',
    );
    expect(
      ServiceModel.fromJson({
        'id': 2,
        'name': 'Hydra facial',
        'price': 899,
        'duration': '60 min',
        'category': 'Facial',
      }).category,
      'Skin',
    );
    expect(
      ServiceModel.fromJson({
        'id': 3,
        'name': 'Scalp Spa',
        'price': 699,
        'duration': '45 min',
        'category': 'Hair Spa',
      }).category,
      'Spa',
    );
  });
}
