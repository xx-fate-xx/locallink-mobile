import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';

/// Tracks device GPS and periodically PATCHes the live-location endpoint.
///
/// Usage:
///   final svc = LiveLocationService(dioClient: ..., listingType: 'job', listingId: '42');
///   svc.start();   // begins streaming
///   svc.stop();    // cancels stream subscription and cleans up
///
/// The service:
/// - Throttles pushes to [_minIntervalSeconds] (default 3 s).
/// - Suppresses pushes when the device hasn't moved more than [_minDistanceMeters].
/// - Stops automatically if the listing owner navigates away (call [stop]).
class LiveLocationService {
  LiveLocationService({
    required this.dioClient,
    required this.listingType,
    required this.listingId,
    int minIntervalSeconds = 3,
    double minDistanceMeters = 3,
  })  : _minIntervalSeconds = minIntervalSeconds,
        _minDistanceMeters = minDistanceMeters;

  final DioClient dioClient;

  /// 'job' | 'market' | 'service'
  final String listingType;
  final String listingId;

  final int _minIntervalSeconds;
  final double _minDistanceMeters;

  StreamSubscription<Position>? _sub;
  Timer? _fallbackTimer;
  Position? _lastPushed;
  DateTime? _lastPushTime;
  bool _running = false;

  bool get isRunning => _running;

  void start() {
    if (_running) return;
    _running = true;
    // ignore: avoid_print
    debugPrint('⚡ LiveLocationService: start() listingType=$listingType id=$listingId');

    _startWithPermissionCheck();
  }

  Future<void> _startWithPermissionCheck() async {
    // Check & request location permission
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      // ignore: avoid_print
      debugPrint('⚡ LiveLocationService: location permission denied, cannot track');
      _running = false;
      return;
    }
    // ignore: avoid_print
    debugPrint('⚡ LiveLocationService: permission=$permission');

    // Check if location services are enabled
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // ignore: avoid_print
      debugPrint('⚡ LiveLocationService: location services disabled');
      _running = false;
      return;
    }

    if (!_running) return; // was stopped before permission resolved

    // Push current position immediately (stream only fires on CHANGE,
    // so the initial static position would otherwise be missed).
    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (_running) await _onPosition(current);
    } catch (e) {
      // ignore: avoid_print
      debugPrint('⚡ LiveLocationService: getCurrentPosition error $e');
    }

    if (!_running) return;

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0, // emit every update regardless of distance
    );

    _sub = Geolocator.getPositionStream(locationSettings: locationSettings)
        .listen(
      _onPosition,
      onError: (e) {
        // ignore: avoid_print
        debugPrint('⚡ LiveLocationService: stream error $e');
      },
      cancelOnError: false,
    );

    // Fallback timer: push position every 6 s in case the stream doesn't fire
    // (e.g. on Android emulator with manual location changes).
    _fallbackTimer = Timer.periodic(const Duration(seconds: 6), (_) async {
      if (!_running) return;
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        if (_running) await _onPosition(pos);
      } catch (_) {}
    });
  }

  void stop() {
    _running = false;
    _sub?.cancel();
    _sub = null;
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    _lastPushed = null;
    _lastPushTime = null;
  }

  Future<void> _onPosition(Position pos) async {
    if (!_running) return;

    final now = DateTime.now();

    // Throttle: enforce minimum interval
    if (_lastPushTime != null) {
      final elapsed = now.difference(_lastPushTime!).inSeconds;
      if (elapsed < _minIntervalSeconds) return;
    }

    // Suppress if barely moved
    if (_lastPushed != null) {
      final dist = Geolocator.distanceBetween(
        _lastPushed!.latitude,
        _lastPushed!.longitude,
        pos.latitude,
        pos.longitude,
      );
      if (dist < _minDistanceMeters) return;
    }

    _lastPushed = pos;
    _lastPushTime = now;

    await _pushLocation(pos.latitude, pos.longitude);
  }

  Future<void> _pushLocation(double lat, double lng) async {
    final path = ApiConstants.liveLocationUpdate
        .replaceFirst('{type}', listingType)
        .replaceFirst('{id}', listingId);
    // ignore: avoid_print
    debugPrint('⚡ LiveLocationService: PATCH $path lat=$lat lng=$lng');

    try {
      await dioClient.dio.patch<void>(
        path,
        data: {'latitude': lat, 'longitude': lng},
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 422) {
        // Listing is no longer in live-tracking mode; stop pushing.
        // ignore: avoid_print
        debugPrint('⚡ LiveLocationService: 422 received, stopping push for $listingType/$listingId');
        stop();
        return;
      }
      // Silently drop other push failures — the next position event will retry.
    }
  }
}
