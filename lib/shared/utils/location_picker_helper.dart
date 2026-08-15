import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../features/map/data/services/location_service.dart';
import '../../features/map/domain/entities/location.dart';
import '../../features/map/presentation/widgets/post_fullscreen_location_picker.dart';

/// Opens [PostFullscreenLocationPicker] as a fullscreen modal route and
/// returns the user's selection, or `null` if the user cancelled.
///
/// Callers are responsible for applying the result to their own state.
Future<PostFullscreenLocationPickerResult?> openFullscreenLocationPicker({
  required BuildContext context,
  required String selectionPinAssetPath,
  required LatLng initialCenter,
  required double initialZoom,
  required PostPickerMapMode initialMapMode,
  required MapRegion selectedRegion,
  required Location? currentLocation,
  required Future<Location?> Function() requestCurrentLocation,
}) {
  return Navigator.of(context).push<PostFullscreenLocationPickerResult>(
    MaterialPageRoute(
      builder: (_) => PostFullscreenLocationPicker(
        selectionPinAssetPath: selectionPinAssetPath,
        initialCenter: initialCenter,
        initialZoom: initialZoom,
        initialMapMode: initialMapMode,
        selectedRegion: selectedRegion,
        currentLocation: currentLocation,
        requestCurrentLocation: requestCurrentLocation,
      ),
      fullscreenDialog: true,
    ),
  );
}
