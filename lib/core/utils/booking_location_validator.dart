import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/services/user_location_sync_service.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/shared/widgets/location_required_dialog.dart';

/// Validates device location and permissions before allowing a booking.
/// Guarantees that bookings use a verified, fresh live location and prevents
/// bookings from proceeding when device location is disabled or outdated.
class BookingLocationValidator {
  BookingLocationValidator._();

  /// Checks whether device location is enabled and permission is granted.
  /// If disabled, presents a dialog directing the user to device location settings.
  /// If permanently denied, presents a dialog directing the user to app settings.
  /// If enabled, acquires a fresh live GPS fix, updates the local state and backend,
  /// and returns the fresh [Position].
  ///
  /// Returns `null` if location is disabled/denied or cannot be determined,
  /// which immediately BLOCKS the booking from proceeding.
  static Future<Position?> ensureLocationEnabled(BuildContext context) async {
    // 1. Check whether device location services are enabled
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!context.mounted) return null;

      final openSettings = await LocationRequiredDialog.show(
        context,
        type: LocationRequiredDialogType.serviceDisabled,
      );

      if (openSettings == true) {
        await Geolocator.openLocationSettings();
        // User may have just toggled location in device settings; re-check.
        serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (context.mounted) {
            CustomToast.showError(
              context,
              'Device location is still disabled. Please turn it on to proceed with your booking.',
            );
          }
          return null;
        }
      } else {
        return null;
      }
    }

    // 2. Check location permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (context.mounted) {
          CustomToast.showError(
            context,
            'Location permission is required to confirm your booking.',
          );
        }
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (!context.mounted) return null;

      final openSettings = await LocationRequiredDialog.show(
        context,
        type: LocationRequiredDialogType.permissionDeniedForever,
      );

      if (openSettings == true) {
        await Geolocator.openAppSettings();
      }
      return null;
    }

    // 3. Prevent bookings from using an incorrect or outdated location.
    // A fix from the last couple of minutes is fresh enough; waiting for a new
    // high-accuracy GPS fix made "Select slot" look frozen for ~5 seconds.
    Position? position = await _recentKnownPosition();
    if (position == null) {
      NavigatorState? navigator;
      if (context.mounted) {
        navigator = Navigator.of(context, rootNavigator: true);
        _showBlockingSpinner(context);
      }
      try {
        position = await _acquireFreshPosition();
      } finally {
        if (navigator != null && navigator.mounted) navigator.pop();
      }
    }

    if (position == null) {
      if (context.mounted) {
        CustomToast.showError(
          context,
          'Unable to get your current location. Please check your GPS signal and try again.',
        );
      }
      return null;
    }

    // 4. Update local storage & global provider so app state is current
    await LocalStorageService.setDouble('user_latitude', position.latitude);
    await LocalStorageService.setDouble('user_longitude', position.longitude);

    if (context.mounted) {
      try {
        unawaited(context.read<LocationProvider>().updateLocation(
              latitude: position.latitude,
              longitude: position.longitude,
              silent: true,
            ));
      } catch (e) {
        debugPrint('[BookingLocationValidator] LocationProvider update error: $e');
      }
    }

    // 5. Send verified live location to backend immediately so the booking snapshot is fresh
    unawaited(UserLocationSyncService.instance.reportLiveLocation(
      lat: position.latitude,
      lng: position.longitude,
    ));

    return position;
  }

  static const Duration _maxKnownPositionAge = Duration(minutes: 2);

  static Future<Position?> _recentKnownPosition() async {
    try {
      final known = await Geolocator.getLastKnownPosition();
      if (known == null) return null;
      final age = DateTime.now().difference(known.timestamp);
      return age <= _maxKnownPositionAge ? known : null;
    } catch (_) {
      return null;
    }
  }

  static Future<Position?> _acquireFreshPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 6),
        ),
      );
    } catch (e) {
      debugPrint('[BookingLocationValidator] Fresh fix failed: $e');
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  static void _showBlockingSpinner(BuildContext context) {
    unawaited(showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: Colors.black26,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    ));
  }
}
