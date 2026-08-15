import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:locallink/l10n/app_localizations.dart';

class JobLocationPickerPage extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;

  const JobLocationPickerPage({
    super.key,
    this.initialLat,
    this.initialLng,
  });

  @override
  State<JobLocationPickerPage> createState() => _JobLocationPickerPageState();
}

class _JobLocationPickerPageState extends State<JobLocationPickerPage> {
  static const LatLng _defaultCenter = LatLng(41.2995, 69.2401);
  LatLng? _selected;
  bool _hasLocationPermission = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null) {
      _selected = LatLng(widget.initialLat!, widget.initialLng!);
    }
    _syncLocationPermissionState();
  }

  Future<void> _syncLocationPermissionState() async {
    final permission = await Geolocator.checkPermission();
    final hasPermission =
        permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
    if (!mounted || _hasLocationPermission == hasPermission) {
      return;
    }

    setState(() {
      _hasLocationPermission = hasPermission;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentCenter = _selected ?? _defaultCenter;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.jobsPickLocationTitle)),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: currentCenter, zoom: 14),
            myLocationButtonEnabled: true,
            myLocationEnabled: _hasLocationPermission,
            onTap: (latLng) {
              setState(() {
                _selected = latLng;
              });
            },
            markers: {
              if (_selected != null)
                Marker(
                  markerId: const MarkerId('selected_job_location'),
                  position: _selected!,
                ),
            },
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: ElevatedButton(
              onPressed: _selected == null
                  ? null
                  : () {
                      Navigator.of(context).pop<Map<String, double>>({
                        'latitude': _selected!.latitude,
                        'longitude': _selected!.longitude,
                      });
                    },
              child: Text(
                _selected == null
                    ? l10n.jobsTapToSelectLocation
                    : l10n.jobsUseLocation,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
