import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/directions/presentation/pages/salon_route_page.dart';

void main() {
  test('decodes a Google encoded polyline', () {
    // Example from Google's polyline algorithm documentation.
    final points = SalonRoutePage.decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(points.length, 3);
    expect(points[0].latitude, closeTo(38.5, 1e-5));
    expect(points[0].longitude, closeTo(-120.2, 1e-5));
    expect(points[1].latitude, closeTo(40.7, 1e-5));
    expect(points[1].longitude, closeTo(-120.95, 1e-5));
    expect(points[2].latitude, closeTo(43.252, 1e-5));
    expect(points[2].longitude, closeTo(-126.453, 1e-5));
  });
}
