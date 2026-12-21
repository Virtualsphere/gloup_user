import 'package:equatable/equatable.dart';

/// Carousel Banner Entity
class CarouselBannerEntity extends Equatable {
  final String id;
  final String imageUrl;
  final String? name;
  final String? color;
  final String? storeId;

  const CarouselBannerEntity({
    required this.id,
    required this.imageUrl,
    this.name,
    this.color,
    this.storeId,
  });

  @override
  List<Object?> get props => [id, imageUrl, name, color, storeId];
}

/// Salon Entity
class SalonEntity extends Equatable {
  final String id;
  final String salonName;
  final String salonImage;
  final List<String> images;
  final double rating;
  final int reviewCount;
  final double distance; // in km
  final bool isPremium;
  final bool isFavorite;
  final String? serviceName;
  final double? servicePrice;
  final String? address;
  final List<String> categories;
  final List<String> languageCodes;

  const SalonEntity({
    required this.id,
    required this.salonName,
    required this.salonImage,
    required this.images,
    required this.rating,
    required this.reviewCount,
    required this.distance,
    this.isPremium = false,
    this.isFavorite = false,
    this.serviceName,
    this.servicePrice,
    required this.address,
    required this.categories,
    required this.languageCodes,
  });

  @override
  List<Object?> get props => [
        id,
        salonName,
        salonImage,
        images,
        rating,
        reviewCount,
        distance,
        isPremium,
        isFavorite,
        serviceName,
        servicePrice,
        address,
        categories,
        languageCodes,
      ];
}
