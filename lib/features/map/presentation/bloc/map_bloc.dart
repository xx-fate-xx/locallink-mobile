import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/location.dart';
import '../../domain/usecases/update_location_usecase.dart';
import '../../data/services/location_service.dart';
import 'map_event.dart';
import 'map_state.dart';

/// BLoC ��� ���������� ������ (������, �������)
/// 
/// ������ ���������� ���������� LocationService ��� ���������
/// ����������, ������� ������������ ��� ������ ����������
class MapBloc extends Bloc<MapEvent, MapState> {
  final UpdateLocationUseCase _updateLocationUseCase;
  final GetLastLocationUseCase _getLastLocationUseCase;
  final LocationService _locationService;
  
  StreamSubscription<Location?>? _locationSubscription;
  StreamSubscription<LocationServiceState>? _stateSubscription;

  static const bool _verboseLogs = bool.fromEnvironment(
    'MAP_VERBOSE_LOGS',
    defaultValue: false,
  );

  static void _log(String message) {
    if (!kDebugMode || !_verboseLogs) {
      return;
    }
    debugPrint(message);
  }

  MapBloc({
    required UpdateLocationUseCase updateLocationUseCase,
    required GetLastLocationUseCase getLastLocationUseCase,
    LocationService? locationService,
  }) : _updateLocationUseCase = updateLocationUseCase,
       _getLastLocationUseCase = getLastLocationUseCase,
       _locationService = locationService ?? GetIt.instance<LocationService>(),
       super(MapState.initial()) {
    on<MapInitialized>(_onInitialized);
    on<MapLocationRequested>(_onLocationRequested);
    on<MapLocationReceived>(_onLocationReceived);
    on<MapCameraMoved>(_onCameraMoved);
    on<MapZoomChanged>(_onZoomChanged);
    on<MapTapped>(_onTapped);
    on<MapLongPressed>(_onLongPressed);
    
    // ������������� �� ��������� ������� �� LocationService
    _subscribeToLocationService();
  }
  
  void _subscribeToLocationService() {
    // ������������� �� ����� �������
    _locationSubscription = _locationService.locationStream.listen((location) {
      if (location != null) {
        add(MapLocationReceived(location));
      }
    });
    
    // ������������� �� ��������� �������
    _stateSubscription = _locationService.stateStream.listen((serviceState) {
      if (serviceState.hasLocation && serviceState.location != null) {
        // ���� ������� ��� ���� - ���������� �
        if (state.currentLocation == null) {
          add(MapLocationReceived(serviceState.location!));
        }
      }
    });
  }

  /// ������������� �����
  Future<void> _onInitialized(
    MapInitialized event,
    Emitter<MapState> emit,
  ) async {
    _log('??? MapBloc: Initializing...');
    
    // ���������, ���� �� ��� ������� � LocationService
    if (_locationService.currentLocation != null) {
      _log('??? MapBloc: Using location from LocationService');
      emit(
        state.copyWith(
          currentLocation: _locationService.currentLocation,
          cameraPosition: _locationService.currentLocation,
          locationStatus: LocationStatus.loaded,
        ),
      );
      return;
    }
    
    // ���� LocationService ��� ����������� - ���
    if (_locationService.isLoading) {
      _log('??? MapBloc: LocationService is loading, waiting...');
      emit(state.copyWith(locationStatus: LocationStatus.loading));
      return;
    }
    
    // ���� LocationService ��� ��������������� �� ��� ������� - 
    // ������� ��������� �� ����
    final lastLocationResult = await _getLastLocationUseCase(const NoParams());

    lastLocationResult.fold((failure) => null, (location) {
      if (location != null) {
        emit(
          state.copyWith(
            currentLocation: location,
            cameraPosition: location,
            locationStatus: LocationStatus.loaded,
          ),
        );
      }
    });

    // ���� ������� ��� - �����������
    if (state.currentLocation == null) {
      add(const MapLocationRequested());
    }
  }

  /// ������ ����������
  Future<void> _onLocationRequested(
    MapLocationRequested event,
    Emitter<MapState> emit,
  ) async {
    _log('??? MapBloc: Location requested');
    
    // ������� ��������� LocationService
    if (_locationService.currentLocation != null) {
      emit(
        state.copyWith(
          currentLocation: _locationService.currentLocation,
          locationStatus: LocationStatus.loaded,
          clearError: true,
        ),
      );
      return;
    }
    
    emit(state.copyWith(locationStatus: LocationStatus.loading));
    
    // ���� LocationService �� ��������������� - ��������������
    if (!_locationService.isInitialized) {
      await _locationService.initialize();
      
      if (_locationService.currentLocation != null) {
        emit(
          state.copyWith(
            currentLocation: _locationService.currentLocation,
            locationStatus: LocationStatus.loaded,
            clearError: true,
          ),
        );
        return;
      }
    }
    
    // ������� �������� ����� LocationService
    final result = await _locationService.refreshLocation();

    result.fold(
      (failure) {
        LocationStatus status = LocationStatus.error;

        // Классификация типа ошибки
        final errorMessage = failure.message.toLowerCase();
        if (errorMessage.contains('разреш') ||
            errorMessage.contains('отказ') ||
            errorMessage.contains('permission') ||
            errorMessage.contains('denied')) {
          status = LocationStatus.denied;
        } else if (errorMessage.contains('отключ') ||
            errorMessage.contains('disabled')) {
          status = LocationStatus.disabled;
        }

        emit(
          state.copyWith(locationStatus: status, errorMessage: failure.message),
        );
      },
      (location) {
        emit(
          state.copyWith(
            currentLocation: location,
            locationStatus: LocationStatus.loaded,
            clearError: true,
          ),
        );
      },
    );
  }

  /// ������� �������� (�� �������� ���������)
  void _onLocationReceived(MapLocationReceived event, Emitter<MapState> emit) {
    emit(
      state.copyWith(
        currentLocation: event.location,
        locationStatus: LocationStatus.loaded,
        clearError: true,
      ),
    );
  }

  /// ����������� ������
  void _onCameraMoved(MapCameraMoved event, Emitter<MapState> emit) {
    emit(
      state.copyWith(
        cameraPosition: Location(
          latitude: event.latitude,
          longitude: event.longitude,
        ),
        zoom: event.zoom ?? state.zoom,
      ),
    );
  }

  /// ��������� ����
  void _onZoomChanged(MapZoomChanged event, Emitter<MapState> emit) {
    emit(state.copyWith(zoom: event.zoom));
  }

  /// ��� �� �����
  void _onTapped(MapTapped event, Emitter<MapState> emit) {
    // ������� long press location ���� ���
    emit(state.copyWith(clearLongPress: true));
  }

  /// ������ ��� �� �����
  void _onLongPressed(MapLongPressed event, Emitter<MapState> emit) {
    emit(state.copyWith(longPressLocation: event.location));
  }
  
  @override
  Future<void> close() {
    _locationSubscription?.cancel();
    _stateSubscription?.cancel();
    return super.close();
  }
}