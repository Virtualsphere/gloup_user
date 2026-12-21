import 'dart:math' as math;

import 'package:tressy/features/location/data/saved_address.dart';

/// Backend-backed nearby locality entry with clustered centroid & salon count.
class NearbyLocalityItem {
  final String area;
  final String city;
  final String displayName;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final int? salonCount;

  const NearbyLocalityItem({
    required this.area,
    required this.city,
    required this.displayName,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    this.salonCount,
  });

  factory NearbyLocalityItem.fromJson(Map<String, dynamic> json) {
    final area = (json['area'] ?? json['displayName'] ?? '').toString().trim();
    final city = (json['city'] ?? '').toString().trim();
    final display = (json['displayName'] ?? area).toString().trim();
    final rawDist = json['distanceKm'] ?? json['distance_km'] ?? 0;
    final rawCount = json['salonCount'] ?? json['salon_count'];

    return NearbyLocalityItem(
      area: area,
      city: city,
      displayName: display.isNotEmpty ? display : area,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      distanceKm: (rawDist as num?)?.toDouble() ?? 0,
      salonCount: rawCount is num ? rawCount.toInt() : int.tryParse('$rawCount'),
    );
  }

  /// Result payload expected by `HomePage` / `LocationProvider`.
  Map<String, dynamic> toLocationResult() => {
        'city': city.isNotEmpty ? city : area,
        'area': area,
        'latitude': latitude,
        'longitude': longitude,
      };
}

/// View-model wrapping a [SavedAddress] with selection, city-switch & distance.
class AnnotatedSavedAddress {
  final SavedAddress address;
  final bool isSelected;
  final bool switchesCity;
  final double? distanceKm;
  final String? distanceLabel;

  const AnnotatedSavedAddress({
    required this.address,
    required this.isSelected,
    required this.switchesCity,
    this.distanceKm,
    this.distanceLabel,
  });
}

/// Pure geospatial, ranking, normalization, and formatting algorithms used by
/// the Location Picker flow (`21b Select location — saved & nearby`).
class LocationAlgorithms {
  LocationAlgorithms._();

  static const double _earthRadiusKm = 6371.0;

  /// Selection threshold in km (50 meters), matching GPS jitter tolerance.
  static const double selectedRadiusKm = 0.05;

  static const Map<String, String> _cityAliases = {
    'bangalore': 'bengaluru',
    'bombay': 'mumbai',
    'madras': 'chennai',
    'calcutta': 'kolkata',
    'gurgaon': 'gurugram',
    'poona': 'pune',
    'trivandrum': 'thiruvananthapuram',
    'cochin': 'kochi',
    'mysore': 'mysuru',
    'baroda': 'vadodara',
    'mangalore': 'mangaluru',
    'benares': 'varanasi',
  };

  /// WGS-84 great-circle Haversine distance in kilometers.
  static double haversineDistanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  /// Normalizes a city string (`" Chennai "` -> `"chennai"`, `"Bangalore"` -> `"bengaluru"`).
  static String normalizeCityName(String raw) {
    final cleaned = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return _cityAliases[cleaned] ?? cleaned;
  }

  /// Returns `true` when [a] and [b] refer to the same canonical city.
  static bool isSameCity(String a, String b) {
    final na = normalizeCityName(a);
    final nb = normalizeCityName(b);
    if (na.isEmpty || nb.isEmpty) return true;
    return na == nb;
  }

  /// Compact Figma distance string: `"0.4 km"` (< 10 km) or `"346 km"` (>= 10 km).
  static String formatCompactDistanceKm(double distanceKm) {
    final safe = distanceKm.isFinite && distanceKm >= 0 ? distanceKm : 0.0;
    if (safe < 10) {
      return '${safe.toStringAsFixed(1)} km';
    }
    return '${safe.round()} km';
  }

  /// Nearby locality subtitle matching Figma 21b (`"1.1 km · 38 salons"`).
  static String formatLocalitySubtitle(double distanceKm, int? salonCount) {
    final dist = formatCompactDistanceKm(distanceKm);
    if (salonCount == null || salonCount <= 0) {
      return dist;
    }
    final unit = salonCount == 1 ? 'salon' : 'salons';
    return '$dist · $salonCount $unit';
  }

  /// Formats reverse-geocoded segments cleanly without plus codes or duplicates.
  static String formatCurrentAddressLine({
    String? street,
    String? subLocality,
    String? locality,
    String? administrativeArea,
    String? postalCode,
  }) {
    bool isUseful(String? s) {
      final t = s?.trim() ?? '';
      return t.isNotEmpty && !t.contains('+');
    }

    final parts = <String>[];
    void addUnique(String? raw) {
      if (!isUseful(raw)) return;
      final t = raw!.trim();
      final lower = t.toLowerCase();
      if (!parts.any((p) => p.toLowerCase() == lower)) {
        parts.add(t);
      }
    }

    addUnique(street);
    addUnique(subLocality);
    addUnique(locality);
    if (parts.length < 2) {
      addUnique(administrativeArea);
    }

    final base = parts.join(', ');
    final pin = postalCode?.trim() ?? '';
    if (base.isEmpty) return pin;
    if (pin.isEmpty || base.contains(pin)) return base;
    return '$base $pin';
  }

  /// Extracts clean `{city, area}` from reverse-geocoded fields + prediction fallback
  /// without swapping city and locality.
  static ({String city, String area}) extractCityAndArea({
    String? locality,
    String? administrativeArea,
    String? subLocality,
    String? thoroughfare,
    String? mainText,
    String? fallbackDescription,
  }) {
    String clean(String? v) =>
        (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');

    final resolvedCity = clean(locality).isNotEmpty
        ? clean(locality)
        : clean(administrativeArea);

    String resolvedArea = clean(subLocality);
    if (resolvedArea.isEmpty && isSameCity(clean(mainText), resolvedCity) == false) {
      resolvedArea = clean(mainText);
    }
    if (resolvedArea.isEmpty) {
      resolvedArea = clean(thoroughfare);
    }
    if (resolvedArea.isEmpty && clean(fallbackDescription).isNotEmpty) {
      resolvedArea = clean(fallbackDescription).split(',').first.trim();
    }

    return (
      city: resolvedCity.isNotEmpty ? resolvedCity : resolvedArea,
      area: resolvedArea,
    );
  }

  /// Annotates and ranks saved addresses for the 21b screen:
  /// - Selected address pinned first, then `Home -> Work -> Other`, tie-broken by distance.
  /// - Computes Haversine distance to GPS position (when available).
  /// - Uses canonical city comparison for cross-city notices.
  static List<AnnotatedSavedAddress> annotateAndRankSavedAddresses({
    required List<SavedAddress> addresses,
    required double activeLatitude,
    required double activeLongitude,
    required String activeCity,
    double? gpsLatitude,
    double? gpsLongitude,
  }) {
    final hasGps = gpsLatitude != null && gpsLongitude != null;

    final items = addresses.map((address) {
      final activeDistKm = haversineDistanceKm(
        activeLatitude,
        activeLongitude,
        address.latitude,
        address.longitude,
      );
      final isSelected = activeDistKm <= selectedRadiusKm;
      final switchesCity = address.city.trim().isNotEmpty &&
          activeCity.trim().isNotEmpty &&
          !isSameCity(address.city, activeCity);

      final double? gpsDistKm = hasGps
          ? haversineDistanceKm(
              gpsLatitude,
              gpsLongitude,
              address.latitude,
              address.longitude,
            )
          : null;

      return AnnotatedSavedAddress(
        address: address,
        isSelected: isSelected,
        switchesCity: switchesCity,
        distanceKm: gpsDistKm,
        distanceLabel:
            gpsDistKm != null ? formatCompactDistanceKm(gpsDistKm) : null,
      );
    }).toList();

    items.sort((a, b) {
      if (a.isSelected != b.isSelected) {
        return a.isSelected ? -1 : 1;
      }
      final labelCmp = a.address.label.index.compareTo(b.address.label.index);
      if (labelCmp != 0) return labelCmp;
      final dA = a.distanceKm ?? double.infinity;
      final dB = b.distanceKm ?? double.infinity;
      return dA.compareTo(dB);
    });

    return items;
  }

  /// Matches & scores backend nearby localities against a user search query.
  /// Prefix matches rank above substring matches, tie-broken by distance & salon count.
  static List<NearbyLocalityItem> filterNearbyLocalities(
    List<NearbyLocalityItem> localities,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return localities;

    final scored = <({NearbyLocalityItem item, int score})>[];
    for (final item in localities) {
      final areaL = item.area.toLowerCase();
      final cityL = item.city.toLowerCase();
      int score = 0;
      if (areaL.startsWith(q)) {
        score = 3;
      } else if (cityL.startsWith(q)) {
        score = 2;
      } else if (areaL.contains(q) || cityL.contains(q)) {
        score = 1;
      }
      if (score > 0) {
        scored.add((item: item, score: score));
      }
    }

    scored.sort((a, b) {
      if (b.score != a.score) return b.score.compareTo(a.score);
      final dCmp = a.item.distanceKm.compareTo(b.item.distanceKm);
      if (dCmp != 0) return dCmp;
      return (b.item.salonCount ?? 0).compareTo(a.item.salonCount ?? 0);
    });

    return scored.map((e) => e.item).toList();
  }
}
