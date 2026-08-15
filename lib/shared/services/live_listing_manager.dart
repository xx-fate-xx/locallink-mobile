import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../../core/network/dio_client.dart';
import 'live_location_service.dart';

/// Global singleton that manages active [LiveLocationService] GPS pushers.
///
/// When a user posts a listing with `locationType = 'live'`, call [start].
/// The service will begin streaming GPS coordinates to the backend via
/// `PATCH /listings/{type}/{id}/live-location`.
///
/// The service for a listing stops automatically via [stop] or [stopAll].
class LiveListingManager {
  LiveListingManager({required this.dioClient});

  final DioClient dioClient;

  final Map<String, LiveLocationService> _active = {};

  /// Start GPS streaming for a listing. No-op if already running.
  void start({required String type, required String id}) {
    final key = '${type}_$id';
    if (_active.containsKey(key)) {
      // ignore: avoid_print
      debugPrint('⚡ LiveListingManager: already running $key');
      return;
    }
    // ignore: avoid_print
    debugPrint('⚡ LiveListingManager: starting GPS push for $key');
    developer.log(
      '⚡ LiveListingManager: starting GPS push for $key',
      name: 'live_tracking',
    );
    final svc = LiveLocationService(
      dioClient: dioClient,
      listingType: type,
      listingId: id,
    );
    _active[key] = svc;
    svc.start();
  }

  /// Stop GPS streaming for a listing.
  void stop({required String type, required String id}) {
    final key = '${type}_$id';
    final svc = _active.remove(key);
    if (svc != null) {
      developer.log(
        '⚡ LiveListingManager: stopping GPS push for $key',
        name: 'live_tracking',
      );
      svc.stop();
    }
  }

  /// Stop all active GPS pushers.
  void stopAll() {
    for (final entry in _active.entries) {
      developer.log(
        '⚡ LiveListingManager: stopping GPS push for ${entry.key}',
        name: 'live_tracking',
      );
      entry.value.stop();
    }
    _active.clear();
  }

  /// Returns true if GPS push is currently active for the given listing.
  bool isActive({required String type, required String id}) =>
      _active.containsKey('${type}_$id');

  /// All keys currently being pushed (e.g. 'job_3').
  Set<String> get activeKeys => _active.keys.toSet();
}
