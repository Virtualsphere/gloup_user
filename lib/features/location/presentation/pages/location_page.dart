import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/utils/app_logger.dart';
import 'package:tressy/features/location/data/nearby_localities_service.dart';
import 'package:tressy/features/location/data/saved_address.dart';
import 'package:tressy/features/location/domain/location_algorithms.dart';
import 'package:tressy/features/location/presentation/pages/add_address_page.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/location_required_dialog.dart';
import 'package:tressy/shared/widgets/permission_bottom_sheet.dart';

/// Why "Use current location" is unavailable (Figma 21d).
enum LocationIssue {
  none,
  serviceOff,
  lookupFailed,
  permissionDenied,
  permissionBlocked,
}

typedef NearbyLocalitiesFetcher = Future<List<NearbyLocalityItem>> Function(
  double latitude,
  double longitude,
);

class LocationPage extends StatefulWidget {
  /// Hide "Add address" and saved addresses (used when picking an area from
  /// the add-address screen itself).
  final bool showSavedAddresses;

  /// Optional test/injection overrides for nearby localities & initial addresses.
  final NearbyLocalitiesFetcher? nearbyLocalitiesFetcher;
  final List<SavedAddress>? initialSavedAddresses;
  final bool autoFetchCurrentLocation;
  final LocationIssue initialIssue;

  const LocationPage({
    super.key,
    this.showSavedAddresses = true,
    this.nearbyLocalitiesFetcher,
    this.initialSavedAddresses,
    this.autoFetchCurrentLocation = true,
    this.initialIssue = LocationIssue.none,
  });

  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isLoadingLocation = false;
  bool _pendingSettingsReturn = false;
  late LocationIssue _issue;
  String _currentCity = '';
  String _currentArea = '';
  String _currentFullAddress = '';
  double? _currentLatitude;
  double? _currentLongitude;

  List<NearbyLocalityItem> _nearbyLocations = [];
  List<SavedAddress> _savedAddresses = [];
  List<Map<String, dynamic>> _predictions = [];
  bool _isSearchingPlaces = false;
  Timer? _debounceTimer;
  int _searchSeq = 0;

  static const String _googlePlacesApiKey =
      'AIzaSyBACvmG9-ekKRhJYRhSTVa7Et10IArFzUs';

  static String _logSafeUri(Uri uri) {
    final params = Map<String, String>.from(uri.queryParameters);
    if (params.containsKey('key')) params['key'] = '***';
    return uri.replace(queryParameters: params).toString();
  }

  @override
  void initState() {
    super.initState();
    _issue = widget.initialIssue;
    WidgetsBinding.instance.addObserver(this);
    if (widget.showSavedAddresses) {
      _savedAddresses =
          widget.initialSavedAddresses ?? SavedAddressStore.load();
    }
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });

    // Seed nearby localities immediately from current active coordinates, then
    // refine with live GPS once resolved.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      double seedLat = 13.0827;
      double seedLng = 80.2707;
      try {
        final provider = context.read<LocationProvider>();
        if (provider.latitude != 0 && provider.longitude != 0) {
          seedLat = provider.latitude;
          seedLng = provider.longitude;
        }
      } catch (_) {}
      _loadNearbyLocations(seedLat, seedLng);
      if (widget.autoFetchCurrentLocation) {
        _getCurrentLocation();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (_pendingSettingsReturn ||
            _issue == LocationIssue.serviceOff ||
            _issue == LocationIssue.permissionBlocked ||
            _issue == LocationIssue.permissionDenied)) {
      _pendingSettingsReturn = false;
      _getCurrentLocation(requestIfDenied: false);
    }
  }

  void _setIssue(LocationIssue issue) {
    if (!mounted) return;
    setState(() {
      _issue = issue;
      _isLoadingLocation = false;
    });
  }

  Future<bool> _isPermissionPermanentlyBlocked() async {
    try {
      return await ph.Permission.locationWhenInUse.isPermanentlyDenied;
    } catch (_) {
      return false;
    }
  }

  Future<void> _openDeviceLocationSettings() async {
    _pendingSettingsReturn = true;
    var opened = false;
    try {
      opened = await Geolocator.openLocationSettings();
    } catch (_) {}
    if (!opened) {
      try {
        opened = await Geolocator.openAppSettings();
      } catch (_) {}
    }
    if (!opened) {
      try {
        opened = await ph.openAppSettings();
      } catch (_) {}
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please turn on Location in your phone Settings.'),
        ),
      );
    }
  }

  Future<void> _getCurrentLocation({
    bool requestIfDenied = true,
    bool openSettingsIfBlocked = false,
  }) async {
    setState(() {
      _isLoadingLocation = true;
      _issue = LocationIssue.none;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _setIssue(LocationIssue.serviceOff);
        return;
      }

      var permission = await Geolocator.checkPermission();
      var systemDialogSuppressed = false;
      if (permission == LocationPermission.denied && requestIfDenied) {
        final sw = Stopwatch()..start();
        permission = await Geolocator.requestPermission();
        sw.stop();
        if (permission == LocationPermission.denied &&
            sw.elapsedMilliseconds < 250) {
          systemDialogSuppressed = await _isPermissionPermanentlyBlocked();
        }
      }
      if (permission == LocationPermission.deniedForever ||
          systemDialogSuppressed ||
          (permission == LocationPermission.denied &&
              await _isPermissionPermanentlyBlocked())) {
        _setIssue(LocationIssue.permissionBlocked);
        if (openSettingsIfBlocked && mounted) {
          await _openBlockedPermissionSheet();
        }
        return;
      }
      if (permission == LocationPermission.denied) {
        _setIssue(LocationIssue.permissionDenied);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (!mounted) return;
      setState(() {
        _currentLatitude = position.latitude;
        _currentLongitude = position.longitude;
      });

      _loadNearbyLocations(position.latitude, position.longitude);

      try {
        final placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          final resolved = LocationAlgorithms.extractCityAndArea(
            locality: place.locality,
            administrativeArea: place.administrativeArea,
            subLocality: place.subLocality,
            thoroughfare: place.thoroughfare,
          );
          final formatted = LocationAlgorithms.formatCurrentAddressLine(
            street: place.thoroughfare,
            subLocality: place.subLocality,
            locality: place.locality,
            administrativeArea: place.administrativeArea,
            postalCode: place.postalCode,
          );

          if (!mounted) return;
          setState(() {
            _currentCity =
                resolved.city.isEmpty ? 'Unknown' : resolved.city;
            _currentArea = resolved.area;
            _currentFullAddress =
                formatted.isEmpty ? 'Current location' : formatted;
            _isLoadingLocation = false;
          });
        } else {
          _setIssue(LocationIssue.lookupFailed);
        }
      } catch (_) {
        _setIssue(LocationIssue.lookupFailed);
      }
    } catch (_) {
      _setIssue(LocationIssue.lookupFailed);
    }
  }

  Future<void> _loadNearbyLocations(double lat, double lng) async {
    try {
      final customFetcher = widget.nearbyLocalitiesFetcher;
      final backendItems = customFetcher != null
          ? await customFetcher(lat, lng)
          : await NearbyLocalitiesService.fetchFromContainer(
              latitude: lat,
              longitude: lng,
              radiusKm: 25,
              limit: 8,
            );

      if (backendItems.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          _nearbyLocations = backendItems;
        });
        return;
      }

      if (customFetcher != null) return;
      await _loadGooglePlacesNearbyFallback(lat, lng);
    } catch (e) {
      AppLogger.error('loadNearbyLocations failed', error: e, tag: 'LOCATION');
    }
  }

  Future<void> _loadGooglePlacesNearbyFallback(double lat, double lng) async {
    try {
      final url = Uri.parse(
        '${ApiRoutes.externalEndpoints['googlePlacesNearbySearch']}'
        '?location=$lat,$lng'
        '&radius=5000'
        '&type=locality'
        '&key=$_googlePlacesApiKey',
      );

      AppLogger.info(
        '→ GET ${_logSafeUri(url)} [googlePlacesNearbySearch]',
        tag: 'API',
      );
      final response = await http.get(url);
      if (response.statusCode != 200) return;

      final data = json.decode(response.body);
      if (data['status'] != 'OK' || data['results'] == null) return;

      final results = data['results'] as List;
      final List<NearbyLocalityItem> items = [];

      for (var i = 0; i < results.length && i < 8; i++) {
        final place = results[i];
        final placeLat =
            (place['geometry']?['location']?['lat'] as num?)?.toDouble();
        final placeLng =
            (place['geometry']?['location']?['lng'] as num?)?.toDouble();
        if (placeLat == null || placeLng == null) continue;

        final areaName = (place['name'] ?? '').toString().trim();
        if (areaName.isEmpty) continue;

        final vicinity = (place['vicinity'] ?? '').toString().trim();
        final cityGuess = vicinity.isNotEmpty &&
                !LocationAlgorithms.isSameCity(vicinity, areaName)
            ? vicinity.split(',').last.trim()
            : areaName;

        final distKm =
            LocationAlgorithms.haversineDistanceKm(lat, lng, placeLat, placeLng);
        items.add(
          NearbyLocalityItem(
            area: areaName,
            city: cityGuess,
            displayName: areaName,
            latitude: placeLat,
            longitude: placeLng,
            distanceKm: distKm,
          ),
        );
      }

      items.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      if (mounted && items.isNotEmpty) {
        setState(() {
          _nearbyLocations = items;
        });
      }
    } catch (e) {
      AppLogger.error('googlePlacesNearbySearch failed', error: e, tag: 'API');
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _searchSeq++;
    if (query.trim().isEmpty) {
      setState(() {
        _predictions = [];
        _isSearchingPlaces = false;
      });
      return;
    }
    setState(() => _isSearchingPlaces = true);
    final seq = _searchSeq;
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _searchPlaces(query.trim(), seq);
    });
  }

  Future<void> _searchPlaces(String query, int seq) async {
    try {
      String locationBias = '';
      if (_currentLatitude != null && _currentLongitude != null) {
        locationBias =
            '&location=$_currentLatitude,$_currentLongitude&radius=50000';
      }

      final url = Uri.parse(
        '${ApiRoutes.externalEndpoints['googlePlacesAutocomplete']}'
        '?input=${Uri.encodeComponent(query)}'
        '&components=country:in'
        '&key=$_googlePlacesApiKey'
        '$locationBias',
      );

      AppLogger.info(
        '→ GET ${_logSafeUri(url)} [googlePlacesAutocomplete]',
        tag: 'API',
      );
      final stopwatch = Stopwatch()..start();
      final response = await http.get(url);
      AppLogger.info(
        '← ${response.statusCode} googlePlacesAutocomplete (${stopwatch.elapsedMilliseconds}ms)',
        tag: 'API',
      );
      if (!mounted || seq != _searchSeq) return;

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && data['predictions'] != null) {
          setState(() {
            _predictions = List<Map<String, dynamic>>.from(data['predictions']);
            _isSearchingPlaces = false;
          });
          return;
        }
      }
      setState(() {
        _predictions = [];
        _isSearchingPlaces = false;
      });
    } catch (e) {
      AppLogger.error('googlePlacesAutocomplete failed', error: e, tag: 'API');
      if (mounted && seq == _searchSeq) {
        setState(() {
          _isSearchingPlaces = false;
        });
      }
    }
  }

  Future<void> _handlePredictionTap(Map<String, dynamic> prediction) async {
    final placeId = prediction['place_id'];
    if (placeId == null) return;

    try {
      final url = Uri.parse(
        '${ApiRoutes.externalEndpoints['googlePlacesDetails']}'
        '?place_id=$placeId'
        '&fields=geometry,name,formatted_address'
        '&key=$_googlePlacesApiKey',
      );

      AppLogger.info(
        '→ GET ${_logSafeUri(url)} [googlePlacesDetails]',
        tag: 'API',
      );
      final response = await http.get(url);
      if (response.statusCode != 200 || !mounted) return;

      final data = json.decode(response.body);
      if (data['status'] != 'OK') return;

      final result = data['result'];
      final lat = (result['geometry']['location']['lat'] as num).toDouble();
      final lng = (result['geometry']['location']['lng'] as num).toDouble();

      final placemarks = await placemarkFromCoordinates(lat, lng);
      final place = placemarks.isNotEmpty ? placemarks.first : null;
      final resolved = LocationAlgorithms.extractCityAndArea(
        locality: place?.locality,
        administrativeArea: place?.administrativeArea,
        subLocality: place?.subLocality,
        thoroughfare: place?.thoroughfare,
        mainText:
            prediction['structured_formatting']?['main_text']?.toString() ??
                result['name']?.toString(),
        fallbackDescription: prediction['description']?.toString(),
      );

      if (!mounted) return;
      Navigator.pop(context, {
        'city': resolved.city,
        'area': resolved.area,
        'latitude': lat,
        'longitude': lng,
      });
    } catch (e) {
      AppLogger.error('googlePlacesDetails failed', error: e, tag: 'API');
    }
  }

  String _extractMainName(String fullAddress) {
    if (fullAddress.isEmpty) return '';
    return fullAddress.split(',').first.trim();
  }

  void _useCurrentLocation() {
    if (_isLoadingLocation ||
        _currentLatitude == null ||
        _currentLongitude == null) {
      return;
    }
    Navigator.pop(context, {
      'city': _currentCity,
      'area': _currentArea,
      'latitude': _currentLatitude,
      'longitude': _currentLongitude,
      'isManual': false,
    });
  }

  Future<void> _openAddressEditor([SavedAddress? existing]) async {
    double initLat = _currentLatitude ?? 13.0827;
    double initLng = _currentLongitude ?? 80.2707;
    try {
      final provider = context.read<LocationProvider>();
      initLat = _currentLatitude ?? provider.latitude;
      initLng = _currentLongitude ?? provider.longitude;
    } catch (_) {}

    // Root navigator: the full-screen map form must cover the bottom nav bar.
    final saved = await Navigator.of(context, rootNavigator: true)
        .push<SavedAddress>(
      MaterialPageRoute(
        builder: (_) => AddAddressPage(
          existing: existing,
          initialLatitude: initLat,
          initialLongitude: initLng,
        ),
      ),
    );
    if (saved != null && mounted) {
      setState(() => _savedAddresses = SavedAddressStore.load());
    }
  }

  /// "Pin on map" (Figma 21d): pick a spot on the map and return it.
  Future<void> _pinOnMap() async {
    double initLat = _currentLatitude ?? 13.0827;
    double initLng = _currentLongitude ?? 80.2707;
    try {
      final provider = context.read<LocationProvider>();
      initLat = _currentLatitude ?? provider.latitude;
      initLng = _currentLongitude ?? provider.longitude;
    } catch (_) {}

    final result = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => AddAddressPage(
          pickOnly: true,
          initialLatitude: initLat,
          initialLongitude: initLng,
        ),
      ),
    );
    if (result is Map<String, dynamic> && mounted) {
      Navigator.pop(context, result);
    }
  }

  Future<void> _deleteAddress(SavedAddress address) async {
    final list = await SavedAddressStore.remove(address.id);
    if (!mounted) return;
    setState(() => _savedAddresses = list);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${address.title} address deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              final restored = await SavedAddressStore.upsert(address);
              if (mounted) setState(() => _savedAddresses = restored);
            },
          ),
        ),
      );
  }

  Future<void> _shareAddress(SavedAddress address) async {
    final mapsUrl = 'https://maps.google.com/?q='
        '${address.latitude},${address.longitude}';
    await SharePlus.instance.share(
      ShareParams(
        text: '${address.title}\n${address.fullLine}\n$mapsUrl',
      ),
    );
  }

  Future<void> _openBlockedPermissionSheet() async {
    String fallbackPlace = _currentArea.isNotEmpty ? _currentArea : _currentCity;
    if (fallbackPlace.isEmpty) {
      try {
        final provider = context.read<LocationProvider>();
        fallbackPlace =
            provider.area.isNotEmpty ? provider.area : provider.city;
      } catch (_) {}
    }
    final openSettings = await LocationRequiredDialog.show(
      context,
      type: LocationRequiredDialogType.permissionDeniedForever,
      cancelLabel:
          fallbackPlace.isNotEmpty ? 'Keep using $fallbackPlace' : null,
    );
    if (openSettings == true) {
      _pendingSettingsReturn = true;
      var opened = false;
      try {
        opened = await Geolocator.openAppSettings();
      } catch (_) {}
      if (!opened) {
        try {
          await ph.openAppSettings();
        } catch (_) {}
      }
    }
  }

  // ---------------------------------------------------------------------------
  // UI (Figma 21b "Select location — saved & nearby" / 21d error states)
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isDark = context.theme.brightness == Brightness.dark;
    final isSearching = _searchController.text.isNotEmpty;

    return Scaffold(
      backgroundColor: isDark
          ? PermissionColors.pageGreyDark
          : HomeDesignTokens.pageBackground,
      body: Column(
        children: [
          _buildHeader(isDark),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                HomeDesignTokens.screenGutter,
                HomeDesignTokens.screenGutter,
                HomeDesignTokens.screenGutter,
                HomeDesignTokens.screenGutter +
                    MediaQuery.of(context).padding.bottom,
              ),
              children: isSearching
                  ? _buildSearchResults(isDark)
                  : _buildDefaultContent(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final textHint =
        isDark ? AppColors.textHintDark : HomeDesignTokens.textHint;
    final border = isDark ? AppColors.borderDark : HomeDesignTokens.border;
    final surface = isDark ? AppColors.surfaceDark : HomeDesignTokens.surface;

    return Container(
      color: surface,
      padding: EdgeInsets.fromLTRB(
        AppSizes.paddingS,
        MediaQuery.of(context).padding.top + AppSizes.paddingS,
        HomeDesignTokens.screenGutter,
        AppSizes.padding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: textPrimary,
                  size: 28,
                ),
                tooltip: 'Close',
              ),
              Expanded(
                child: Text(
                  'Select a location',
                  style: context.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSizes.spaceS),
          Padding(
            padding: EdgeInsets.only(left: AppSizes.paddingS),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              style: context.textTheme.bodyMedium?.copyWith(color: textPrimary),
              decoration: InputDecoration(
                hintText: 'Search area, street or locality',
                hintStyle:
                    context.textTheme.bodyMedium?.copyWith(color: textHint),
                prefixIcon: Icon(Icons.search, color: textSecondary, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close, color: textSecondary, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _predictions = [];
                            _isSearchingPlaces = false;
                          });
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: surface,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: AppSizes.paddingM,
                  vertical: AppSizes.paddingM,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: textPrimary, width: 1.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<AnnotatedSavedAddress> _getAnnotatedSavedAddresses() {
    double activeLat = _currentLatitude ?? 13.0827;
    double activeLng = _currentLongitude ?? 80.2707;
    String activeCity = _currentCity;
    try {
      final provider = context.read<LocationProvider>();
      activeLat = provider.latitude;
      activeLng = provider.longitude;
      activeCity = provider.city;
    } catch (_) {}

    return LocationAlgorithms.annotateAndRankSavedAddresses(
      addresses: _savedAddresses,
      activeLatitude: activeLat,
      activeLongitude: activeLng,
      activeCity: activeCity,
      gpsLatitude: _currentLatitude,
      gpsLongitude: _currentLongitude,
    );
  }

  List<Widget> _buildDefaultContent(bool isDark) {
    final annotatedSaved = _getAnnotatedSavedAddresses();

    return [
      if (_issue == LocationIssue.none)
        _Card(
          isDark: isDark,
          child: Column(
            children: [
              _buildCurrentLocationRow(isDark),
              if (widget.showSavedAddresses) ...[
                _divider(isDark),
                _buildAddAddressRow(isDark),
              ],
            ],
          ),
        )
      else ...[
        _buildIssueCard(isDark),
        if (widget.showSavedAddresses) ...[
          SizedBox(height: AppSizes.spaceM),
          _Card(isDark: isDark, child: _buildAddAddressRow(isDark)),
        ],
      ],
      if (annotatedSaved.isNotEmpty) ...[
        SizedBox(height: AppSizes.spaceXL),
        _SectionLabel(text: 'Saved addresses', isDark: isDark),
        SizedBox(height: AppSizes.spaceS),
        for (final item in annotatedSaved) ...[
          _buildSavedAddressCard(item, isDark),
          SizedBox(height: AppSizes.spaceM),
        ],
      ],
      if (_nearbyLocations.isNotEmpty) ...[
        SizedBox(height: AppSizes.spaceM),
        _SectionLabel(text: 'Nearby localities', isDark: isDark),
        SizedBox(height: AppSizes.spaceXS),
        // Figma 21b renders NEARBY LOCALITIES directly on the page surface
        // without a white card container, separated by hairline dividers.
        for (var i = 0; i < _nearbyLocations.length; i++) ...[
          if (i > 0) _flatDivider(isDark),
          _buildLocalityRow(_nearbyLocations[i], isDark),
        ],
      ],
    ];
  }

  List<Widget> _buildSearchResults(bool isDark) {
    final query = _searchController.text.trim();
    final localMatches = LocationAlgorithms.filterNearbyLocalities(
      _nearbyLocations,
      query,
    );
    final hasAnyBody = localMatches.isNotEmpty ||
        _predictions.isNotEmpty ||
        query.isNotEmpty;

    return [
      _Card(
        isDark: isDark,
        child: Column(
          children: [
            if (_issue == LocationIssue.none) ...[
              _buildCurrentLocationRow(isDark),
              if (hasAnyBody) _divider(isDark),
            ],
            for (var i = 0; i < localMatches.length; i++) ...[
              if (i > 0) _divider(isDark),
              _buildLocalityRow(localMatches[i], isDark, compact: true),
            ],
            if (localMatches.isNotEmpty &&
                (_predictions.isNotEmpty || _isSearchingPlaces))
              _divider(isDark),
            if (_isSearchingPlaces && _predictions.isEmpty)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Searching locations...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : HomeDesignTokens.textSecondary,
                            ),
                      ),
                    ),
                  ],
                ),
              )
            else if (_predictions.isEmpty &&
                localMatches.isEmpty &&
                query.isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                child: Column(
                  children: [
                    Icon(
                      Icons.location_off_outlined,
                      size: 28,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : HomeDesignTokens.textSecondary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No results found for "$query"',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : HomeDesignTokens.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Try a different area, landmark, or city name.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : HomeDesignTokens.textSecondary,
                          ),
                    ),
                  ],
                ),
              )
            else
              for (var i = 0; i < _predictions.length; i++) ...[
                if (i > 0) _divider(isDark),
                _buildPredictionRow(_predictions[i], isDark),
              ],
          ],
        ),
      ),
    ];
  }

  Widget _buildAddAddressRow(bool isDark) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    return _Row(
      isDark: isDark,
      onTap: () => _openAddressEditor(),
      leading: _IconTile(
        icon: Icons.add,
        color: textPrimary,
        background: isDark
            ? PermissionColors.tileGreyDark
            : HomeDesignTokens.pageBackground,
      ),
      title: 'Add address',
    );
  }

  Widget _buildSavedAddressCard(AnnotatedSavedAddress item, bool isDark) {
    final address = item.address;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final accentBlue = isDark
        ? PermissionColors.accent(true)
        : HomeDesignTokens.accentBlue;

    final icon = switch (address.label) {
      SavedAddressLabel.home => Icons.home_outlined,
      SavedAddressLabel.work => Icons.apartment_outlined,
      SavedAddressLabel.other => Icons.location_on_outlined,
    };

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.isSelected ? textPrimary : Colors.transparent,
          width: 1.5,
        ),
        boxShadow: isDark ? null : HomeDesignTokens.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.pop(context, address.toLocationResult()),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 36,
                  child: Column(
                    children: [
                      Icon(icon, size: 20, color: textPrimary),
                      if (item.distanceLabel != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.distanceLabel!,
                          textAlign: TextAlign.center,
                          style: context.textTheme.labelSmall?.copyWith(
                            color: textSecondary,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              address.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          if (item.isSelected) ...[
                            const SizedBox(width: 8),
                            const _SelectedBadge(),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        address.fullLine,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: textSecondary,
                          height: 1.35,
                        ),
                      ),
                      if (item.distanceLabel == null &&
                          _issue != LocationIssue.none) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Distance unavailable while location is off',
                          style: context.textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? AppColors.textHintDark
                                : HomeDesignTokens.textHint,
                          ),
                        ),
                      ],
                      if (item.switchesCity) ...[
                        const SizedBox(height: 5),
                        Text(
                          'Switches city to ${address.city}',
                          style: context.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: accentBlue,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _PillButton(
                            label: 'Edit',
                            onTap: () => _openAddressEditor(address),
                          ),
                          _PillButton(
                            label: 'Share',
                            icon: Icons.share_outlined,
                            onTap: () => _shareAddress(address),
                          ),
                          _PillButton(
                            label: 'Delete',
                            onTap: () => _deleteAddress(address),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider(bool isDark) => Divider(
        height: 1,
        thickness: 1,
        indent: 16,
        endIndent: 16,
        color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
      );

  Widget _flatDivider(bool isDark) => Divider(
        height: 1,
        thickness: 1,
        color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
      );

  Widget _buildCurrentLocationRow(bool isDark) {
    final accent = isDark
        ? PermissionColors.accent(true)
        : HomeDesignTokens.accentBlue;
    final tileBg = isDark
        ? accent.withValues(alpha: 0.14)
        : HomeDesignTokens.accentBlueBg;
    final subtitle = _isLoadingLocation
        ? 'Getting your location...'
        : _currentFullAddress;

    return _Row(
      isDark: isDark,
      onTap: _isLoadingLocation ? null : _useCurrentLocation,
      leading: _IconTile(
        icon: Icons.near_me_outlined,
        color: accent,
        background: tileBg,
      ),
      title: 'Use current location',
      titleColor: accent,
      subtitle: subtitle.isEmpty ? null : subtitle,
      trailing: _isLoadingLocation
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            )
          : null,
    );
  }

  Widget _buildLocalityRow(
    NearbyLocalityItem locality,
    bool isDark, {
    bool compact = false,
  }) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final subtitle = LocationAlgorithms.formatLocalitySubtitle(
      locality.distanceKm,
      locality.salonCount,
    );

    if (compact) {
      return _Row(
        isDark: isDark,
        onTap: () => Navigator.pop(context, locality.toLocationResult()),
        leading: Icon(Icons.location_on_outlined, size: 20, color: textPrimary),
        title: locality.displayName,
        subtitle: locality.city.isNotEmpty
            ? '$subtitle · ${locality.city}'
            : subtitle,
      );
    }

    return InkWell(
      onTap: () => Navigator.pop(context, locality.toLocationResult()),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.location_on_outlined, size: 20, color: textPrimary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    locality.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionRow(Map<String, dynamic> prediction, bool isDark) {
    final description = prediction['description'] as String? ?? '';
    final mainText =
        (prediction['structured_formatting']?['main_text'] as String?) ??
            _extractMainName(description);

    return _Row(
      isDark: isDark,
      onTap: () => _handlePredictionTap(prediction),
      leading: Icon(
        Icons.location_on_outlined,
        size: 20,
        color: isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary,
      ),
      title: mainText,
      subtitle: description,
    );
  }

  Widget _buildIssueCard(bool isDark) {
    switch (_issue) {
      case LocationIssue.serviceOff:
        return _IssueCard(
          isDark: isDark,
          icon: Icons.near_me_outlined,
          iconColor: const Color(0xFFD97706),
          title: 'Device location is off',
          message: 'Turn on GPS to use your current location',
          primaryLabel: 'Turn on GPS',
          onPrimary: _openDeviceLocationSettings,
          secondaryLabel: 'Search instead',
          onSecondary: _searchFocusNode.requestFocus,
        );
      case LocationIssue.lookupFailed:
        return _IssueCard(
          isDark: isDark,
          icon: Icons.location_on_outlined,
          iconColor: const Color(0xFFE11D48),
          title: "Couldn't find your address",
          message: 'GPS is on, but the lookup timed out (weak signal).',
          primaryLabel: 'Retry',
          onPrimary: _getCurrentLocation,
          primaryOutlined: true,
          secondaryLabel: 'Pin on map',
          onSecondary: _pinOnMap,
        );
      case LocationIssue.permissionDenied:
      case LocationIssue.permissionBlocked:
        return _IssueCard(
          isDark: isDark,
          icon: Icons.shield_outlined,
          iconColor: isDark
              ? AppColors.textSecondaryDark
              : HomeDesignTokens.textSecondary,
          title: 'Location permission denied',
          message: _savedAddresses.isNotEmpty
              ? 'You can still pick a saved address or search.'
              : 'You can still search for your area.',
          inlineActionLabel: 'Allow',
          onInlineAction: _issue == LocationIssue.permissionBlocked
              ? _openBlockedPermissionSheet
              : () => _getCurrentLocation(openSettingsIfBlocked: true),
        );
      case LocationIssue.none:
        return const SizedBox.shrink();
    }
  }
}

// -----------------------------------------------------------------------------
// Building blocks
// -----------------------------------------------------------------------------

class _Card extends StatelessWidget {
  final bool isDark;
  final Widget child;

  const _Card({required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? null : HomeDesignTokens.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _SelectedBadge extends StatelessWidget {
  const _SelectedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFE2F5EA),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Selected',
        style: context.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: const Color(0xFF1E824C),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  const _PillButton({required this.label, this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = context.theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    return Material(
      color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: textPrimary),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: context.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final bool isDark;

  const _SectionLabel({required this.text, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: context.textTheme.labelSmall?.copyWith(
        letterSpacing: 0.9,
        fontWeight: FontWeight.w700,
        color: isDark
            ? AppColors.textSecondaryDark
            : HomeDesignTokens.textSecondary,
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;

  const _IconTile({
    required this.icon,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _Row extends StatelessWidget {
  final bool isDark;
  final VoidCallback? onTap;
  final Widget leading;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Widget? trailing;

  const _Row({
    required this.isDark,
    required this.onTap,
    required this.leading,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: titleColor ?? textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ] else ...[
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 20, color: textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}

/// A problem card with either two buttons or an inline text action (Figma 21d).
class _IssueCard extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool primaryOutlined;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String? inlineActionLabel;
  final VoidCallback? onInlineAction;

  const _IssueCard({
    required this.isDark,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    this.primaryOutlined = false,
    this.secondaryLabel,
    this.onSecondary,
    this.inlineActionLabel,
    this.onInlineAction,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;

    return _Card(
      isDark: isDark,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _IconTile(
                  icon: icon,
                  color: iconColor,
                  background: iconColor.withValues(alpha: 0.12),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (inlineActionLabel != null)
                  TextButton(
                    onPressed: onInlineAction,
                    child: Text(
                      inlineActionLabel!,
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: PermissionColors.accent(isDark),
                      ),
                    ),
                  ),
              ],
            ),
            if (primaryLabel != null && secondaryLabel != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: primaryOutlined
                        ? PermissionSecondaryButton(
                            label: primaryLabel!,
                            onPressed: onPrimary,
                            height: 40,
                          )
                        : PermissionPrimaryButton(
                            label: primaryLabel!,
                            onPressed: onPrimary,
                            height: 40,
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PermissionSecondaryButton(
                      label: secondaryLabel!,
                      onPressed: onSecondary,
                      height: 40,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
