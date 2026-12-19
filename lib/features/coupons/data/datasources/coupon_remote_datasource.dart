import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/network/api_exception.dart';
import 'package:tressy/features/coupons/data/models/coupon_model.dart';

abstract class CouponRemoteDataSource {
  Future<List<CouponModel>> getActiveCoupons({
    int? storeId,
    String? city,
    List<int>? serviceIds,
  });
}

class CouponRemoteDataSourceImpl implements CouponRemoteDataSource {
  final DioClient dioClient;

  CouponRemoteDataSourceImpl(this.dioClient);

  @override
  Future<List<CouponModel>> getActiveCoupons({
    int? storeId,
    String? city,
    List<int>? serviceIds,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        if (storeId != null) 'store_id': storeId,
        if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
        // Lets the server hide coupons that don't apply to these services.
        if (serviceIds != null && serviceIds.isNotEmpty)
          'service_ids': serviceIds.join(','),
      };
      final response = await dioClient.get(
        ApiRoutes.getActiveCoupons,
        queryParameters: queryParams.isEmpty ? null : queryParams,
      );

      if (response.statusCode == 200) {
        final data = response.data;

        if (data['success'] == true && data['data'] != null) {
          final List<dynamic> couponsJson = data['data'] as List<dynamic>;
          return couponsJson
              .map((json) => CouponModel.fromJson(json as Map<String, dynamic>))
              .toList();
        } else {
          throw ServerException(message: 'Invalid response format');
        }
      } else {
        throw ServerException(message: 'Failed to fetch coupons');
      }
    } catch (e) {
      rethrow;
    }
  }
}
