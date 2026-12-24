import 'package:dio/dio.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// A road route between two points.
class RouteInfo {
  const RouteInfo({required this.points, this.meters, this.seconds});

  final List<LatLng> points;
  final int? meters;
  final int? seconds;
}

/// Road routes from Google's Routes API (the Maps key the app already uses).
/// Answers are kept for a few minutes so a list of bookings does not call the
/// API again for every rebuild.
class RouteService {
  RouteService._();

  static const String _mapsKey = 'AIzaSyBACvmG9-ekKRhJYRhSTVa7Et10IArFzUs';
  static const Duration _ttl = Duration(minutes: 10);
  static final Map<String, _Cached> _cache = {};

  /// Google's encoded polyline format to points.
  static List<LatLng> decodePolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0, lat = 0, lng = 0;
    while (index < encoded.length) {
      for (var coord = 0; coord < 2; coord++) {
        var shift = 0, result = 0, b = 0;
        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20 && index < encoded.length);
        final delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
        if (coord == 0) {
          lat += delta;
        } else {
          lng += delta;
        }
      }
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  static String _key(LatLng a, LatLng b) =>
      '${a.latitude.toStringAsFixed(3)},${a.longitude.toStringAsFixed(3)}'
      '>${b.latitude.toStringAsFixed(4)},${b.longitude.toStringAsFixed(4)}';

  /// The driving route, or null when it cannot be fetched.
  static Future<RouteInfo?> drive(LatLng from, LatLng to, {Dio? dio}) async {
    final key = _key(from, to);
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.at) < _ttl) {
      return cached.route;
    }
    try {
      final response = await (dio ?? Dio()).post(
        'https://routes.googleapis.com/directions/v2:computeRoutes',
        options: Options(
          headers: {
            'X-Goog-Api-Key': _mapsKey,
            'X-Goog-FieldMask':
                'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline',
          },
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ),
        data: {
          'origin': {
            'location': {
              'latLng': {
                'latitude': from.latitude,
                'longitude': from.longitude
              },
            },
          },
          'destination': {
            'location': {
              'latLng': {'latitude': to.latitude, 'longitude': to.longitude},
            },
          },
          'travelMode': 'DRIVE',
        },
      );
      final routes = response.data is Map ? response.data['routes'] : null;
      if (routes is List && routes.isNotEmpty) {
        final r = routes.first as Map;
        final encoded = r['polyline']?['encodedPolyline']?.toString() ?? '';
        final route = RouteInfo(
          points: encoded.isEmpty ? [from, to] : decodePolyline(encoded),
          meters: (r['distanceMeters'] as num?)?.toInt(),
          seconds: int.tryParse(
              (r['duration']?.toString() ?? '').replaceAll('s', '')),
        );
        _cache[key] = _Cached(route, DateTime.now());
        return route;
      }
    } catch (_) {
      // The caller falls back to a straight line.
    }
    return null;
  }
}

class _Cached {
  _Cached(this.route, this.at);
  final RouteInfo route;
  final DateTime at;
}
