import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/location.dart';
import '../../domain/repositories/map_repository.dart';

/// ������ ��� ������ �����
enum MapRegion { postSoviet, western }

/// ������� ��������� ������������� �������
class DetectedRegionChangedEvent {
  final MapRegion newRegion;
  final MapRegion previousRegion;
  final Location location;

  DetectedRegionChangedEvent({
    required this.newRegion,
    required this.previousRegion,
    required this.location,
  });

  /// ����� �� ���������� ������������ �����?
  /// (���� ������������ ������ ���������� �� ���������� �������������)
  bool shouldPromptSwitch(MapRegion selectedRegion) =>
      newRegion != selectedRegion;
}

/// ���������� ������ ����������
///
/// ����������� ��� ������ ���������� �:
/// - �������� ������� ����������
/// - ���������� ������ ��� ������ ����� (Yandex/Google)
/// - �������� ��������� ��� �������� �������
/// - ������������� Stream ��� ������������ ���������
class LocationService {
  final MapRepository? _repository;

  // Singleton pattern
  static LocationService? _instance;
  static LocationService get instance {
    _instance ??= LocationService._();
    return _instance!;
  }

  LocationService._() : _repository = null;

  LocationService({MapRepository? repository}) : _repository = repository;

  // ������� �������
  Location? _currentLocation;
  Location? get currentLocation => _currentLocation;

  // Google Maps only — Yandex Maps removed
  MapRegion _selectedRegion = MapRegion.western;
  MapRegion get region => MapRegion.western;

  // ��������� ������������ ������ (�� ������ ������� �������)
  MapRegion _detectedRegion = MapRegion.postSoviet;
  MapRegion get detectedRegion => _detectedRegion;

  // ������ �������������
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  Future<void>? _initializationInFlight;
  Future<bool>? _permissionRequestInFlight;
  Future<Either<Failure, Location>>? _refreshInFlight;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // StreamController ��� �����������
  final _locationController = StreamController<Location?>.broadcast();
  Stream<Location?> get locationStream => _locationController.stream;

  final _regionController = StreamController<MapRegion>.broadcast();
  Stream<MapRegion> get regionStream => _regionController.stream;

  final _detectedRegionController =
      StreamController<DetectedRegionChangedEvent>.broadcast();
  Stream<DetectedRegionChangedEvent> get detectedRegionStream =>
      _detectedRegionController.stream;

  final _stateController = StreamController<LocationServiceState>.broadcast();
  Stream<LocationServiceState> get stateStream => _stateController.stream;

  // StreamSubscription ��� ������������ ��������� �������
  StreamSubscription<Position>? _positionSubscription;

  // ��������� ���������� ��� ����������� ����� ������� (� ��)
  static const double _regionChangeThresholdKm = 50.0;

  void _log(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  /// ������������� ������� - ���������� ��� ������ ����������
  Future<void> initialize() async {
    if (_isInitialized) return;

    final inFlight = _initializationInFlight;
    if (inFlight != null) {
      await inFlight;
      return;
    }

    _initializationInFlight = _initializeInternal();
    try {
      await _initializationInFlight;
    } finally {
      _initializationInFlight = null;
    }
  }

  Future<void> _initializeInternal() async {
    _log('?? LocationService: Starting initialization...');
    _isLoading = true;
    _emitState();

    try {
      // 1. Проверяем разрешение
      final hasPermission = await _checkAndRequestPermission();
      if (!hasPermission) {
        _errorMessage = 'Доступ к геолокации не предоставлен';
        _isLoading = false;
        _isInitialized = true;
        _emitState();
        _log('🏥 LocationService: Permission denied');
        return;
      }

      // 2. Проверяем включена ли служба геолокации
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _errorMessage = 'Служба геолокации отключена на устройстве';
        _isLoading = false;
        _isInitialized = true;
        _emitState();
        _log('🏥 LocationService: Location services disabled');
        return;
      }

      // 3. Получаем текущую геопозицию
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 15),
      );

      _currentLocation = Location(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      // 4. ���������� ������
      _detectedRegion = _determineRegion(_currentLocation!);
      // ��� ������������� ��������� ������ = ������������
      _selectedRegion = _detectedRegion;

      // 5. ��������� � ����������� ���� �� ����
      if (_repository != null) {
        await _repository.saveLastLocation(_currentLocation!);
      }

      _isLoading = false;
      _isInitialized = true;
      _errorMessage = null;

      // ���������� ����������
      _locationController.add(_currentLocation);
      _regionController.add(_selectedRegion);
      _emitState();

      // Start continuous GPS updates after successful bootstrap.
      _startPositionTracking();

      _log('? LocationService: Initialized successfully');
      _log(
        '   ?? Location: ${_currentLocation!.latitude}, ${_currentLocation!.longitude}',
      );
      _log(
        '   ??? Detected region: ${_detectedRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
      );
      _log(
        '   ?? Selected region: ${_selectedRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
      );
    } catch (e) {
      _log('? LocationService: Error during initialization: $e');
      _errorMessage = 'Ошибка инициализации геолокации: $e';
      _isLoading = false;
      _isInitialized = true;
      _emitState();

      //
      await _loadCachedLocation();
    }
  }

  /// ��������� ������������ �������
  Future<void> _loadCachedLocation() async {
    if (_repository == null) return;

    try {
      final result = await _repository.getLastLocation();
      result.fold((failure) => null, (location) {
        if (location != null) {
          _currentLocation = location;
          _detectedRegion = _determineRegion(location);
          _selectedRegion = _detectedRegion;
          _locationController.add(_currentLocation);
          _regionController.add(_selectedRegion);
          _emitState();
          _log('?? LocationService: Loaded cached location');
        }
      });
    } catch (e) {
      _log('?? LocationService: Failed to load cached location: $e');
    }
  }

  /// ��������� � ��������� ����������
  Future<bool> _checkAndRequestPermission() async {
    final inFlight = _permissionRequestInFlight;
    if (inFlight != null) {
      return await inFlight;
    }

    _permissionRequestInFlight = _checkAndRequestPermissionInternal();
    try {
      return await _permissionRequestInFlight!;
    } finally {
      _permissionRequestInFlight = null;
    }
  }

  Future<bool> _checkAndRequestPermissionInternal() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return false;
      }

      await _requestPreciseAccuracyIfAvailable();

      return true;
    } catch (e) {
      _log('? LocationService: Permission request failed: $e');
      return false;
    }
  }

  Future<void> _requestPreciseAccuracyIfAvailable() async {
    try {
      final accuracyStatus = await Geolocator.getLocationAccuracy();
      if (accuracyStatus == LocationAccuracyStatus.reduced) {
        await Geolocator.requestTemporaryFullAccuracy(
          purposeKey: 'map_precise_location',
        );
      }
    } catch (_) {
      // Full-accuracy request is not supported on every platform/configuration.
    }
  }

  /// ���������� ������ �� �����������
  MapRegion _determineRegion(Location location) {
    final lat = location.latitude;
    final lon = location.longitude;

    // ������������� ������ (��� + ������)
    // ������, �������, ��������, ���������, ����������, �����������,
    // ����������, ������������, �����������, �������, ������, �������

    // ���������� ������� ��� ��� �������
    final isPostSoviet =
        // ����������� ���� + ������
        (lat >= 35 && lat <= 82 && lon >= 26 && lon <= 180) ||
        // ��������� ������ (��������, �������, �������)
        (lat >= 44 && lat <= 57 && lon >= 22 && lon <= 41) ||
        // ��������������� �������
        (lat >= 54 && lat <= 56 && lon >= 19 && lon <= 23);

    return isPostSoviet ? MapRegion.postSoviet : MapRegion.western;
  }

  /// �������� ������� �������
  Future<Either<Failure, Location>> refreshLocation() async {
    final inFlight = _refreshInFlight;
    if (inFlight != null) {
      return await inFlight;
    }

    _refreshInFlight = _refreshLocationInternal();
    try {
      return await _refreshInFlight!;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<Either<Failure, Location>> _refreshLocationInternal() async {
    _isLoading = true;
    _emitState();

    try {
      final hasPermission = await _checkAndRequestPermission();
      if (!hasPermission) {
        _isLoading = false;
        _emitState();
        return Left(LocationFailure('������ � ���������� ��������'));
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 15),
      );

      _currentLocation = Location(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      // ���������� ����� ������ �� ������ ������� �������
      final previousDetected = _detectedRegion;
      _detectedRegion = _determineRegion(_currentLocation!);

      if (_repository != null) {
        await _repository.saveLastLocation(_currentLocation!);
      }

      _isLoading = false;
      _errorMessage = null;

      _locationController.add(_currentLocation);

      // Keep live tracking active after explicit refresh as well.
      _startPositionTracking();

      // ���� ������������ ������ ���������, ���������� �������
      if (_detectedRegion != previousDetected) {
        final event = DetectedRegionChangedEvent(
          newRegion: _detectedRegion,
          previousRegion: previousDetected,
          location: _currentLocation!,
        );
        _detectedRegionController.add(event);

        _log('?? LocationService: Detected region changed');
        _log(
          '   From: ${previousDetected == MapRegion.postSoviet ? "Yandex" : "Google"}',
        );
        _log(
          '   To: ${_detectedRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
        );
      }

      _emitState();

      return Right(_currentLocation!);
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Ошибка: $e';
      _emitState();
      return Left(LocationFailure('Ошибка обновления местоположения: $e'));
    }
  }

  ///     ( )
  Future<MapRegion> determineRegionByLocation(double lat, double lon) async {
    final location = Location(latitude: lat, longitude: lon);
    final detectedRegion = _determineRegion(location);

    // �� ������ ��������� ������ �������������!
    // ������ ������� ������������ ������
    if (detectedRegion != _detectedRegion) {
      _detectedRegion = detectedRegion;
      final event = DetectedRegionChangedEvent(
        newRegion: _detectedRegion,
        previousRegion: _selectedRegion,
        location: location,
      );
      _detectedRegionController.add(event);
    }

    return detectedRegion;
  }

  /// ���������� ��������� ������ (����� ����������������� ������)
  void setSelectedRegion(MapRegion region) {
    if (_selectedRegion == region) return;

    _selectedRegion = region;
    _regionController.add(_selectedRegion);
    _emitState();

    _log(
      '??? LocationService: Selected region changed to: ${_selectedRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
    );
  }

  /// ��������� ������������ ��������� ������� � �������� �������
  void _startPositionTracking() {
    // ������������� ���������� �������� ���� ��� ����
    _positionSubscription?.cancel();

    _log('');
    _log('===========================================================');
    _log('?? LocationService: �������� ������������ �������...');
    _log(
      '   ������� ��������� ������: ${_selectedRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
    );
    _log(
      '   ����������: ����� �������� ���������� ������ 10 ��� ��� ��� �������� �� 50�+',
    );
    _log('===========================================================');
    _log('');

    // ������������� �� ����� ������� � ������� ���������
    // ���������� ������ 10 ������ ��� ��� �������� �� 50+ ������
    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 50, // �����
          ),
        ).listen(
          (Position position) {
            _onPositionUpdate(position);
          },
          onError: (error) {
            _log('?? LocationService: Position tracking error: $error');
          },
        );
  }

  /// ���������� ���������� �������
  Future<void> _onPositionUpdate(Position position) async {
    final newLocation = Location(
      latitude: position.latitude,
      longitude: position.longitude,
    );

    // ���������, ����������� �� ���������� �������
    final previousRegion = _detectedRegion;
    final newDetectedRegion = _determineRegion(newLocation);

    // ��������� ������� �������
    _currentLocation = newLocation;
    _locationController.add(_currentLocation);
    _emitState();

    // ��������� � �����������
    if (_repository != null) {
      await _repository.saveLastLocation(_currentLocation!);
    }

    // ���� ������ ��������� - ���������� �������
    if (newDetectedRegion != previousRegion) {
      _detectedRegion = newDetectedRegion;

      final event = DetectedRegionChangedEvent(
        newRegion: _detectedRegion,
        previousRegion: previousRegion,
        location: _currentLocation!,
      );

      _detectedRegionController.add(event);

      _log('');
      _log('===========================================================');
      _log('?? LocationService: ������ ���������!');
      _log(
        '   ?? ����� �������: ${newLocation.latitude}, ${newLocation.longitude}',
      );
      _log(
        '   ����: ${previousRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
      );
      _log(
        '   �����: ${_detectedRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
      );
      _log(
        '   ��������� ������: ${_selectedRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
      );
      _log('   ������� ���������� � detectedRegionStream');
      _log('===========================================================');
      _log('');
    }
  }

  /// ���������� ������������ �������
  void _stopPositionTracking() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _log('?? LocationService: Position tracking stopped');
  }

  void _emitState() {
    _stateController.add(
      LocationServiceState(
        location: _currentLocation,
        region: _selectedRegion,
        isLoading: _isLoading,
        isInitialized: _isInitialized,
        errorMessage: _errorMessage,
      ),
    );
  }

  /// ���������� �������
  void dispose() {
    _stopPositionTracking();
    _locationController.close();
    _regionController.close();
    _detectedRegionController.close();
    _stateController.close();
  }
}

/// ��������� ������� ����������
class LocationServiceState {
  final Location? location;
  final MapRegion region;
  final bool isLoading;
  final bool isInitialized;
  final String? errorMessage;

  const LocationServiceState({
    this.location,
    this.region = MapRegion.postSoviet,
    this.isLoading = false,
    this.isInitialized = false,
    this.errorMessage,
  });

  bool get hasLocation => location != null;
  bool get hasError => errorMessage != null;
}

/// Failure ��� ������ ����������
class LocationFailure extends Failure {
  const LocationFailure(String message) : super(message);
}

/// ������ ����������� ������� (��� �������� ������������� � MapContainer)
class RegionService {
  final LocationService _locationService;

  RegionService({LocationService? locationService})
    : _locationService = locationService ?? LocationService.instance;

  MapRegion getRegion() => _locationService.region;

  Future<MapRegion> determineRegionByLocation(double lat, double lon) {
    return _locationService.determineRegionByLocation(lat, lon);
  }

  Stream<MapRegion> get regionStream => _locationService.regionStream;
}
