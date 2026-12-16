import 'package:dio/dio.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/network/api_exception.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';

/// Fetches campaign details, signature salons, and filtered offer salons for a
/// tapped banner from `POST /user/app/v2/banner/offers`.
abstract class BannerOfferRemoteDataSource {
  Future<BannerOfferResponseEntity> getBannerOffers({
    String? bannerId,
    required double latitude,
    required double longitude,
    int page = 1,
    int limit = 10,
    String sort = 'biggest_discount',
    String dealFilter = 'all',
    String? gender,
    double? minRating,
    int? maxPrice,
    double? maxDistance,
  });
}

class BannerOfferRemoteDataSourceImpl implements BannerOfferRemoteDataSource {
  const BannerOfferRemoteDataSourceImpl(this.dioClient);

  final DioClient dioClient;

  @override
  Future<BannerOfferResponseEntity> getBannerOffers({
    String? bannerId,
    required double latitude,
    required double longitude,
    int page = 1,
    int limit = 10,
    String sort = 'biggest_discount',
    String dealFilter = 'all',
    String? gender,
    double? minRating,
    int? maxPrice,
    double? maxDistance,
  }) async {
    try {
      final parsedId = bannerId != null ? int.tryParse(bannerId) : null;
      final body = <String, dynamic>{
        if (parsedId != null) 'bannerId': parsedId,
        'lat': latitude,
        'lng': longitude,
        'page': page,
        'limit': limit,
        'sort': sort,
        'dealFilter': dealFilter,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
        if (minRating != null) 'minRating': minRating,
        if (maxPrice != null) 'maxPrice': maxPrice,
        if (maxDistance != null) 'maxDistance': maxDistance,
      };

      final response = await dioClient.post(ApiRoutes.bannerOffers, data: body);
      final data = response.data;
      if (response.statusCode == 200 &&
          data is Map &&
          data['success'] == true &&
          data['data'] is Map) {
        return _parseResponse(Map<String, dynamic>.from(data['data'] as Map));
      }

      throw ServerException(
        message: (data is Map ? data['message']?.toString() : null) ??
            'Failed to load banner offers',
      );
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data is Map
            ? (e.response!.data['message']?.toString() ??
                'Failed to load banner offers')
            : (e.message ?? 'Network error loading banner offers'),
      );
    }
  }

  BannerOfferResponseEntity _parseResponse(Map<String, dynamic> data) {
    final campaignJson = Map<String, dynamic>.from(
      (data['campaign'] as Map?) ?? const <String, dynamic>{},
    );
    final signatureRaw = (data['signatureSalons'] as List?) ?? const [];
    final allOffersJson = Map<String, dynamic>.from(
      (data['allOffers'] as Map?) ?? const <String, dynamic>{},
    );
    final paginationJson = Map<String, dynamic>.from(
      (allOffersJson['pagination'] as Map?) ?? const <String, dynamic>{},
    );
    final salonsRaw = (allOffersJson['salons'] as List?) ?? const [];

    return BannerOfferResponseEntity(
      campaign: _parseCampaign(campaignJson),
      signatureSalons: signatureRaw
          .whereType<Map>()
          .map((m) => _parseSalon(Map<String, dynamic>.from(m)))
          .toList(),
      allOfferSalons: salonsRaw
          .whereType<Map>()
          .map((m) => _parseSalon(Map<String, dynamic>.from(m)))
          .toList(),
      page: JsonParse.toInt(paginationJson['page'], fallback: 1),
      limit: JsonParse.toInt(paginationJson['limit'], fallback: 10),
      totalRecords: JsonParse.toInt(paginationJson['totalRecords']),
      totalPages: JsonParse.toInt(paginationJson['totalPages'], fallback: 1),
    );
  }

  BannerCampaignEntity _parseCampaign(Map<String, dynamic> json) {
    final rawCollage = (json['collageImages'] as List?) ?? const [];
    final collageImages = rawCollage
        .map((e) => ImageUrlResolver.resolveCdnAsset(
              path: e?.toString(),
              imageBaseUrl: ApiRoutes.imageBaseUrl,
            ))
        .where((e) => e.isNotEmpty)
        .toList();

    final rawPerks = (json['perks'] as List?) ?? const [];
    final perks = rawPerks
        .whereType<Map>()
        .map((p) => CampaignPerkEntity(
              title: p['title']?.toString() ?? '',
              subtitle: p['subtitle']?.toString() ?? '',
              isAccent: p['isAccent'] == true,
            ))
        .where((p) => p.title.isNotEmpty)
        .toList();

    final endsAtRaw = json['endsAt']?.toString();
    final parsedEnd = endsAtRaw != null ? DateTime.tryParse(endsAtRaw) : null;

    return BannerCampaignEntity(
      bannerId: JsonParse.toIntOrNull(json['bannerId']),
      title: json['title']?.toString() ?? 'Special Offer',
      eyebrow: json['eyebrow']?.toString() ?? 'GLOUP · SPECIAL OFFER',
      headlinePrefix: json['headlinePrefix']?.toString() ?? 'Services from',
      heroPriceLabel: json['heroPriceLabel']?.toString() ?? '₹9',
      subtitle: json['subtitle']?.toString() ?? '',
      endsAt: (parsedEnd ?? DateTime.now().add(const Duration(days: 4))).toLocal(),
      tillLabel: json['tillLabel']?.toString() ?? '',
      collageImages: collageImages,
      perks: perks,
      signatureSectionEyebrow:
          json['signatureSectionEyebrow']?.toString() ?? 'HANDPICKED',
      signatureSectionTitle:
          json['signatureSectionTitle']?.toString() ?? 'Signature salons',
      allOffersEyebrow: json['allOffersEyebrow']?.toString() ?? 'ALL OFFERS',
      allOffersSuffix: json['allOffersSuffix']?.toString() ?? 'salons on offer',
      terms: json['terms']?.toString() ?? '',
      shareText: json['shareText']?.toString() ?? '',
    );
  }

  BannerOfferSalonEntity _parseSalon(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final rawGallery = json['images'] as List?;
    final gallery = ImageUrlResolver.resolveStoreGallery(
      images: rawGallery,
      primaryImage: json['salonImage']?.toString(),
      logo: json['logo']?.toString(),
      storeId: id,
      imageBaseUrl: ApiRoutes.imageBaseUrl,
    );
    final image = gallery.isNotEmpty
        ? gallery.first
        : ImageUrlResolver.resolveStoreImage(
            path: json['salonImage']?.toString(),
            storeId: id,
            imageBaseUrl: ApiRoutes.imageBaseUrl,
          );

    final rawFeatured = (json['featuredDeals'] as List?) ?? const [];
    final featuredDeals = rawFeatured
        .whereType<Map>()
        .map((d) => BannerSalonDealEntity(
              name: d['name']?.toString() ?? '',
              discountedPrice: JsonParse.toInt(d['discountedPrice']),
              originalPrice: JsonParse.toIntOrNull(d['price']),
              discountPercent: JsonParse.toInt(d['discountPercent']),
            ))
        .where((d) => d.name.isNotEmpty)
        .toList();

    final rawHighlight = json['highlightDeal'];
    BannerHighlightDealEntity? highlightDeal;
    if (rawHighlight is Map) {
      final orig = JsonParse.toIntOrNull(rawHighlight['originalPrice']);
      final disc = JsonParse.toInt(rawHighlight['discountedPrice']);
      highlightDeal = BannerHighlightDealEntity(
        badgeText: rawHighlight['badgeText']?.toString() ?? '₹$disc',
        isFlatPrice: rawHighlight['isFlatPrice'] == true,
        serviceName: rawHighlight['serviceName']?.toString() ?? '',
        discountedPrice: disc,
        originalPrice: (orig != null && orig > disc) ? orig : null,
        discountPercent: JsonParse.toInt(rawHighlight['discountPercent']),
      );
    }

    return BannerOfferSalonEntity(
      id: id,
      salonName: json['salonName']?.toString() ?? '',
      salonImage: image,
      rating: JsonParse.toDouble(json['rating']),
      reviewCount: JsonParse.toInt(json['reviewCount']),
      distanceKm: JsonParse.toDouble(json['distance']),
      area: json['area']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      salonType: (json['salontype'] ?? json['store_type'])?.toString(),
      isFavorite: json['isFavorite'] == true,
      isSignature: json['isSignature'] == true,
      dealsCount: JsonParse.toInt(json['dealsCount']),
      nextSlotShort: json['nextSlotShort']?.toString(),
      featuredDeals: featuredDeals,
      highlightDeal: highlightDeal,
      moreDealsLabel: json['moreDealsLabel']?.toString(),
    );
  }
}
