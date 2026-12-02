/// Harness-only pages that open the app's location picker and permission
/// sheets the way Home does, and print what they returned so tests can check
/// it. Home itself needs too much backend to run here.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/location/presentation/pages/location_page.dart';
import 'package:tressy/shared/widgets/location_permission_dialog.dart';
import 'package:tressy/shared/widgets/location_required_dialog.dart';
import 'package:tressy/shared/widgets/notification_permission_sheet.dart';

/// Stands in for Home's location header: opens [LocationPage] and applies the
/// pick to [LocationProvider], as `HomePage._openLocationPicker` does.
class LocationPickerHost extends StatefulWidget {
  const LocationPickerHost({super.key});

  static const path = '/e2e/location-picker';

  @override
  State<LocationPickerHost> createState() => _LocationPickerHostState();
}

class _LocationPickerHostState extends State<LocationPickerHost> {
  String _picked = 'nothing';

  Future<void> _open() async {
    final provider = context.read<LocationProvider>();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LocationPage()),
    );
    if (!mounted) return;
    if (result is Map<String, dynamic>) {
      await provider.updateLocation(
        latitude: (result['latitude'] as num).toDouble(),
        longitude: (result['longitude'] as num).toDouble(),
        city: result['city']?.toString(),
        area: result['area']?.toString(),
        silent: true,
      );
      setState(() => _picked = '${result['area']} / ${result['city']}');
    } else {
      setState(() => _picked = 'nothing');
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationProvider>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Picked: $_picked'),
              Text('App location: ${location.area} / ${location.city}'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _open,
                child: const Text('Open location picker'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens each permission sheet on demand and prints how it was closed.
class PermissionPromptsHost extends StatefulWidget {
  const PermissionPromptsHost({super.key});

  static const path = '/e2e/prompts';

  @override
  State<PermissionPromptsHost> createState() => _PermissionPromptsHostState();
}

class _PermissionPromptsHostState extends State<PermissionPromptsHost> {
  String _result = 'none';

  void _set(String result) {
    if (mounted) setState(() => _result = result);
  }

  Future<void> _locationSoftPrompt({required bool manualEntry}) async {
    var result = 'none';
    await LocationPermissionDialog.show(
      context,
      onAllow: () => result = 'allow',
      onDeny: () => result = 'deny',
      onEnterManually: manualEntry ? () => result = 'manual' : null,
    );
    _set(result);
  }

  Future<void> _requiredSheet(LocationRequiredDialogType type) async {
    final location = context.read<LocationProvider>();
    final place = location.area.isNotEmpty ? location.area : location.city;
    final open = await LocationRequiredDialog.show(
      context,
      type: type,
      // As Home's blocked banner does.
      cancelLabel: type == LocationRequiredDialogType.permissionDeniedForever &&
              place.isNotEmpty
          ? 'Keep using $place'
          : null,
    );
    _set(open == true ? 'open settings' : 'dismissed');
  }

  Future<void> _notifications() async {
    final allowed = await NotificationPermissionSheet.show(context);
    _set(allowed ? 'allow' : 'not now');
  }

  @override
  Widget build(BuildContext context) {
    Widget open(String label, VoidCallback onPressed) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ElevatedButton(onPressed: onPressed, child: Text(label)),
        );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Result: $_result'),
              const SizedBox(height: 16),
              open('Show location soft prompt',
                  () => _locationSoftPrompt(manualEntry: false)),
              open('Show location soft prompt with manual entry',
                  () => _locationSoftPrompt(manualEntry: true)),
              open(
                  'Show GPS off sheet',
                  () => _requiredSheet(
                      LocationRequiredDialogType.serviceDisabled)),
              open(
                  'Show location blocked sheet',
                  () => _requiredSheet(
                      LocationRequiredDialogType.permissionDeniedForever)),
              open('Show notification sheet', _notifications),
            ],
          ),
        ),
      ),
    );
  }
}
