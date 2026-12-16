import 'package:equatable/equatable.dart';

/// Highlight perk item inside the overlapping white 3-column strip.
class CampaignPerkEntity extends Equatable {
  const CampaignPerkEntity({
    required this.title,
    required this.subtitle,
    this.isAccent = false,
  });

  final String title;
  final String subtitle;
  final bool isAccent;

  @override
  List<Object?> get props => [title, subtitle, isAccent];
}

/// Top-level banner campaign metadata returned by `POST /v2/banner/offers`.
class BannerCampaignEntity extends Equatable {
  const BannerCampaignEntity({
    this.bannerId,
    required this.title,
    required this.eyebrow,
    required this.headlinePrefix,
    required this.heroPriceLabel,
    required this.subtitle,
    required this.endsAt,
    required this.tillLabel,
    required this.collageImages,
    required this.perks,
    required this.signatureSectionEyebrow,
    required this.signatureSectionTitle,
    required this.allOffersEyebrow,
    required this.allOffersSuffix,
    required this.terms,
    required this.shareText,
  });

  final int? bannerId;
  final String title;
  final String eyebrow;
  final String headlinePrefix;
  final String heroPriceLabel;
  final String subtitle;
  final DateTime endsAt;
  final String tillLabel;
  final List<String> collageImages;
  final List<CampaignPerkEntity> perks;
  final String signatureSectionEyebrow;
  final String signatureSectionTitle;
  final String allOffersEyebrow;
  final String allOffersSuffix;
  final String terms;
  final String shareText;

  @override
  List<Object?> get props => [
        bannerId,
        title,
        eyebrow,
        headlinePrefix,
        heroPriceLabel,
        subtitle,
        endsAt,
        tillLabel,
        collageImages,
        perks,
        signatureSectionEyebrow,
        signatureSectionTitle,
        allOffersEyebrow,
        allOffersSuffix,
        terms,
        shareText,
      ];
}

/// Deal tile displayed inside a signature salon card (e.g. "Haircut & blow dry ₹9 ₹499").
class BannerSalonDealEntity extends Equatable {
  const BannerSalonDealEntity({
    required this.name,
    required this.discountedPrice,
    this.originalPrice,
    this.discountPercent = 0,
  });

  final String name;
  final int discountedPrice;
  final int? originalPrice;
  final int discountPercent;

  @override
  List<Object?> get props => [
        name,
        discountedPrice,
        originalPrice,
        discountPercent,
      ];
}

/// Highlight green deal box shown inside an All-Offers vertical salon row.
class BannerHighlightDealEntity extends Equatable {
  const BannerHighlightDealEntity({
    required this.badgeText,
    required this.isFlatPrice,
    required this.serviceName,
    required this.discountedPrice,
    this.originalPrice,
    this.discountPercent = 0,
  });

  final String badgeText;
  final bool isFlatPrice;
  final String serviceName;
  final int discountedPrice;
  final int? originalPrice;
  final int discountPercent;

  @override
  List<Object?> get props => [
        badgeText,
        isFlatPrice,
        serviceName,
        discountedPrice,
        originalPrice,
        discountPercent,
      ];
}

/// Salon card returned inside both `signatureSalons` and `allOffers.salons`.
class BannerOfferSalonEntity extends Equatable {
  const BannerOfferSalonEntity({
    required this.id,
    required this.salonName,
    required this.salonImage,
    required this.rating,
    required this.reviewCount,
    required this.distanceKm,
    required this.area,
    required this.city,
    this.salonType,
    this.isFavorite = false,
    this.isSignature = false,
    this.dealsCount = 0,
    this.nextSlotShort,
    this.featuredDeals = const <BannerSalonDealEntity>[],
    this.highlightDeal,
    this.moreDealsLabel,
  });

  final String id;
  final String salonName;
  final String salonImage;
  final double rating;
  final int reviewCount;
  final double distanceKm;
  final String area;
  final String city;
  final String? salonType;
  final bool isFavorite;
  final bool isSignature;
  final int dealsCount;
  final String? nextSlotShort;
  final List<BannerSalonDealEntity> featuredDeals;
  final BannerHighlightDealEntity? highlightDeal;
  final String? moreDealsLabel;

  String get metadataLine {
    final location = area.isNotEmpty
        ? area
        : (city.isNotEmpty ? city : 'Nearby');
    final gender = _formatGender(salonType);
    final parts = <String>[
      location,
      if (distanceKm > 0) '${distanceKm.toStringAsFixed(1)} km',
      if (gender != null) gender,
    ];
    return parts.join(' · ');
  }

  static String? _formatGender(String? raw) {
    final v = raw?.toLowerCase().trim() ?? '';
    if (v.isEmpty) return null;
    if (v.contains('unisex')) return 'Unisex';
    if (v.contains('female') || v == 'women') return 'Women';
    if (v.contains('male') || v == 'men') return 'Men';
    return null;
  }

  @override
  List<Object?> get props => [
        id,
        salonName,
        salonImage,
        rating,
        reviewCount,
        distanceKm,
        area,
        city,
        salonType,
        isFavorite,
        isSignature,
        dealsCount,
        nextSlotShort,
        featuredDeals,
        highlightDeal,
        moreDealsLabel,
      ];
}

/// Complete response from `POST /user/app/v2/banner/offers`.
class BannerOfferResponseEntity extends Equatable {
  const BannerOfferResponseEntity({
    required this.campaign,
    required this.signatureSalons,
    required this.allOfferSalons,
    required this.page,
    required this.limit,
    required this.totalRecords,
    required this.totalPages,
  });

  final BannerCampaignEntity campaign;
  final List<BannerOfferSalonEntity> signatureSalons;
  final List<BannerOfferSalonEntity> allOfferSalons;
  final int page;
  final int limit;
  final int totalRecords;
  final int totalPages;

  @override
  List<Object?> get props => [
        campaign,
        signatureSalons,
        allOfferSalons,
        page,
        limit,
        totalRecords,
        totalPages,
      ];
}
