import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/core/utils/salon_address_formatter.dart';
import 'package:tressy/shared/domain/entities/offer_badge.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';

/// Shared Pagination Model
class PaginationModel {
  final int page;
  final int limit;
  final int totalRecords;
  final int totalPages;

  PaginationModel({
    required this.page,
    required this.limit,
    required this.totalRecords,
    required this.totalPages,
  });

  factory PaginationModel.fromJson(Map<String, dynamic> json) {
    return PaginationModel(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 10,
      totalRecords: json['totalRecords'] ?? 0,
      totalPages: json['totalPages'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'page': page,
      'limit': limit,
      'totalRecords': totalRecords,
      'totalPages': totalPages,
    };
  }
}

/// Shared Salon Model
class SalonModel {
  final String id;
  final String salonName;
  final String salonImage;
  final List<String> images;
  final double rating;
  final int reviewCount;
  final double distance;
  final String address;
  final String displayAddress;
  final bool isPremium;
  final bool isFavorite;
  final String? serviceName;
  final double? servicePrice;
  final List<Map<String, dynamic>>? dynamicServices;
  final OfferBadge? offerBadge;
  final String? salonType;
  final String? nextSlot;
  final bool? isOpen;
  final List<String> categories;
  final List<String> languageCodes;

  SalonModel({
    required this.id,
    required this.salonName,
    required this.salonImage,
    required this.images,
    required this.rating,
    required this.reviewCount,
    required this.distance,
    required this.address,
    required this.displayAddress,
    this.isPremium = false,
    this.isFavorite = false,
    this.serviceName,
    this.servicePrice,
    this.dynamicServices,
    this.offerBadge,
    this.salonType,
    this.nextSlot,
    this.isOpen,
    required this.categories,
    required this.languageCodes,
  });

  factory SalonModel.fromJson(
    Map<String, dynamic> json, {
    String? imageBaseUrl,
  }) {
    final salonId = json['id']?.toString() ?? '';

    final gallery = ImageUrlResolver.resolveStoreGallery(
      images: json['images'] as List<dynamic>?,
      primaryImage: json['salonImage']?.toString(),
      logo: json['logo']?.toString(),
      storeId: salonId,
      imageBaseUrl: imageBaseUrl,
    );

    final salonImage = gallery.isNotEmpty
        ? gallery.first
        : ImageUrlResolver.resolveStoreImage(
            path: json['salonImage']?.toString(),
            storeId: salonId,
            imageBaseUrl: imageBaseUrl,
          );

    final rawAddress = json['address']?.toString() ?? '';
    final area = json['area']?.toString();
    final city = json['city']?.toString();
    final displayAddress = _resolveDisplayAddress(
      rawAddress: rawAddress,
      area: area,
      city: city,
    );

    return SalonModel(
      id: salonId,
      salonName: json['salonName'] ?? '',
      salonImage: salonImage,
      images: gallery.isNotEmpty
          ? gallery
          : (salonImage.isNotEmpty ? [salonImage] : []),
      rating: JsonParse.toDouble(json['rating']),
      reviewCount: JsonParse.toInt(json['reviewCount']),
      distance: JsonParse.toDouble(json['distance']),
      isPremium: json['isPremium'] ?? false,
      isFavorite: json['isFavorite'] ?? false,
      serviceName: json['serviceName'],
      servicePrice: JsonParse.toDoubleOrNull(json['servicePrice']),
      dynamicServices: _parseDynamicServices(
        json['dynamicServices'] ??
            json['dynamic_services'] ??
            json['highlightedServices'],
        imageBaseUrl: imageBaseUrl,
      ),
      offerBadge: OfferBadge.tryParse(json['offerBadge']),
      salonType: (json['salonGender'] ??
              json['gender'] ??
              json['salontype'] ??
              json['store_type'] ??
              json['storeType'])
          ?.toString(),
      nextSlot: (json['nextSlot'] ?? json['next_slot'])?.toString(),
      isOpen: json['isOpen'] is bool
          ? json['isOpen'] as bool
          : (json['is_open'] is bool ? json['is_open'] as bool : null),
      address: rawAddress.isNotEmpty ? rawAddress : 'Not available',
      displayAddress: displayAddress,
      categories: List<String>.from(json['categories'] ?? []),
      languageCodes: List<String>.from(json['languageCodes'] ?? []),
    );
  }

  /// Highlighted services badge payload:
  /// [{id, name, price, discountedPrice, duration, serviceFor, categoryName, categoryImage}, ...]
  static List<Map<String, dynamic>>? _parseDynamicServices(
    dynamic raw, {
    String? imageBaseUrl,
  }) {
    if (raw is! List || raw.isEmpty) return null;

    final services = <Map<String, dynamic>>[];
    final seen = <String>{};

    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final name = map['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;

      final discounted = map['discountedPrice'] ?? map['discounted_price'];
      final price = map['price'] ?? map['amount'];
      if (discounted == null && price == null) continue;

      final key = '$name|${discounted ?? price}';
      if (!seen.add(key)) continue;

      final rawCatImg =
          (map['categoryImage'] ?? map['category_image'])?.toString().trim();
      final resolvedCatImg = (rawCatImg != null && rawCatImg.isNotEmpty)
          ? ImageUrlResolver.resolveCdnAsset(
              path: rawCatImg,
              imageBaseUrl: imageBaseUrl,
            )
          : '';

      services.add({
        if (map['id'] != null) 'id': map['id'],
        'name': name,
        'price': price,
        'discountedPrice': discounted ?? price,
        if (map['duration'] != null) 'duration': map['duration'],
        if ((map['serviceFor'] ?? map['service_for']) != null)
          'serviceFor': map['serviceFor'] ?? map['service_for'],
        if ((map['serviceCategory'] ?? map['service_category']) != null)
          'serviceCategory': map['serviceCategory'] ?? map['service_category'],
        if ((map['categoryName'] ?? map['category_name']) != null)
          'categoryName': map['categoryName'] ?? map['category_name'],
        if (resolvedCatImg.isNotEmpty) 'categoryImage': resolvedCatImg,
      });
    }

    return services.isEmpty ? null : services;
  }

  static String _resolveDisplayAddress({
    required String rawAddress,
    String? area,
    String? city,
  }) {
    final trimmedArea = area?.trim() ?? '';
    final trimmedCity = city?.trim() ?? '';

    if (trimmedArea.isNotEmpty && trimmedCity.isNotEmpty) {
      if (trimmedArea.toLowerCase() == trimmedCity.toLowerCase()) {
        return trimmedCity;
      }
      return '$trimmedArea, $trimmedCity';
    }
    if (trimmedCity.isNotEmpty) return trimmedCity;
    if (trimmedArea.isNotEmpty) return trimmedArea;
    return SalonAddressFormatter.areaAndCity(rawAddress);
  }

  /// Convert model to entity
  SalonEntity toEntity() {
    return SalonEntity(
      id: id,
      salonName: salonName,
      salonImage: salonImage,
      images: images,
      rating: rating,
      reviewCount: reviewCount,
      distance: distance,
      address: address,
      displayAddress: displayAddress,
      isPremium: isPremium,
      isFavorite: isFavorite,
      serviceName: serviceName,
      servicePrice: servicePrice,
      dynamicServices: dynamicServices,
      offerBadge: offerBadge,
      salonType: salonType,
      nextSlot: nextSlot,
      isOpen: isOpen,
      categories: categories,
      languageCodes: languageCodes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'salonName': salonName,
      'salonImage': salonImage,
      'images': images,
      'rating': rating,
      'reviewCount': reviewCount,
      'distance': distance,
      'isPremium': isPremium,
      'isFavorite': isFavorite,
      'serviceName': serviceName,
      'servicePrice': servicePrice,
      'dynamicServices': dynamicServices,
      'offerBadge': offerBadge?.toJson(),
      'salontype': salonType,
      'nextSlot': nextSlot,
      'address': address,
      'displayAddress': displayAddress,
      'categories': categories,
      'languageCodes': languageCodes,
    };
  }
}

/// Shared Salons Response Model
class SalonsResponseModel {
  final PaginationModel pagination;
  final List<SalonModel> salons;

  SalonsResponseModel({
    required this.pagination,
    required this.salons,
  });

  factory SalonsResponseModel.fromJson(
    Map<String, dynamic> json, {
    String? imageBaseUrl,
  }) {
    final paginationJson = json['pagination'] as Map<String, dynamic>? ?? {};
    final salonsJson = json['data'] as List<dynamic>? ?? [];

    return SalonsResponseModel(
      pagination: PaginationModel.fromJson(paginationJson),
      salons: salonsJson
          .map((salonJson) => SalonModel.fromJson(
                salonJson,
                imageBaseUrl: imageBaseUrl,
              ))
          .toList(),
    );
  }
}
