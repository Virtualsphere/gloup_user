import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:tressy/features/directions/data/route_service.dart';

/// A small, non-interactive map for a booking card: the salon pin and the real
/// road route from the user. [onRoute] reports the road time and distance once
/// known, so the card can show them instead of an estimate.
class RoutePreviewMap extends StatefulWidget {
  const RoutePreviewMap({
    super.key,
    required this.from,
    required this.to,
    required this.salonName,
    this.onRoute,
  });

  final LatLng from;
  final LatLng to;
  final String salonName;
  final void Function(RouteInfo route)? onRoute;

  @override
  State<RoutePreviewMap> createState() => _RoutePreviewMapState();
}

class _RoutePreviewMapState extends State<RoutePreviewMap> {
  GoogleMapController? _controller;
  List<LatLng> _line = const [];

  @override
  void initState() {
    super.initState();
    _line = [widget.from, widget.to];
    _load();
  }

  @override
  void didUpdateWidget(RoutePreviewMap old) {
    super.didUpdateWidget(old);
    if (old.from != widget.from || old.to != widget.to) {
      _line = [widget.from, widget.to];
      _load();
    }
  }

  Future<void> _load() async {
    final route = await RouteService.drive(widget.from, widget.to);
    if (!mounted || route == null) return;
    setState(() => _line = route.points);
    widget.onRoute?.call(route);
    _fit();
  }

  void _fit() {
    final c = _controller;
    if (c == null) return;
    var south = _line.first.latitude, north = south;
    var west = _line.first.longitude, east = west;
    for (final p in [..._line, widget.from, widget.to]) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    c.moveCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(south, west),
        northeast: LatLng(north, east),
      ),
      28,
    ));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GoogleMap(
      key: const Key('route_preview_map'),
      initialCameraPosition: CameraPosition(target: widget.to, zoom: 13),
      // Static picture: it sits inside a scrolling list, so no touch handling.
      liteModeEnabled: true,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      myLocationButtonEnabled: false,
      compassEnabled: false,
      rotateGesturesEnabled: false,
      scrollGesturesEnabled: false,
      tiltGesturesEnabled: false,
      zoomGesturesEnabled: false,
      onMapCreated: (c) {
        _controller = c;
        _fit();
      },
      markers: {
        Marker(
          markerId: const MarkerId('salon'),
          position: widget.to,
          infoWindow: InfoWindow(title: widget.salonName),
        ),
        Marker(
          markerId: const MarkerId('you'),
          position: widget.from,
          icon:
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: const InfoWindow(title: 'You'),
        ),
      },
      polylines: {
        Polyline(
          polylineId: const PolylineId('route'),
          points: _line,
          width: 4,
          color: const Color(0xFF2E6FA6),
        ),
      },
    );
  }
}
