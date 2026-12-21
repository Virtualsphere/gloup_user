import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/utils/app_logger.dart';
import 'package:tressy/features/location/domain/location_algorithms.dart';

/// Fetches nearby serviceable localities (with centroid coordinates, exact
/// distance, and live salon counts) from `POST /user/app/v2/location/nearby-localities`.
class NearbyLocalitiesService {
  const NearbyLocalitiesService(this._dioClient);

  final DioClient _dioClient;

  static Future<List<NearbyLocalityItem>> fetchFromContainer({
    required double latitude,
    required double longitude,
    double radiusKm = 25,
    int limit = 8,
    String? query,
  }) async {
    if (!sl.isRegistered<DioClient>()) return const [];
    return NearbyLocalitiesService(sl<DioClient>()).fetchNearbyLocalities(
      latitude: latitude,
      longitude: longitude,
      radiusKm: radiusKm,
      limit: limit,
      query: query,
    );
  }

  Future<List<NearbyLocalityItem>> fetchNearbyLocalities({
    required double latitude,
    required double longitude,
    double radiusKm = 25,
    int limit = 8,
    String? query,
  }) async {
    try {
      final response = await _dioClient.post(
        ApiRoutes.nearbyLocalities,
        data: {
          'lat': latitude,
          'lng': longitude,
          'radiusKm': radiusKm,
          'limit': limit,
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        },
      );

      final body = response.data;
      if (response.statusCode == 200 && body is Map && body['success'] == true) {
        final data = body['data'];
        if (data is Map && data['localities'] is List) {
          return (data['localities'] as List)
              .whereType<Map>()
              .map(
                (raw) => NearbyLocalityItem.fromJson(
                  Map<String, dynamic>.from(raw),
                ),
              )
              .where((item) => item.area.isNotEmpty)
              .toList();
        }
      }
    } catch (e) {
      AppLogger.error(
        'Failed to fetch nearby localities from backend',
        error: e,
        tag: 'LOCATION',
      );
    }
    return const [];
  }
}
