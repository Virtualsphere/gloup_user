import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/location/data/saved_address.dart';
import 'package:tressy/features/location/presentation/pages/add_address_page.dart';

import '../../helpers/widget_test_helpers.dart';

void main() {
  setUpAll(() async {
    await initWidgetTestStorage();
  });

  Widget wrap(Widget child) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: child),
    );
  }

  testWidgets('renders Figma 21c layout cleanly at 390x844 and saves address',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SavedAddress? savedResult;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  savedResult = await Navigator.push<SavedAddress>(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => AddAddressPage(
                        initialLatitude: 13.0850,
                        initialLongitude: 80.2101,
                        mapPlaceholderBuilder: (_) =>
                            Container(color: const Color(0xFFEEF2F6)),
                        addressResolver: (_) async => (
                          street: '3rd Main Road, Anna Nagar',
                          area: 'Anna Nagar',
                          city: 'Chennai',
                          region: 'Chennai, Tamil Nadu 600040',
                        ),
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

    expect(find.text('Your salon visits start here'), findsOneWidget);
    expect(find.text('Locate me'), findsOneWidget);
    expect(find.text('3rd Main Road, Anna Nagar'), findsOneWidget);
    expect(find.text('Chennai, Tamil Nadu 600040'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Flat / house no. *'), findsOneWidget);
    expect(find.text('Landmark (optional)'), findsOneWidget);
    expect(find.text('Near Tower Park'), findsOneWidget);
    expect(find.text('SAVE AS'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('Save address'), findsOneWidget);

    // Rounded overlapping top sheet container matches Figma 136-2.
    final sheetContainer = tester.widget<Container>(
      find.byWidgetPredicate((widget) {
        if (widget is! Container) return false;
        final dec = widget.decoration;
        return dec is BoxDecoration &&
            dec.borderRadius ==
                const BorderRadius.vertical(top: Radius.circular(22));
      }),
    );
    expect(sheetContainer, isNotNull);

    // Save button stays disabled until required Flat + Other name are filled.
    await tester.tap(find.text('Other'));
    await tester.pump();
    expect(find.text('Name this address *'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Flat 4B, Lotus Apartments');
    await tester.enterText(fields.at(2), "Mom's place");
    await tester.pump();

    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();

    expect(savedResult, isNotNull);
    expect(savedResult!.title, "Mom's place");
    expect(savedResult!.flat, 'Flat 4B, Lotus Apartments');
    expect(savedResult!.city, 'Chennai');
    expect(savedResult!.area, 'Anna Nagar');
  });

  testWidgets('pickOnly mode shows Confirm location and pops location map',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Map<String, dynamic>? picked;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  picked = await Navigator.push<Map<String, dynamic>>(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => AddAddressPage(
                        initialLatitude: 22.7512,
                        initialLongitude: 75.8955,
                        pickOnly: true,
                        mapPlaceholderBuilder: (_) =>
                            Container(color: const Color(0xFFEEF2F6)),
                        addressResolver: (_) async => (
                          street: 'AB Road, Vijay Nagar',
                          area: 'Vijay Nagar',
                          city: 'Indore',
                          region: 'Indore, Madhya Pradesh 452010',
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Pick'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm location'), findsOneWidget);
    expect(find.text('Flat / house no. *'), findsNothing);

    await tester.tap(find.text('Confirm location'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!['city'], 'Indore');
    expect(picked!['area'], 'Vijay Nagar');
    expect(picked!['latitude'], 22.7512);
    expect(picked!['longitude'], 75.8955);
  });
}
