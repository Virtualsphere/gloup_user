import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/location/data/saved_address.dart';
import 'package:tressy/features/location/domain/location_algorithms.dart';
import 'package:tressy/features/location/presentation/pages/location_page.dart';

import '../../helpers/widget_test_helpers.dart';

void main() {
  setUpAll(() async {
    await initWidgetTestStorage(
      preferences: {
        'user_latitude': 13.0850,
        'user_longitude': 80.2101,
        'user_city': 'Chennai',
        'user_area': 'Anna Nagar',
      },
    );
  });

  Widget wrap(Widget child) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => ChangeNotifierProvider<LocationProvider>(
        create: (_) => LocationProvider(),
        child: MaterialApp(home: child),
      ),
    );
  }

  testWidgets(
      'renders Figma 21b layout cleanly at 390x844 with flat nearby localities',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const saved = [
      SavedAddress(
        id: 'home_1',
        label: SavedAddressLabel.home,
        flat: 'Flat 4B, Lotus Apartments',
        street: '3rd Main Rd, Anna Nagar',
        area: 'Anna Nagar',
        city: 'Chennai',
        region: 'Chennai, Tamil Nadu 600040',
        latitude: 13.0850,
        longitude: 80.2101,
      ),
      SavedAddress(
        id: 'mom_1',
        label: SavedAddressLabel.other,
        name: "Mom's place",
        flat: '12, 5th Cross',
        street: 'Indiranagar',
        area: 'Indiranagar',
        city: 'Bengaluru',
        region: 'Bengaluru, KA 560038',
        latitude: 12.9784,
        longitude: 77.6408,
      ),
    ];

    const nearby = [
      NearbyLocalityItem(
        area: 'Anna Nagar West',
        city: 'Chennai',
        displayName: 'Anna Nagar West',
        latitude: 13.0890,
        longitude: 80.2010,
        distanceKm: 1.1,
        salonCount: 38,
      ),
      NearbyLocalityItem(
        area: 'Shenoy Nagar',
        city: 'Chennai',
        displayName: 'Shenoy Nagar',
        latitude: 13.0764,
        longitude: 80.2300,
        distanceKm: 2.4,
        salonCount: 21,
      ),
    ];

    Map<String, dynamic>? poppedResult;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  poppedResult = await Navigator.push<Map<String, dynamic>>(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => LocationPage(
                        autoFetchCurrentLocation: false,
                        initialSavedAddresses: saved,
                        nearbyLocalitiesFetcher: (_, __) async => nearby,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Select a location'), findsOneWidget);
    expect(find.text('Search area, street or locality'), findsOneWidget);
    expect(find.text('Use current location'), findsOneWidget);
    expect(find.text('Add address'), findsOneWidget);

    expect(find.text('SAVED ADDRESSES'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Selected'), findsOneWidget);
    expect(find.text("Mom's place"), findsOneWidget);
    expect(find.text('Switches city to Bengaluru'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Shenoy Nagar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('NEARBY LOCALITIES'), findsOneWidget);
    expect(find.text('Anna Nagar West'), findsOneWidget);
    expect(find.text('1.1 km · 38 salons'), findsOneWidget);
    expect(find.text('Shenoy Nagar'), findsOneWidget);
    expect(find.text('2.4 km · 21 salons'), findsOneWidget);

    // Tapping a nearby locality must pop with area != city (no swap bug).
    await tester.tap(find.text('Anna Nagar West'));
    await tester.pumpAndSettle();

    expect(poppedResult, isNotNull);
    expect(poppedResult!['city'], 'Chennai');
    expect(poppedResult!['area'], 'Anna Nagar West');
    expect(poppedResult!['latitude'], 13.0890);
    expect(poppedResult!['longitude'], 80.2010);
  });

  testWidgets('filters nearby localities immediately when searching',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const nearby = [
      NearbyLocalityItem(
        area: 'Anna Nagar West',
        city: 'Chennai',
        displayName: 'Anna Nagar West',
        latitude: 13.0890,
        longitude: 80.2010,
        distanceKm: 1.1,
        salonCount: 38,
      ),
      NearbyLocalityItem(
        area: 'Shenoy Nagar',
        city: 'Chennai',
        displayName: 'Shenoy Nagar',
        latitude: 13.0764,
        longitude: 80.2300,
        distanceKm: 2.4,
        salonCount: 21,
      ),
    ];

    await tester.pumpWidget(
      wrap(
        LocationPage(
          autoFetchCurrentLocation: false,
          initialSavedAddresses: const [],
          nearbyLocalitiesFetcher: (_, __) async => nearby,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Shenoy');
    await tester.pump();
    // Advance past debounce timer without hitting live Google API.
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Shenoy Nagar'), findsOneWidget);
    expect(find.text('2.4 km · 21 salons · Chennai'), findsOneWidget);
    expect(find.text('Anna Nagar West'), findsNothing);
  });

  testWidgets('shows Figma 21d issue card when GPS service is off',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrap(
        LocationPage(
          autoFetchCurrentLocation: false,
          initialIssue: LocationIssue.serviceOff,
          initialSavedAddresses: const [],
          nearbyLocalitiesFetcher: (_, __) async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Device location is off'), findsOneWidget);
    expect(find.text('Turn on GPS'), findsOneWidget);
    expect(find.text('Search instead'), findsOneWidget);
  });
}
