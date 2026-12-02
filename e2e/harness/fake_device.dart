/// The parts of a phone that a browser cannot play: GPS, the location
/// permission, reverse geocoding, and the map view. Tests script them through
/// the `__gloupDevice` global (see support/launch-app.ts), and every call that
/// would leave the app (opening system settings, asking for a permission) is
/// recorded in `__gloup.calls`.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:flutter/services.dart' show PlatformViewCreatedCallback;
import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

/// What the device has done that a test may want to check, e.g.
/// `openAppSettings`.
final List<String> deviceCalls = [];

/// Installs the fakes. [onCall] runs after each recorded call.
void installFakeDevice({required VoidCallback onCall}) {
  void record(String call) {
    deviceCalls.add(call);
    onCall();
  }

  GeolocatorPlatform.instance = _FakeGeolocator(record);
  GeocodingPlatform.instance = _FakeGeocoder();
  final maps = _FakeMaps();
  GoogleMapsFlutterPlatform.instance = maps;
  globalContext['__gloupPanMap'] = ((JSNumber lat, JSNumber lng) => maps.panAll(
        LatLng(lat.toDartDouble, lng.toDartDouble),
      )).toJS;
}

Map<String, Object?> _state() {
  final raw = globalContext['__gloupDevice'];
  final state = raw?.dartify();
  return state is Map ? state.cast<String, Object?>() : const {};
}

LatLng? _latLng(Object? value) {
  if (value is! Map) return null;
  final lat = value['lat'];
  final lng = value['lng'];
  if (lat is! num || lng is! num) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
}

class _FakeGeolocator extends GeolocatorPlatform {
  _FakeGeolocator(this._record);

  final void Function(String) _record;

  static LocationPermission _permission(Object? name) => switch (name) {
        'granted' => LocationPermission.whileInUse,
        'blocked' => LocationPermission.deniedForever,
        _ => LocationPermission.denied,
      };

  void _setPermission(String name) {
    globalContext.getProperty<JSObject?>('__gloupDevice'.toJS)?['permission'] =
        name.toJS;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => _state()['gps'] != false;

  @override
  Future<LocationPermission> checkPermission() async =>
      _permission(_state()['permission']);

  /// Like the OS dialog: asks only while the answer is still open, and the
  /// answer sticks.
  @override
  Future<LocationPermission> requestPermission() async {
    _record('requestPermission');
    final current = _permission(_state()['permission']);
    if (current != LocationPermission.denied) return current;
    final answer = switch (_state()['onRequest']) {
      'deny' => 'denied',
      'block' => 'blocked',
      _ => 'granted',
    };
    _setPermission(answer);
    return _permission(answer);
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async =>
      null;

  /// No fix (`position: null`) behaves like a weak signal: it times out.
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    final state = _state();
    final at = _latLng(state['position']);
    if (state['gps'] == false || at == null) {
      throw TimeoutException('No GPS fix (e2e device)');
    }
    return Position(
      latitude: at.latitude,
      longitude: at.longitude,
      timestamp: DateTime.now(),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  @override
  Future<bool> openAppSettings() async {
    _record('openAppSettings');
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    _record('openLocationSettings');
    return true;
  }
}

/// Returns the nearest of `__gloupDevice.places`; fails when there are none or
/// `lookup` is `'fail'`, like a geocoder that timed out.
class _FakeGeocoder extends GeocodingPlatform {
  @override
  Future<List<Placemark>> placemarkFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    final state = _state();
    if (state['lookup'] == 'fail') {
      throw TimeoutException('Lookup failed (e2e device)');
    }
    Map? best;
    var bestDistance = double.infinity;
    for (final place in (state['places'] as List?) ?? const []) {
      final at = _latLng(place);
      if (at == null) continue;
      final d = math.pow(at.latitude - latitude, 2) +
          math.pow(at.longitude - longitude, 2);
      if (d < bestDistance) {
        bestDistance = d.toDouble();
        best = place as Map;
      }
    }
    if (best == null) throw TimeoutException('No address here (e2e device)');
    String? field(String key) => best![key] as String?;
    return [
      Placemark(
        name: field('name'),
        street: field('street'),
        thoroughfare: field('thoroughfare'),
        subLocality: field('subLocality'),
        locality: field('locality'),
        administrativeArea: field('administrativeArea'),
        postalCode: field('postalCode'),
        country: 'India',
        isoCountryCode: 'IN',
      ),
    ];
  }

  @override
  Future<List<Location>> locationFromAddress(String address) async => [];

  @override
  Future<bool> isPresent() async => true;

  @override
  Future<void> setLocaleIdentifier(String localeIdentifier) async {}
}

/// A blank map. The camera only moves when the app animates it or a test
/// calls `__gloupPanMap(lat, lng)`, which stands in for dragging the map.
class _FakeMaps extends GoogleMapsFlutterPlatform {
  final Map<int, StreamController<CameraMoveEvent>> _moves = {};
  final Map<int, StreamController<CameraIdleEvent>> _idles = {};

  StreamController<CameraMoveEvent> _moveOf(int id) =>
      _moves.putIfAbsent(id, StreamController.broadcast);
  StreamController<CameraIdleEvent> _idleOf(int id) =>
      _idles.putIfAbsent(id, StreamController.broadcast);

  void _pan(int mapId, LatLng target) {
    _moveOf(mapId).add(
      CameraMoveEvent(mapId, CameraPosition(target: target, zoom: 16)),
    );
    _idleOf(mapId).add(CameraIdleEvent(mapId));
  }

  void panAll(LatLng target) {
    for (final id in _moves.keys.toList()) {
      _pan(id, target);
    }
  }

  static LatLng? _targetOf(CameraUpdate update) => switch (update) {
        CameraUpdateNewLatLng(:final latLng) => latLng,
        CameraUpdateNewLatLngZoom(:final latLng) => latLng,
        CameraUpdateNewCameraPosition(:final cameraPosition) =>
          cameraPosition.target,
        _ => null,
      };

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    _moveOf(creationId);
    _idleOf(creationId);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => onPlatformViewCreated(creationId));
    return const ColoredBox(color: Color(0xFFE5E9EE));
  }

  @override
  Future<void> init(int mapId) async {}

  @override
  Future<void> animateCamera(CameraUpdate cameraUpdate,
      {required int mapId}) async {
    final target = _targetOf(cameraUpdate);
    if (target != null) _pan(mapId, target);
  }

  @override
  Future<void> moveCamera(CameraUpdate cameraUpdate, {required int mapId}) =>
      animateCamera(cameraUpdate, mapId: mapId);

  @override
  Stream<CameraMoveEvent> onCameraMove({required int mapId}) =>
      _moveOf(mapId).stream;

  @override
  Stream<CameraIdleEvent> onCameraIdle({required int mapId}) =>
      _idleOf(mapId).stream;

  @override
  void dispose({required int mapId}) {
    _moves.remove(mapId)?.close();
    _idles.remove(mapId)?.close();
  }

  // Nothing else is drawn or reported.
  @override
  Future<void> updateMapConfiguration(MapConfiguration configuration,
      {required int mapId}) async {}
  @override
  Future<void> updateMarkers(MarkerUpdates markerUpdates,
      {required int mapId}) async {}
  @override
  Future<void> updatePolygons(PolygonUpdates polygonUpdates,
      {required int mapId}) async {}
  @override
  Future<void> updatePolylines(PolylineUpdates polylineUpdates,
      {required int mapId}) async {}
  @override
  Future<void> updateCircles(CircleUpdates circleUpdates,
      {required int mapId}) async {}
  @override
  Future<void> updateHeatmaps(HeatmapUpdates heatmapUpdates,
      {required int mapId}) async {}
  @override
  Future<void> updateTileOverlays(
      {required Set<TileOverlay> newTileOverlays, required int mapId}) async {}
  @override
  Future<void> updateClusterManagers(
      ClusterManagerUpdates clusterManagerUpdates,
      {required int mapId}) async {}
  @override
  Future<void> updateGroundOverlays(GroundOverlayUpdates groundOverlayUpdates,
      {required int mapId}) async {}
  @override
  Future<void> clearTileCache(TileOverlayId tileOverlayId,
      {required int mapId}) async {}
  @override
  Future<void> setMapStyle(String? mapStyle, {required int mapId}) async {}
  @override
  Stream<CameraMoveStartedEvent> onCameraMoveStarted({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<MarkerTapEvent> onMarkerTap({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<InfoWindowTapEvent> onInfoWindowTap({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<MarkerDragStartEvent> onMarkerDragStart({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<MarkerDragEvent> onMarkerDrag({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<MarkerDragEndEvent> onMarkerDragEnd({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<PolylineTapEvent> onPolylineTap({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<PolygonTapEvent> onPolygonTap({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<CircleTapEvent> onCircleTap({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<MapTapEvent> onTap({required int mapId}) => const Stream.empty();
  @override
  Stream<MapLongPressEvent> onLongPress({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<ClusterTapEvent> onClusterTap({required int mapId}) =>
      const Stream.empty();
  @override
  Stream<GroundOverlayTapEvent> onGroundOverlayTap({required int mapId}) =>
      const Stream.empty();
}
