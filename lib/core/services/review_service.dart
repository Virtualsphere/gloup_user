import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/profile/presentation/model/review_data.dart';

class PendingReviewServiceItem {
  final int serviceId;
  final String serviceName;
  final double amount;
  final String serviceDuration;
  final String serviceFor;

  const PendingReviewServiceItem({
    required this.serviceId,
    required this.serviceName,
    required this.amount,
    required this.serviceDuration,
    this.serviceFor = 'unisex',
  });

  factory PendingReviewServiceItem.fromJson(Map<String, dynamic> json) {
    return PendingReviewServiceItem(
      serviceId: JsonParse.toInt(json['service_id']),
      serviceName: json['service_name']?.toString() ?? 'Salon Service',
      amount: JsonParse.toDouble(json['amount']),
      serviceDuration: json['service_duration']?.toString() ?? '00:30:00',
      serviceFor: json['service_for']?.toString() ?? 'unisex',
    );
  }
}

class PendingReview {
  final int storeId;
  final int appointmentId;
  final String storeName;
  final String? bookingDate;
  final String? slotFrom;
  final String? slotTo;
  final List<dynamic>? storeImages;
  final int serviceCount;
  final List<PendingReviewServiceItem> items;

  PendingReview({
    required this.storeId,
    required this.appointmentId,
    required this.storeName,
    this.bookingDate,
    this.slotFrom,
    this.slotTo,
    this.storeImages,
    this.serviceCount = 0,
    this.items = const [],
  });

  factory PendingReview.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PendingReviewServiceItem.fromJson)
        .toList();
    final parsedCount = JsonParse.toInt(json['service_count']);
    return PendingReview(
      storeId: JsonParse.toInt(json['store_id']),
      appointmentId: JsonParse.toInt(json['appointment_id']),
      storeName: json['store_name']?.toString() ?? '',
      bookingDate: json['booking_date']?.toString(),
      slotFrom: json['slot_from']?.toString(),
      slotTo: json['slot_to']?.toString(),
      storeImages: json['store_images'] as List<dynamic>?,
      serviceCount: parsedCount > 0 ? parsedCount : rawItems.length,
      items: rawItems,
    );
  }

  String? get primaryImagePath {
    final images = storeImages;
    if (images == null || images.isEmpty) return null;
    final first = images.first?.toString().trim() ?? '';
    return first.isNotEmpty ? first : null;
  }
}

class UserReview {
  final int id;
  final double rating;
  final String description;
  final int storeId;
  final String storeName;
  final List<String>? storeImages;
  final String? addressLine1;
  final String? city;
  final String? zipcode;

  UserReview({
    required this.id,
    required this.rating,
    required this.description,
    required this.storeId,
    required this.storeName,
    this.storeImages,
    this.addressLine1,
    this.city,
    this.zipcode,
  });

  factory UserReview.fromJson(Map<String, dynamic> json) {
    final store = json['store'] as Map<String, dynamic>? ?? {};
    final address = store['address'] as Map<String, dynamic>? ?? {};

    List<String>? images;
    final rawImages = store['images'];
    if (rawImages is List) {
      images = rawImages.map((e) => e.toString()).toList();
    }

    return UserReview(
      id: JsonParse.toInt(json['id']),
      rating: JsonParse.toDouble(json['rating']),
      description: json['description']?.toString() ?? '',
      storeId: JsonParse.toInt(store['id']),
      storeName: store['name']?.toString() ?? '',
      storeImages: images,
      addressLine1: address['addressLine1']?.toString(),
      city: address['city']?.toString(),
      zipcode: address['zipcode']?.toString(),
    );
  }

  ReviewData toReviewData() {
    return ReviewData(
      reviewId: id,
      rating: rating,
      reviewDescription: description,
      storeName: storeName,
      storeId: storeId,
      storeImages: storeImages,
      city: city,
      district: addressLine1,
    );
  }
}

class MyReviewsResult {
  final List<UserReview> reviews;
  final int totalRecords;

  MyReviewsResult({
    required this.reviews,
    required this.totalRecords,
  });
}

class ReviewService {
  ReviewService._();

  static bool _isSuccessResponse(Response<dynamic> response) {
    if (response.statusCode != 200 && response.statusCode != 201) {
      return false;
    }
    final body = response.data;
    if (body is! Map) return true;
    if (body['success'] == false) return false;
    return body['success'] == true ||
        body['status'] != null ||
        body['data'] != null;
  }

  static Future<List<PendingReview>> fetchPendingReviews() async {
    try {
      final response = await sl<DioClient>().get(ApiRoutes.pendingReviews);
      if (response.data['success'] == true) {
        final list = response.data['data'] as List<dynamic>? ?? [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(PendingReview.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[ReviewService] fetchPendingReviews error: $e');
      return [];
    }
  }

  static Future<MyReviewsResult?> fetchMyReviews({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await sl<DioClient>().get(
        ApiRoutes.withPagination(
          ApiRoutes.getReviewsV2,
          page: page,
          limit: limit,
        ),
      );

      if (response.data['success'] != true) return null;

      final payload = response.data['data'] as Map<String, dynamic>?;
      if (payload == null) return null;

      final list = (payload['data'] as List<dynamic>?) ?? [];
      final pagination = payload['pagination'] as Map<String, dynamic>?;
      final total =
          JsonParse.toIntOrNull(pagination?['totalRecords']) ?? list.length;

      return MyReviewsResult(
        reviews: list
            .whereType<Map<String, dynamic>>()
            .map(UserReview.fromJson)
            .toList(),
        totalRecords: total,
      );
    } catch (e) {
      debugPrint('[ReviewService] fetchMyReviews error: $e');
      return null;
    }
  }

  static Future<bool> submitReview({
    required int storeId,
    required double rating,
    required String description,
    List<String> tags = const [],
    Map<int, int> serviceRatings = const {},
  }) async {
    try {
      final payload = <String, dynamic>{
        'store_id': storeId,
        'rating': rating,
        'description': description,
      };
      if (tags.isNotEmpty) {
        payload['tags'] = tags;
      }
      if (serviceRatings.isNotEmpty) {
        payload['service_ratings'] = serviceRatings.entries
            .map((e) => {'service_id': e.key, 'rating': e.value})
            .toList();
      }

      final response = await sl<DioClient>().post(
        ApiRoutes.addReview,
        data: payload,
      );
      return _isSuccessResponse(response);
    } catch (e) {
      debugPrint('[ReviewService] submitReview error: $e');
      return false;
    }
  }

  static Future<bool> updateReview({
    required int reviewId,
    required double rating,
    required String description,
  }) async {
    try {
      final response = await sl<DioClient>().patch(
        ApiRoutes.reviewV2ById(reviewId),
        data: {
          'rating': rating,
          'description': description,
        },
      );
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('[ReviewService] updateReview error: $e');
      return false;
    }
  }

  static Future<bool> deleteReview({required int reviewId}) async {
    try {
      final response = await sl<DioClient>().delete(
        ApiRoutes.reviewV2ById(reviewId),
      );
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('[ReviewService] deleteReview error: $e');
      return false;
    }
  }
}
