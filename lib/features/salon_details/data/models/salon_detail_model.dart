import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/core/utils/salon_address_formatter.dart';

class SalonDetailModel {
  final int id;
  final String name;
  final bool isNew;
  final bool isPremium;
  final double rating;
  final int reviewCount;
  final String gender; // 'Unisex', 'Men', 'Women'
  final String address;
  final bool isOpen;
  final String openingTime;
  final String closingTime;
  final List<String> languages;
  final List<String> images;
  final String about;
  final List<ServiceModel> services;
  final List<AmbientModel> ambients;
  final List<TeamMemberModel> teamMembers;
  final List<ReviewModel> reviews;
  final List<Map<String, dynamic>> reviewTopics; // {key, label, count}
  final Map<String, String> openingHours; // day: hours
  final LocationModel location;
  final String? phone;

  SalonDetailModel({
    required this.id,
    required this.name,
    this.isNew = false,
    this.isPremium = false,
    required this.rating,
    required this.reviewCount,
    required this.gender,
    required this.address,
    required this.isOpen,
    required this.openingTime,
    required this.closingTime,
    required this.languages,
    required this.images,
    required this.about,
    required this.services,
    required this.ambients,
    required this.teamMembers,
    required this.reviews,
    this.reviewTopics = const [],
    required this.openingHours,
    required this.location,
    this.phone,
  });

  factory SalonDetailModel.fromJson(
    Map<String, dynamic> json, {
    String? imageBaseUrl,
  }) {
    // Handle both direct data and nested data structure
    final data = json['data'] ?? json;
    final salonID = data['id']?.toString() ?? '';

    final imagesList = ImageUrlResolver.resolveStoreGallery(
      images: data['images'] as List<dynamic>?,
      primaryImage: data['salonImage']?.toString() ?? data['image']?.toString(),
      logo: data['logo']?.toString(),
      storeId: salonID,
      imageBaseUrl: imageBaseUrl,
    );

    return SalonDetailModel(
      id: data['id'] ?? 0,
      name: data['name'] ?? '',
      isNew: data['isNew'] ?? false,
      isPremium: (data['isPremium'] == 1 || data['isPremium'] == true),
      rating: double.tryParse(data['rating']?.toString() ?? '0') ?? 0.0,
      reviewCount: data['reviewCount'] ?? 0,
      gender: data['gender'] ?? 'Unisex',
      address: SalonAddressFormatter.dedupeFullAddress(
        data['location']?['address']?.toString() ??
            data['address']?.toString() ??
            '',
      ),
      isOpen: data['isOpen'] ?? false,
      openingTime: data['openingTime'] ?? '',
      closingTime: data['closingTime'] ?? '',
      languages: List<String>.from(data['languages'] ?? []),
      images: imagesList,
      about: data['about'] ?? '',
      services: (data['services'] as List?)
              ?.map((e) => ServiceModel.fromJson(e))
              .toList() ??
          [],
      ambients: (data['ambients'] as List?)
              ?.map((e) => AmbientModel.fromJson(e))
              .toList() ??
          [],
      teamMembers: (data['teamMembers'] as List?)
              ?.map((e) =>
                  TeamMemberModel.fromJson(e, imageBaseUrl: imageBaseUrl))
              .toList() ??
          [],
      reviews: (data['reviews'] as List?)
              ?.map((e) => ReviewModel.fromJson(e, imageBaseUrl: imageBaseUrl))
              .toList() ??
          [],
      reviewTopics: (data['reviewTopics'] as List?)
              ?.whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList() ??
          const [],
      openingHours: (data['openingHours'] as Map<String, dynamic>? ?? {}).map(
        (day, hours) {
          if (hours is Map) {
            final open = hours['open'] ?? '';
            final close = hours['close'] ?? '';
            return MapEntry(
                day,
                open.isNotEmpty && close.isNotEmpty
                    ? '$open - $close'
                    : 'Closed');
          }
          return MapEntry(day, hours?.toString() ?? 'Closed');
        },
      ),
      location: data['location'] != null
          ? LocationModel.fromJson(data['location'])
          : LocationModel(latitude: 0, longitude: 0, address: ''),
      phone: data['phone']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'isNew': isNew,
      'isPremium': isPremium,
      'rating': rating,
      'reviewCount': reviewCount,
      'gender': gender,
      'address': address,
      'isOpen': isOpen,
      'openingTime': openingTime,
      'closingTime': closingTime,
      'languages': languages,
      'images': images,
      'about': about,
      'services': services.map((e) => e.toJson()).toList(),
      'ambients': ambients.map((e) => e.toJson()).toList(),
      'teamMembers': teamMembers.map((e) => e.toJson()).toList(),
      'reviews': reviews.map((e) => e.toJson()).toList(),
      'openingHours': openingHours,
      'location': location.toJson(),
      'phone': phone,
    };
  }
}

String _normalizeCategoryName(String? raw) {
  final cleaned = (raw ?? 'Featured')
      .replaceAll(RegExp(r'\s*-\s*[MFmf]\b'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return 'Featured';

  final lower = cleaned.toLowerCase();
  if (lower.contains('spa') ||
      lower.contains('massage') ||
      lower.contains('scalp')) {
    return 'Spa';
  }
  if (lower.contains('hair') || lower == 'trim' || lower.startsWith('trim ')) {
    return 'Hair';
  }
  if (lower.contains('skin') ||
      lower.contains('facial') ||
      lower.contains('thread') ||
      lower.contains('wax') ||
      lower.contains('bleach') ||
      lower.contains('detan')) {
    return 'Skin';
  }
  if (lower.contains('makeup') || lower.contains('bridal')) {
    return 'Makeup';
  }
  if (lower.contains('nail') ||
      lower.contains('manicure') ||
      lower.contains('pedicure')) {
    return 'Nails';
  }
  if (lower.contains('beard') || lower.contains('shave')) {
    return 'Beard';
  }
  return cleaned;
}

String? _parseServiceFor(Map<String, dynamic> json) {
  final raw = json['serviceFor'] ??
      json['service_for'] ??
      json['gender'] ??
      json['sex'] ??
      json['for'];
  if (raw == null) return null;
  final value = raw.toString().toLowerCase().trim();
  if (value.contains('female') || value.contains('women')) return 'female';
  if (value.contains('male') || value == 'men' || value == 'm') {
    return 'male';
  }
  if (value == 'f') return 'female';
  return value;
}

class ServiceModel {
  final int id;
  final String name;
  final String duration;
  final double price;
  final double? originalPrice;
  final String? discountPercentage;
  final bool isPopular;
  final String category;
  final String? serviceFor;
  final String? categoryImage;

  ServiceModel({
    required this.id,
    required this.name,
    required this.duration,
    required this.price,
    this.originalPrice,
    this.discountPercentage,
    this.isPopular = false,
    required this.category,
    this.serviceFor,
    this.categoryImage,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    double parseMoney(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) {
        return double.tryParse(
              value.replaceAll(RegExp(r'[₹,\s]'), '').trim(),
            ) ??
            0.0;
      }
      return 0.0;
    }

    final price = parseMoney(json['price'] ?? json['amount']);

    // Strikethrough: fakePrice if present, else originalPrice/mrp from API.
    final fakeRaw = json['fakePrice'] ?? json['fake_price'];
    final fallbackRaw = json['originalPrice'] ?? json['mrp'];
    final fakePrice = fakeRaw == null ? null : parseMoney(fakeRaw);
    final fallbackOriginal =
        fallbackRaw == null ? null : parseMoney(fallbackRaw);

    double? originalPrice;
    if (fakePrice != null && fakePrice > price) {
      originalPrice = fakePrice;
    } else if (fallbackOriginal != null && fallbackOriginal > price) {
      originalPrice = fallbackOriginal;
    }

    String? discountPercentage = json['discountPercentage']?.toString();
    // Keep % in sync with the price we actually strike through.
    if (originalPrice != null &&
        originalPrice > price &&
        fakePrice != null &&
        fakePrice > price) {
      discountPercentage =
          '${((originalPrice - price) / originalPrice * 100).round()}%';
    }

    return ServiceModel(
      id: (json['id'] ?? 0) is int
          ? json['id'] ?? 0
          : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      duration: json['duration'] ?? '',
      price: price,
      originalPrice: originalPrice,
      discountPercentage: discountPercentage,
      isPopular: json['isPopular'] ?? false,
      category: _normalizeCategoryName(json['category']?.toString()),
      serviceFor: _parseServiceFor(json),
      categoryImage: (json['categoryImage'] ?? json['category_image'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'duration': duration,
      'price': price,
      'originalPrice': originalPrice,
      'discountPercentage': discountPercentage,
      'isPopular': isPopular,
      'category': category,
      'serviceFor': serviceFor,
      if (categoryImage != null) 'categoryImage': categoryImage,
    };
  }
}

class AmbientModel {
  final String id;
  final String icon; // icon name or code
  final String label;

  AmbientModel({
    required this.id,
    required this.icon,
    required this.label,
  });

  factory AmbientModel.fromJson(Map<String, dynamic> json) {
    return AmbientModel(
      id: json['id'] ?? '',
      icon: json['icon'] ?? '',
      label: json['label'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'icon': icon,
      'label': label,
    };
  }
}

class TeamMemberModel {
  final String id;
  final String name;
  final String role;
  final String imageUrl;

  TeamMemberModel({
    required this.id,
    required this.name,
    required this.role,
    required this.imageUrl,
  });

  factory TeamMemberModel.fromJson(
    Map<String, dynamic> json, {
    String? imageBaseUrl,
  }) {
    final fullImageUrl = ImageUrlResolver.resolveTeamMemberImage(
      path: json['imageUrl']?.toString(),
      imageBaseUrl: imageBaseUrl,
    );

    return TeamMemberModel(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      role: json['role'] ?? '',
      imageUrl: fullImageUrl,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'role': role,
      'imageUrl': imageUrl,
    };
  }
}

class ReviewModel {
  final String id;
  final String userName;
  final String? userImage;
  final String timeAgo;
  final double rating;
  final String reviewText;

  ReviewModel({
    required this.id,
    required this.userName,
    this.userImage,
    required this.timeAgo,
    required this.rating,
    required this.reviewText,
  });

  factory ReviewModel.fromJson(
    Map<String, dynamic> json, {
    String? imageBaseUrl,
  }) {
    final fullUserImageUrl = ImageUrlResolver.resolveProfileImage(
      path: json['userImage']?.toString(),
      imageBaseUrl: imageBaseUrl,
    );

    return ReviewModel(
      id: json['id'] ?? '',
      userName: json['userName'] ?? '',
      userImage: fullUserImageUrl,
      timeAgo: json['timeAgo'] ?? '',
      rating: (json['rating'] ?? 0).toDouble(),
      reviewText: json['reviewText'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userName': userName,
      'userImage': userImage,
      'timeAgo': timeAgo,
      'rating': rating,
      'reviewText': reviewText,
    };
  }
}

class LocationModel {
  final double latitude;
  final double longitude;
  final String address;

  LocationModel({
    required this.latitude,
    required this.longitude,
    required this.address,
  });

  factory LocationModel.fromJson(Map<String, dynamic> json) {
    return LocationModel(
      latitude: double.tryParse(json['latitude']?.toString() ?? '0') ?? 0.0,
      longitude: double.tryParse(json['longitude']?.toString() ?? '0') ?? 0.0,
      address: SalonAddressFormatter.dedupeFullAddress(
        json['address']?.toString() ?? '',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
    };
  }
}
