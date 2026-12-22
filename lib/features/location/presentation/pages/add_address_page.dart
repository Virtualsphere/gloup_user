import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/location/data/saved_address.dart';
import 'package:tressy/features/location/presentation/pages/location_page.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/permission_bottom_sheet.dart';

typedef AddressFromCoordsResolver =
    Future<({String street, String area, String city, String region})>
        Function(LatLng target);

/// Add or edit a saved address by dragging the map under a fixed pin
/// (Figma 21c "Add / edit address", `node-id=136-2`). Pops with the saved
/// [SavedAddress].
///
/// With [pickOnly] it's the "Pin on map" picker from Figma 21d: no form,
/// nothing saved, and it pops with a LocationPage-style result map
/// (`city`, `area`, `latitude`, `longitude`).
class AddAddressPage extends StatefulWidget {
  final SavedAddress? existing;
  final double initialLatitude;
  final double initialLongitude;
  final bool pickOnly;

  /// Optional overrides for widget tests to avoid platform map/geocoder calls.
  final WidgetBuilder? mapPlaceholderBuilder;
  final AddressFromCoordsResolver? addressResolver;

  const AddAddressPage({
    super.key,
    this.existing,
    required this.initialLatitude,
    required this.initialLongitude,
    this.pickOnly = false,
    this.mapPlaceholderBuilder,
    this.addressResolver,
  });

  @override
  State<AddAddressPage> createState() => _AddAddressPageState();
}

class _AddAddressPageState extends State<AddAddressPage> {
  static const double _sheetRadius = 22.0;
  static const double _sheetOverlap = 22.0;

  final _flatController = TextEditingController();
  final _landmarkController = TextEditingController();
  final _nameController = TextEditingController();
  GoogleMapController? _mapController;
  Timer? _geocodeDebounce;

  late LatLng _target;
  SavedAddressLabel _label = SavedAddressLabel.home;
  bool _isResolving = true;
  bool _isSaving = false;
  bool _isLocating = false;
  String _street = '';
  String _area = '';
  String _city = '';
  String _region = '';

  bool get _isEditing => widget.existing != null;

  bool get _canSave =>
      !_isSaving &&
      !_isResolving &&
      _street.isNotEmpty &&
      (widget.pickOnly ||
          _flatController.text.trim().isNotEmpty &&
              (_label != SavedAddressLabel.other ||
                  _nameController.text.trim().isNotEmpty));

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _target = LatLng(existing.latitude, existing.longitude);
      _label = existing.label;
      _flatController.text = existing.flat;
      _landmarkController.text = existing.landmark ?? '';
      _nameController.text = existing.name ?? '';
      _street = existing.street;
      _area = existing.area;
      _city = existing.city;
      _region = existing.region;
      _isResolving = false;
    } else {
      _target = LatLng(widget.initialLatitude, widget.initialLongitude);
      _resolveAddress(_target);
    }
    for (final c in [_flatController, _nameController]) {
      c.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _geocodeDebounce?.cancel();
    _mapController?.dispose();
    _flatController.dispose();
    _landmarkController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _resolveAddress(LatLng target) async {
    setState(() => _isResolving = true);
    try {
      final customResolver = widget.addressResolver;
      if (customResolver != null) {
        final resolved = await customResolver(target);
        if (!mounted || target != _target) return;
        setState(() {
          _street = resolved.street;
          _area = resolved.area;
          _city = resolved.city;
          _region = resolved.region;
          _isResolving = false;
        });
        return;
      }

      final placemarks =
          await placemarkFromCoordinates(target.latitude, target.longitude);
      if (!mounted || target != _target) return;
      if (placemarks.isEmpty) throw StateError('no placemark');
      final p = placemarks.first;

      String clean(String? v) => v?.trim() ?? '';
      final road = clean(p.thoroughfare).isNotEmpty
          ? clean(p.thoroughfare)
          : clean(p.street);
      final area = clean(p.subLocality);
      final city = clean(p.locality).isNotEmpty
          ? clean(p.locality)
          : clean(p.administrativeArea);
      final state = clean(p.administrativeArea);
      final postal = clean(p.postalCode);

      setState(() {
        _street = [road, area]
            .where((e) => e.isNotEmpty && !e.contains('+'))
            .toSet()
            .join(', ');
        if (_street.isEmpty) _street = city.isEmpty ? 'Pinned location' : city;
        _area = area.isNotEmpty ? area : road;
        _city = city;
        _region = [
          [city, if (state != city) state]
              .where((e) => e.isNotEmpty)
              .join(', '),
          postal,
        ].where((e) => e.isNotEmpty).join(' ');
        _isResolving = false;
      });
    } catch (_) {
      if (!mounted || target != _target) return;
      setState(() {
        _street = 'Pinned location';
        _area = '';
        _city = '';
        _region = "Couldn't look up this address";
        _isResolving = false;
      });
    }
  }

  void _onCameraMove(CameraPosition position) {
    _target = position.target;
  }

  void _onCameraIdle() {
    _geocodeDebounce?.cancel();
    final target = _target;
    _geocodeDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _resolveAddress(target),
    );
  }

  Future<void> _moveTo(double lat, double lng) async {
    _target = LatLng(lat, lng);
    await _mapController?.animateCamera(CameraUpdate.newLatLng(_target));
  }

  Future<void> _locateMe() async {
    setState(() => _isLocating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          !await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Turn on location to use Locate me')),
          );
        }
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      await _moveTo(position.latitude, position.longitude);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Couldn't get your location. Try again."),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _changeArea() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const LocationPage(showSavedAddresses: false),
      ),
    );
    if (result is Map<String, dynamic> &&
        result['latitude'] is num &&
        result['longitude'] is num) {
      await _moveTo(
        (result['latitude'] as num).toDouble(),
        (result['longitude'] as num).toDouble(),
      );
    }
  }

  Future<void> _save() async {
    if (!_canSave) return;
    if (widget.pickOnly) {
      Navigator.pop(context, {
        'city': _city,
        'area': _area.isNotEmpty ? _area : _street,
        'latitude': _target.latitude,
        'longitude': _target.longitude,
      });
      return;
    }
    setState(() => _isSaving = true);
    final landmark = _landmarkController.text.trim();
    final address = SavedAddress(
      id: widget.existing?.id ?? SavedAddressStore.newId(),
      label: _label,
      name: _label == SavedAddressLabel.other
          ? _nameController.text.trim()
          : null,
      flat: _flatController.text.trim(),
      landmark: landmark.isEmpty ? null : landmark,
      street: _street,
      area: _area,
      city: _city,
      region: _region,
      latitude: _target.latitude,
      longitude: _target.longitude,
    );
    await SavedAddressStore.upsert(address);
    if (!mounted) return;
    Navigator.pop(context, address);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.theme.brightness == Brightness.dark;
    final screenHeight = MediaQuery.of(context).size.height;
    final visibleMapHeight =
        screenHeight * (widget.pickOnly ? 0.62 : 0.34);
    final surface = isDark ? AppColors.surfaceDark : HomeDesignTokens.surface;

    return Scaffold(
      backgroundColor: surface,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: visibleMapHeight + _sheetOverlap,
            child: _buildMap(isDark),
          ),
          Positioned.fill(
            top: visibleMapHeight,
            child: Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(_sheetRadius),
                ),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 12,
                          offset: const Offset(0, -2),
                        ),
                      ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Expanded(child: _buildForm(isDark)),
                  _buildSaveBar(isDark),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap(bool isDark) {
    final topInset = MediaQuery.of(context).padding.top;
    final accent = isDark
        ? PermissionColors.accent(true)
        : HomeDesignTokens.accentBlue;
    final surface = isDark ? AppColors.surfaceDark : HomeDesignTokens.surface;

    return Stack(
      children: [
        Positioned.fill(
          child: widget.mapPlaceholderBuilder != null
              ? widget.mapPlaceholderBuilder!(context)
              : GoogleMap(
                  initialCameraPosition:
                      CameraPosition(target: _target, zoom: 17),
                  onMapCreated: (c) => _mapController = c,
                  onCameraMove: _onCameraMove,
                  onCameraIdle: _onCameraIdle,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  myLocationButtonEnabled: false,
                  compassEnabled: false,
                ),
        ),
        // Optically center the pin in the visible map viewport above the sheet.
        IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.only(bottom: _sheetOverlap),
            child: Align(
              alignment: Alignment.center,
              child: Transform.translate(
                offset: const Offset(0, -18),
                child: _PinWithTooltip(isDark: isDark),
              ),
            ),
          ),
        ),
        Positioned(
          top: topInset + 10,
          left: HomeDesignTokens.screenGutter,
          child: _CircleButton(
            icon: Icons.chevron_left,
            onTap: () => Navigator.pop(context),
          ),
        ),
        Positioned(
          right: HomeDesignTokens.screenGutter,
          bottom: _sheetOverlap + 12,
          child: Material(
            color: surface,
            elevation: 2,
            shadowColor: Colors.black.withValues(alpha: 0.14),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: _isLocating ? null : _locateMe,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _isLocating
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                            ),
                          )
                        : Icon(Icons.near_me_outlined, size: 16, color: accent),
                    const SizedBox(width: 6),
                    Text(
                      'Locate me',
                      style: context.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm(bool isDark) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final accent = isDark
        ? PermissionColors.accent(true)
        : HomeDesignTokens.accentBlue;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HomeDesignTokens.screenGutter,
        22,
        HomeDesignTokens.screenGutter,
        16,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isResolving ? 'Finding address…' : _street,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  if (!_isResolving && _region.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      _region,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        fontSize: 13,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: _changeArea,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Change',
                style: context.textTheme.titleSmall?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        if (!widget.pickOnly) ...[
          const SizedBox(height: 22),
          _AddressField(
            controller: _flatController,
            label: 'Flat / house no. *',
            hint: 'Flat 4B, Lotus Apartments',
            isDark: isDark,
          ),
          const SizedBox(height: 18),
          _AddressField(
            controller: _landmarkController,
            label: 'Landmark (optional)',
            hint: 'Near Tower Park',
            isDark: isDark,
          ),
          const SizedBox(height: 22),
          Text(
            'SAVE AS',
            style: context.textTheme.labelSmall?.copyWith(
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final label in SavedAddressLabel.values)
                _LabelChip(
                  label: label.title,
                  selected: _label == label,
                  isDark: isDark,
                  onTap: () => setState(() => _label = label),
                ),
            ],
          ),
          if (_label == SavedAddressLabel.other) ...[
            const SizedBox(height: 18),
            _AddressField(
              controller: _nameController,
              label: 'Name this address *',
              hint: "e.g. Mom's place",
              isDark: isDark,
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildSaveBar(bool isDark) {
    final bg = isDark ? AppColors.primaryDarkTheme : HomeDesignTokens.textPrimary;
    final fg = isDark ? AppColors.onPrimaryDarkTheme : Colors.white;
    final surface = isDark ? AppColors.surfaceDark : HomeDesignTokens.surface;

    return Container(
      color: surface,
      padding: EdgeInsets.fromLTRB(
        HomeDesignTokens.screenGutter,
        10,
        HomeDesignTokens.screenGutter,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      child: SizedBox(
        width: double.infinity,
        height: AppSizes.buttonHeightMain,
        child: FilledButton(
          onPressed: _canSave ? _save : null,
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: bg.withValues(alpha: 0.35),
            disabledForegroundColor: fg.withValues(alpha: 0.8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            widget.pickOnly
                ? 'Confirm location'
                : (_isEditing ? 'Update address' : 'Save address'),
            style: context.textTheme.titleSmall?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _PinWithTooltip extends StatelessWidget {
  final bool isDark;

  const _PinWithTooltip({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final pinColor = HomeDesignTokens.textPrimary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: pinColor,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            'Your salon visits start here',
            style: context.textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(width: 2, height: 17, color: pinColor),
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: pinColor.withValues(alpha: isDark ? 0.25 : 0.14),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: pinColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = context.theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.surfaceDark : HomeDesignTokens.surface,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            icon,
            size: 22,
            color: isDark
                ? AppColors.textPrimaryDark
                : HomeDesignTokens.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _AddressField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final bool isDark;

  const _AddressField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final border = isDark ? AppColors.borderDark : const Color(0xFFD1D5DB);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final textHint =
        isDark ? AppColors.textHintDark : HomeDesignTokens.textHint;

    return TextField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      style: context.textTheme.bodyLarge?.copyWith(
        fontSize: 15,
        color: textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: context.textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          color: textSecondary,
        ),
        hintStyle: context.textTheme.bodyLarge?.copyWith(
          fontSize: 15,
          color: textHint,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: textPrimary, width: 1.5),
        ),
      ),
    );
  }
}

class _LabelChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _LabelChip({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final selectedBg = isDark
        ? PermissionColors.accent(true).withValues(alpha: 0.14)
        : HomeDesignTokens.accentBlueBg;
    final unselectedBorder =
        isDark ? AppColors.borderDark : const Color(0xFFD1D5DB);

    return Material(
      color: selected
          ? selectedBg
          : (isDark ? AppColors.surfaceDark : HomeDesignTokens.surface),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? textPrimary : unselectedBorder,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Text(
            label,
            style: context.textTheme.labelLarge?.copyWith(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? textPrimary : textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
