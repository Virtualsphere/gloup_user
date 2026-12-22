import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Directions inside the app (like Blinkit): a map with your live position,
/// the salon pin, the road route and the time to get there. "Directions",
/// "Get directions" and "Start navigation" open this instead of sending the
/// user out to the Maps app.
class SalonRoutePage extends StatefulWidget {
  final String salonName;
  final String? address;
  final double salonLat;
  final double salonLng;
  final String? phone;

  const SalonRoutePage({
    super.key,
    required this.salonName,
    required this.salonLat,
    required this.salonLng,
    this.address,
    this.phone,
  });

  /// Opens the route over the bottom menu. Without a map position there is
  /// nothing to route to, so the caller's [onNoLocation] runs instead.
  static Future<void> open(
    BuildContext context, {
    required String salonName,
    required double? salonLat,
    required double? salonLng,
    String? address,
    String? phone,
    VoidCallback? onNoLocation,
  }) async {
    if (salonLat == null || salonLng == null || salonLat == 0 || salonLng == 0) {
      onNoLocation?.call();
      return;
    }
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => SalonRoutePage(
          salonName: salonName,
          salonLat: salonLat,
          salonLng: salonLng,
          address: address,
          phone: phone,
        ),
      ),
    );
  }

  /// Google's encoded polyline format to points.
  @visibleForTesting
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

  @override
  State<SalonRoutePage> createState() => _SalonRoutePageState();
}

class _SalonRoutePageState extends State<SalonRoutePage> {
  // Same Google Maps Platform key the app uses for Places; Routes API is on.
  static const String _mapsKey = 'AIzaSyBACvmG9-ekKRhJYRhSTVa7Et10IArFzUs';

  GoogleMapController? _map;
  StreamSubscription<Position>? _positionSub;
  LatLng? _me;
  List<LatLng> _route = const [];
  int? _routeMeters;
  int? _routeSeconds;
  bool _loadingRoute = true;
  LatLng? _routedFrom;

  LatLng get _salon => LatLng(widget.salonLat, widget.salonLng);

  @override
  void initState() {
    super.initState();
    try {
      final loc = context.read<LocationProvider>();
      if (loc.latitude != 0 && loc.longitude != 0) {
        _me = LatLng(loc.latitude, loc.longitude);
      }
    } catch (_) {}
    _startLiveLocation();
    if (_me != null) _loadRoute(_me!);
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _map?.dispose();
    super.dispose();
  }

  Future<void> _startLiveLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 25,
        ),
      ).listen(_onPosition);
    } catch (_) {
      // The saved location still gives a route.
    }
  }

  void _onPosition(Position p) {
    if (!mounted) return;
    final me = LatLng(p.latitude, p.longitude);
    setState(() => _me = me);
    // Re-route after moving ~150 m, so the time left stays right on the way.
    final from = _routedFrom;
    if (from == null ||
        Geolocator.distanceBetween(
              from.latitude,
              from.longitude,
              me.latitude,
              me.longitude,
            ) >
            150) {
      _loadRoute(me);
    }
  }

  Future<void> _loadRoute(LatLng from) async {
    _routedFrom = from;
    try {
      final response = await Dio().post(
        'https://routes.googleapis.com/directions/v2:computeRoutes',
        options: Options(headers: {
          'X-Goog-Api-Key': _mapsKey,
          'X-Goog-FieldMask':
              'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline',
        }),
        data: {
          'origin': {
            'location': {
              'latLng': {'latitude': from.latitude, 'longitude': from.longitude},
            },
          },
          'destination': {
            'location': {
              'latLng': {'latitude': _salon.latitude, 'longitude': _salon.longitude},
            },
          },
          'travelMode': 'DRIVE',
        },
      );
      final routes = response.data is Map ? response.data['routes'] : null;
      if (routes is List && routes.isNotEmpty) {
        final r = routes.first as Map;
        final encoded = r['polyline']?['encodedPolyline']?.toString() ?? '';
        final secs = int.tryParse(
            (r['duration']?.toString() ?? '').replaceAll('s', ''));
        if (!mounted) return;
        setState(() {
          _route = encoded.isEmpty
              ? [from, _salon]
              : SalonRoutePage.decodePolyline(encoded);
          _routeMeters = (r['distanceMeters'] as num?)?.toInt();
          _routeSeconds = secs;
          _loadingRoute = false;
        });
        _fitCamera();
        return;
      }
    } catch (_) {
      // Falls back to a straight line below.
    }
    if (!mounted) return;
    setState(() {
      _route = [from, _salon];
      _routeMeters = Geolocator.distanceBetween(
        from.latitude,
        from.longitude,
        _salon.latitude,
        _salon.longitude,
      ).round();
      _routeSeconds = null;
      _loadingRoute = false;
    });
    _fitCamera();
  }

  void _fitCamera() {
    final map = _map;
    final points = [..._route, _salon, if (_me != null) _me!];
    if (map == null || points.length < 2) return;
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    map.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(south, west),
        northeast: LatLng(north, east),
      ),
      64,
    ));
  }

  String get _etaTitle {
    final secs = _routeSeconds;
    if (secs != null) {
      final mins = (secs / 60).ceil();
      return mins < 60
          ? '$mins min'
          : '${mins ~/ 60} hr ${mins % 60} min';
    }
    if (_loadingRoute) return 'Finding the route…';
    return _me == null ? 'Turn on location' : 'Route';
  }

  String get _distanceText {
    final m = _routeMeters;
    if (m == null) return '';
    return m < 1000 ? '$m m' : '${(m / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            key: const Key('salon_route_map'),
            initialCameraPosition: CameraPosition(target: _salon, zoom: 14),
            myLocationEnabled: _me != null,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            padding: EdgeInsets.only(bottom: 190 + bottomInset, top: 80),
            onMapCreated: (c) {
              _map = c;
              _fitCamera();
            },
            markers: {
              Marker(
                markerId: const MarkerId('salon'),
                position: _salon,
                infoWindow: InfoWindow(title: widget.salonName),
              ),
            },
            polylines: {
              if (_route.length >= 2)
                Polyline(
                  polylineId: const PolylineId('route'),
                  points: _route,
                  width: 5,
                  color: const Color(0xFF2E6FA6),
                ),
            },
          ),
          // Back button over the map.
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 12,
            child: Material(
              color: surface,
              shape: const CircleBorder(),
              elevation: 3,
              child: IconButton(
                key: const Key('salon_route_back'),
                icon: Icon(Icons.arrow_back_rounded, color: textPrimary),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            right: 12,
            child: Material(
              color: surface,
              shape: const CircleBorder(),
              elevation: 3,
              child: IconButton(
                key: const Key('salon_route_recenter'),
                icon: Icon(Icons.my_location_rounded, color: textPrimary),
                onPressed: _fitCamera,
              ),
            ),
          ),
          // Trip card.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
              decoration: BoxDecoration(
                color: surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _etaTitle,
                        key: const Key('salon_route_eta'),
                        style: GoogleFonts.inter(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                      if (_distanceText.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '· $_distanceText by road',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.salonName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  if ((widget.address ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.address!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: textSecondary,
                      ),
                    ),
                  ],
                  if ((widget.phone ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        key: const Key('salon_route_call'),
                        onPressed: () => launchUrl(
                          Uri(scheme: 'tel', path: widget.phone!.trim()),
                        ),
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: const Text('Call salon'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          side: BorderSide(
                            color: isDark
                                ? AppColors.borderDark
                                : HomeDesignTokens.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
