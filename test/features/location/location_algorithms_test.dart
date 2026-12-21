import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/location/data/saved_address.dart';
import 'package:tressy/features/location/domain/location_algorithms.dart';

void main() {
  group('LocationAlgorithms', () {
    test('haversineDistanceKm computes realistic intra-city and inter-city km',
        () {
      // Anna Nagar, Chennai to Shenoy Nagar, Chennai (~1.9-2.4 km)
      final intraKm = LocationAlgorithms.haversineDistanceKm(
        13.0850,
        80.2101,
        13.0764,
        80.2300,
      );
      expect(intraKm, greaterThan(1.5));
      expect(intraKm, lessThan(3.5));

      // Chennai to Bengaluru Indiranagar (~280-300 km great circle)
      final interKm = LocationAlgorithms.haversineDistanceKm(
        13.0850,
        80.2101,
        12.9784,
        77.6408,
      );
      expect(interKm, greaterThan(260));
      expect(interKm, lessThan(320));
    });

    test('isSameCity handles whitespace, case, and known city aliases', () {
      expect(LocationAlgorithms.isSameCity(' Chennai ', 'chennai'), isTrue);
      expect(LocationAlgorithms.isSameCity('Bangalore', 'Bengaluru'), isTrue);
      expect(LocationAlgorithms.isSameCity('Gurgaon', 'Gurugram'), isTrue);
      expect(LocationAlgorithms.isSameCity('Chennai', 'Bengaluru'), isFalse);
    });

    test('formatCompactDistanceKm & formatLocalitySubtitle match Figma copy', () {
      expect(LocationAlgorithms.formatCompactDistanceKm(0.42), '0.4 km');
      expect(LocationAlgorithms.formatCompactDistanceKm(9.94), '9.9 km');
      expect(LocationAlgorithms.formatCompactDistanceKm(346.4), '346 km');

      expect(
        LocationAlgorithms.formatLocalitySubtitle(1.1, 38),
        '1.1 km · 38 salons',
      );
      expect(
        LocationAlgorithms.formatLocalitySubtitle(0.8, 1),
        '0.8 km · 1 salon',
      );
      expect(LocationAlgorithms.formatLocalitySubtitle(2.4, null), '2.4 km');
      expect(LocationAlgorithms.formatLocalitySubtitle(2.4, 0), '2.4 km');
    });

    test('formatCurrentAddressLine removes plus codes & duplicate tokens', () {
      final line = LocationAlgorithms.formatCurrentAddressLine(
        street: '2nd Ave',
        subLocality: 'Anna Nagar',
        locality: 'Chennai',
        administrativeArea: 'Tamil Nadu',
        postalCode: '600040',
      );
      expect(line, '2nd Ave, Anna Nagar, Chennai 600040');

      final cleaned = LocationAlgorithms.formatCurrentAddressLine(
        street: '3Q4P+9J2',
        subLocality: 'Vijay Nagar',
        locality: 'Vijay Nagar',
        administrativeArea: 'Indore',
        postalCode: '452010',
      );
      expect(cleaned, 'Vijay Nagar, Indore 452010');
    });

    test('extractCityAndArea keeps locality in area and city in city', () {
      final resolved = LocationAlgorithms.extractCityAndArea(
        locality: 'Chennai',
        administrativeArea: 'Tamil Nadu',
        subLocality: 'Anna Nagar West',
        mainText: 'Anna Nagar West',
        fallbackDescription: 'Anna Nagar West, Chennai, Tamil Nadu, India',
      );
      expect(resolved.city, 'Chennai');
      expect(resolved.area, 'Anna Nagar West');
    });

    test('annotateAndRankSavedAddresses marks selected, cross-city & distance',
        () {
      const home = SavedAddress(
        id: '1',
        label: SavedAddressLabel.home,
        flat: 'Flat 4B',
        street: '3rd Main Rd, Anna Nagar',
        area: 'Anna Nagar',
        city: 'Chennai',
        region: 'Chennai, TN 600040',
        latitude: 13.0850,
        longitude: 80.2101,
      );
      const work = SavedAddress(
        id: '2',
        label: SavedAddressLabel.work,
        flat: 'Level 6',
        street: 'Taramani',
        area: 'Taramani',
        city: 'Chennai',
        region: 'Chennai, TN 600113',
        latitude: 12.9896,
        longitude: 80.2496,
      );
      const mom = SavedAddress(
        id: '3',
        label: SavedAddressLabel.other,
        name: "Mom's place",
        flat: '12, 5th Cross',
        street: 'Indiranagar',
        area: 'Indiranagar',
        city: 'Bengaluru',
        region: 'Bengaluru, KA 560038',
        latitude: 12.9784,
        longitude: 77.6408,
      );

      final ranked = LocationAlgorithms.annotateAndRankSavedAddresses(
        addresses: const [mom, work, home],
        activeLatitude: 13.0851,
        activeLongitude: 80.2102,
        activeCity: 'Chennai',
        gpsLatitude: 13.0886,
        gpsLongitude: 80.2101,
      );

      expect(ranked.map((e) => e.address.id).toList(), ['1', '2', '3']);
      expect(ranked[0].isSelected, isTrue);
      expect(ranked[0].switchesCity, isFalse);
      expect(ranked[0].distanceLabel, '0.4 km');

      expect(ranked[1].isSelected, isFalse);
      expect(ranked[1].switchesCity, isFalse);

      expect(ranked[2].isSelected, isFalse);
      expect(ranked[2].switchesCity, isTrue);
      expect(ranked[2].distanceKm, greaterThan(250));
    });

    test('filterNearbyLocalities ranks prefix matches ahead of substrings', () {
      const items = [
        NearbyLocalityItem(
          area: 'Shenoy Nagar',
          city: 'Chennai',
          displayName: 'Shenoy Nagar',
          latitude: 13.07,
          longitude: 80.23,
          distanceKm: 2.4,
          salonCount: 21,
        ),
        NearbyLocalityItem(
          area: 'Old Anna Colony',
          city: 'Chennai',
          displayName: 'Old Anna Colony',
          latitude: 13.08,
          longitude: 80.22,
          distanceKm: 0.9,
          salonCount: 5,
        ),
        NearbyLocalityItem(
          area: 'Anna Nagar West',
          city: 'Chennai',
          displayName: 'Anna Nagar West',
          latitude: 13.09,
          longitude: 80.20,
          distanceKm: 1.1,
          salonCount: 38,
        ),
      ];

      final filtered =
          LocationAlgorithms.filterNearbyLocalities(items, 'Anna');
      expect(
        filtered.map((e) => e.area).toList(),
        ['Anna Nagar West', 'Old Anna Colony'],
      );
    });
  });
}
