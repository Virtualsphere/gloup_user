import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/error/failures.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_bloc.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_state.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';
import 'package:tressy/features/salon_details/presentation/pages/salon_details_page.dart';
import 'package:tressy/features/salon_details/presentation/widgets/ambient_card.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_bottom_bar.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_header_section.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/domain/repositories/salon_repository.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';

import '../../helpers/widget_test_helpers.dart';

class _MockSalonDetailBloc extends Mock implements SalonDetailBloc {}

class _FakeSalonRepo implements SalonRepository {
  @override
  Future<Either<Failure, List<SalonEntity>>> getSalons({
    required double latitude,
    required double longitude,
    int? limit,
    int? page,
    String? gender,
    String? search,
    String? category,
    Map<String, dynamic>? filters,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, SalonPage>> getSalonsPage({
    required double latitude,
    required double longitude,
    int? limit,
    int? page,
    String? gender,
    String? search,
    String? category,
    Map<String, dynamic>? filters,
  }) async =>
      const Right(SalonPage(salons: [], totalRecords: 0));
}

void main() {
  testWidgets('SalonHeaderSection floating card matches Figma 116-2 metrics',
      (tester) async {
    await initWidgetTestStorage();
    setWidgetTestScreenSize(tester, size: const Size(390, 844));

    int? selectedTab;
    final salonDetail = SalonDetailEntity(
      id: 1,
      name: 'Glamour Studio',
      isNew: false,
      isPremium: true,
      rating: 4.5,
      reviewCount: 860,
      gender: 'Unisex',
      address: '2nd Ave, Anna Nagar, Chennai',
      isOpen: true,
      openingTime: '09:00 AM',
      closingTime: '09:00 PM',
      languages: ['English', 'Tamil'],
      images: [],
      about: '',
      services: [
        ServiceEntity(
          id: 1,
          name: 'Haircut',
          category: 'Hair',
          price: 399,
          originalPrice: 499,
          duration: '30 min',
          isPopular: true,
          serviceFor: 'Unisex',
        ),
        ServiceEntity(
          id: 2,
          name: 'Facial',
          category: 'Skin',
          price: 799,
          originalPrice: 999,
          duration: '45 min',
          isPopular: false,
          serviceFor: 'Unisex',
        ),
        ServiceEntity(
          id: 3,
          name: 'Head Spa',
          category: 'Spa',
          price: 499,
          originalPrice: 699,
          duration: '45 min',
          isPopular: false,
          serviceFor: 'Unisex',
        ),
        ServiceEntity(
          id: 4,
          name: 'Party Makeup',
          category: 'Makeup',
          price: 1999,
          originalPrice: 2499,
          duration: '60 min',
          isPopular: false,
          serviceFor: 'Female',
        ),
        ServiceEntity(
          id: 5,
          name: 'Gel Nails',
          category: 'Nails',
          price: 699,
          originalPrice: 899,
          duration: '45 min',
          isPopular: false,
          serviceFor: 'Female',
        ),
      ],
      ambients: const [
        AmbientEntity(id: '3', icon: 'iconoir:air-conditioner', label: 'Air conditioned'),
        AmbientEntity(id: '17', icon: 'mdi:wifi', label: 'Free Wi-Fi'),
        AmbientEntity(id: '5', icon: 'mynaui:parking', label: 'Parking'),
        AmbientEntity(id: '14', icon: 'famicons:card-outline', label: 'Card & UPI'),
        AmbientEntity(id: '20', icon: 'mdi:shield-check-outline', label: 'Sanitised tools'),
        AmbientEntity(id: '21', icon: 'mdi:sofa-outline', label: 'Waiting lounge'),
      ],
      teamMembers: [],
      reviews: [],
      openingHours: {
        'Monday': '9:00 AM - 9:00 PM',
        'Tuesday': 'Closed',
      },
      location: LocationEntity(
        latitude: 13.085,
        longitude: 80.2101,
        address: '2nd Ave, Anna Nagar, Chennai',
      ),
    );

    final section = SalonHeaderSection(
      isDarkMode: false,
      state: SalonDetailState(
        isLoading: false,
        salonDetail: salonDetail,
      ),
      activeTabIndex: 0,
      tabs: const ['Services', 'Offers', 'Opening Hours', 'About'],
      onTabChanged: (idx) => selectedTab = idx,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocationProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => SingleChildScrollView(
                child: section.buildFloatingCard(context),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Glamour Studio'), findsOneWidget);
    expect(find.text('Hair · Skin · Spa · Makeup · Nails'), findsOneWidget);
    expect(find.text('Unisex salon'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('860'), findsOneWidget);
    expect(find.text('ratings'), findsOneWidget);
    expect(find.text('2nd Ave, Anna Nagar, Chennai'), findsOneWidget);
    expect(
      find.textContaining('Open now · Closes 9 PM · Tue closed'),
      findsOneWidget,
    );
    expect(find.text('Hours'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);

    await tester.tap(find.text('Hours'));
    await tester.pumpAndSettle();
    expect(selectedTab, 2);

    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SalonDetailsPage renders Services followed sequentially by About, Amenities, Team, Reviews, Opening Hours, Location',
      (tester) async {
    await sl.reset();
    await initWidgetTestStorage();
    setWidgetTestScreenSize(tester, size: const Size(390, 844));
    sl.registerSingleton<GetSalonsUseCase>(GetSalonsUseCase(_FakeSalonRepo()));

    final mockDetailBloc = _MockSalonDetailBloc();
    final salonDetail = SalonDetailEntity(
      id: 1,
      name: 'Glamour Studio',
      isNew: false,
      isPremium: false,
      rating: 4.5,
      reviewCount: 860,
      gender: 'Unisex',
      address: '2nd Ave, Anna Nagar, Chennai',
      isOpen: true,
      openingTime: '09:00 AM',
      closingTime: '09:00 PM',
      languages: ['English'],
      images: [],
      about: 'Trusted unisex salon offering precision styling and skincare.',
      services: [
        for (var i = 1; i <= 10; i++)
          ServiceEntity(
            id: i,
            name: i == 1 ? 'Haircut & Style' : 'Signature Treatment $i',
            category: 'Hair',
            price: 399 + i * 50,
            originalPrice: 499 + i * 50,
            duration: '30 min',
            isPopular: i == 1,
            serviceFor: 'Unisex',
          ),
      ],
      ambients: const [
        AmbientEntity(id: '3', icon: 'iconoir:air-conditioner', label: 'Air conditioned'),
        AmbientEntity(id: '17', icon: 'mdi:wifi', label: 'Free Wi-Fi'),
        AmbientEntity(id: '5', icon: 'mynaui:parking', label: 'Parking'),
        AmbientEntity(id: '14', icon: 'famicons:card-outline', label: 'Card & UPI'),
        AmbientEntity(id: '20', icon: 'mdi:shield-check-outline', label: 'Sanitised tools'),
        AmbientEntity(id: '21', icon: 'mdi:sofa-outline', label: 'Waiting lounge'),
      ],
      teamMembers: const [],
      reviews: const [
        ReviewEntity(
          id: 'r1',
          userName: 'Priya S.',
          timeAgo: 'Haircut & blow dry · 2 days ago',
          rating: 5,
          reviewText:
              'Loved the blow dry, stylist was patient and on time. Slot booking worked perfectly.',
        ),
        ReviewEntity(
          id: 'r2',
          userName: 'Anu R.',
          timeAgo: 'Facial · 5 days ago',
          rating: 4,
          reviewText: 'Clean salon and relaxing spa experience.',
        ),
      ],
      openingHours: const {'Monday': '9:00 AM - 9:00 PM', 'Tuesday': 'Closed'},
      location: LocationEntity(
        latitude: 13.085,
        longitude: 80.2101,
        address: '2nd Ave, Anna Nagar, Chennai',
      ),
    );
    when(() => mockDetailBloc.state).thenReturn(
      SalonDetailState(isLoading: false, salonDetail: salonDetail),
    );
    when(() => mockDetailBloc.stream)
        .thenAnswer((_) => const Stream<SalonDetailState>.empty());

    final cubit = SalonDetailsPageCubit();
    addTearDown(() async {
      await cubit.close();
      await sl.reset();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LocationProvider()),
          BlocProvider<SalonDetailBloc>.value(value: mockDetailBloc),
          BlocProvider<SalonDetailsPageCubit>.value(value: cubit),
        ],
        child: buildTestMaterialApp(
          child: const SalonDetailsPage(salonId: '1'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // GloUp Flash sits above the tabs; scroll slightly so Sliver #3 content enters viewport.
    expect(find.text('GLOUP FLASH'), findsOneWidget);
    expect(find.text('Haircut & Style'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();

    // Services and sequential downstream sections are all mounted in Figma order.
    expect(
      find.text('Trusted unisex salon offering precision styling and skincare.'),
      findsOneWidget,
    );

    final servicesDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['Services']!)).dy;
    final photosDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['Photos']!)).dy;
    final reviewsDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['Reviews']!)).dy;
    final aboutDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['About']!)).dy;
    final amenitiesDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['Amenities']!)).dy;
    final hoursDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['Opening Hours']!)).dy;
    final locationDy =
        tester.getTopLeft(find.byKey(cubit.sectionKeys['Location']!)).dy;

    expect(servicesDy, lessThan(photosDy));
    expect(photosDy, lessThan(reviewsDy));
    expect(reviewsDy, lessThan(aboutDy));
    expect(aboutDy, lessThan(amenitiesDy));
    expect(amenitiesDy, lessThan(hoursDy));
    expect(hoursDy, lessThan(locationDy));

    // Figma tabs are Services, Reviews, Photos, About with floating bottom-right Menu.
    expect(cubit.tabs, ['Services', 'Reviews', 'Photos', 'About']);
    // The floating Menu is hidden at the top so it never covers "Book at".
    expect(find.byKey(const Key('salon_floating_menu_btn')), findsNothing);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -1500));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('salon_floating_menu_btn')), findsOneWidget);
    // Opening Hours Figma card assertions.
    expect(find.text('Opening Hours'), findsOneWidget);
    expect(find.text('Closed'), findsWidgets);

    // Photos strip shows 3 demo thumbnails with "+2" overlay when 5 photos exist.
    expect(find.text('See all 5'), findsOneWidget);
    expect(find.byKey(const Key('salon_photo_tile_0')), findsOneWidget);
    expect(find.byKey(const Key('salon_photo_tile_1')), findsOneWidget);
    expect(find.byKey(const Key('salon_photo_tile_2')), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);

    // Figma 116-682 & 116-683: Ratings & reviews summary, filter chips, horizontal cards.
    expect(find.text('Ratings & reviews'), findsOneWidget);
    expect(find.text('All 860'), findsOneWidget);
    expect(find.text('Most relevant'), findsOneWidget);
    expect(find.text('Priya S.'), findsOneWidget);
    expect(
      find.text(
        'Loved the blow dry, stylist was patient and on time. Slot booking worked perfectly.',
      ),
      findsOneWidget,
    );

    // Figma 116-542: Amenities renders 6 horizontal 175x40 pills in 2 columns.
    expect(find.byType(AmbientCard), findsNWidgets(6));
    expect(find.text('Air conditioned'), findsOneWidget);
    expect(find.text('Free Wi-Fi'), findsOneWidget);
    expect(find.text('Card & UPI'), findsOneWidget);
    expect(find.text('Sanitised tools'), findsOneWidget);
    expect(find.text('Waiting lounge'), findsOneWidget);
    final firstPillSize = tester.getSize(find.byType(AmbientCard).first);
    expect(firstPillSize.height, 40);
    expect(firstPillSize.width, 175);

    // Dragging down past Services triggers scroll-spy automatically (> 0).
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
    }
    expect(cubit.state.activeTabIndex, greaterThan(0));

    // Tapping About tab in the pinned tab bar scrolls toward About section and updates active tab (index 3).
    await tester.ensureVisible(find.text('About').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('About').last);
    await tester.pumpAndSettle();
    expect(cubit.state.activeTabIndex, 3);

    // Tapping Reviews tab in the pinned tab bar scrolls to Reviews section and sets activeTabIndex to 1.
    await tester.ensureVisible(find.text('Reviews').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reviews').last);
    await tester.pumpAndSettle();
    expect(cubit.state.activeTabIndex, 1);

    // Tapping '5 ★ · 1' filters reviews to only 5-star entries.
    expect(find.text('Anu R.'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.text('5 ★ · 1')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 ★ · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Priya S.'), findsOneWidget);
    expect(find.text('Anu R.'), findsNothing);

    // Tapping 'See all 5' opens the interactive photos sheet cleanly.
    await Scrollable.ensureVisible(
      tester.element(find.text('See all 5')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all 5'));
    await tester.pumpAndSettle();
    expect(find.text('Glamour Studio · 1 / 5'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SalonDetailsBottomBar renders Figma 116-654 savings row, duration, INR price, and CTA',
      (tester) async {
    final mockDetailBloc = _MockSalonDetailBloc();
    const detailState = SalonDetailState(isLoading: false);
    when(() => mockDetailBloc.state).thenReturn(detailState);
    when(() => mockDetailBloc.stream)
        .thenAnswer((_) => Stream.value(detailState));

    final cubit = SalonDetailsPageCubit();
    const serviceA = ServiceEntity(
      id: 1,
      name: 'Haircut & blow dry',
      duration: '45 min',
      price: 549,
      originalPrice: 599,
      isPopular: true,
      category: 'Hair',
    );
    const serviceB = ServiceEntity(
      id: 2,
      name: 'Keratin hair spa',
      duration: '120 min',
      price: 1299,
      originalPrice: 1399,
      isPopular: false,
      category: 'Hair',
    );
    cubit.toggleService(serviceA);
    cubit.toggleService(serviceB);

    expect(cubit.totalPrice, 1848);
    expect(cubit.totalDurationMinutes, 165);
    expect(cubit.totalSavings, 150);

    setWidgetTestScreenSize(tester, size: const Size(390, 844));

    await tester.pumpWidget(
      buildTestMaterialApp(
        child: BlocProvider<SalonDetailBloc>.value(
          value: mockDetailBloc,
          child: Scaffold(
            bottomNavigationBar: SalonDetailsBottomBar(
              isDarkMode: false,
              bottomNavAnimation: const AlwaysStoppedAnimation(Offset.zero),
              selectedServices: cubit.state.selectedServices,
              totalPrice: cubit.totalPrice,
              serviceCount: cubit.serviceCount,
              highestOfferPercentage: cubit.highestOfferPercentage,
              totalDurationMinutes: cubit.totalDurationMinutes,
              totalSavings: cubit.totalSavings,
              salonId: '42',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('You save ₹150 on this booking', findRichText: true),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.local_offer_outlined), findsOneWidget);
    expect(find.text('2 services · 165 min'), findsOneWidget);
    expect(find.text('₹1,848'), findsOneWidget);
    expect(find.text('Select slot'), findsOneWidget);

    // Without savings, omit the savings row while keeping the booking summary bar.
    await tester.pumpWidget(
      buildTestMaterialApp(
        child: BlocProvider<SalonDetailBloc>.value(
          value: mockDetailBloc,
          child: Scaffold(
            bottomNavigationBar: SalonDetailsBottomBar(
              isDarkMode: false,
              bottomNavAnimation: const AlwaysStoppedAnimation(Offset.zero),
              selectedServices: const {
                3: ServiceEntity(
                  id: 3,
                  name: 'Eyebrow threading',
                  duration: '15 min',
                  price: 99,
                  isPopular: false,
                  category: 'Brows',
                ),
              },
              totalPrice: 99,
              serviceCount: 1,
              highestOfferPercentage: 0,
              salonId: '42',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('You save', findRichText: true),
      findsNothing,
    );
    expect(find.text('1 service · 15 min'), findsOneWidget);
    expect(find.text('₹99'), findsOneWidget);
  });
}
