import 'package:equatable/equatable.dart';
import '../../domain/entities/location.dart';

/// Статус загрузки локации
enum LocationStatus { initial, loading, loaded, denied, disabled, error }

/// Состояние карты (камера, локация)
class MapState extends Equatable {
  /// Текущая позиция пользователя
  final Location? currentLocation;

  /// Статус загрузки локации
  final LocationStatus locationStatus;

  /// Позиция камеры
  final Location cameraPosition;

  /// Текущий зум
  final double zoom;

  /// Сообщение об ошибке
  final String? errorMessage;

  /// Точка долгого нажатия (для добавления маркера)
  final Location? longPressLocation;

  /// Дефолтные значения
  static const Location defaultPosition = Location(
    latitude: 41.2995,
    longitude: 69.2401,
  );
  static const double defaultZoom = 12.0;

  const MapState({
    this.currentLocation,
    this.locationStatus = LocationStatus.initial,
    this.cameraPosition = defaultPosition,
    this.zoom = defaultZoom,
    this.errorMessage,
    this.longPressLocation,
  });

  /// Начальное состояние
  factory MapState.initial() => const MapState();

  /// Есть ли текущая позиция
  bool get hasLocation => currentLocation != null;

  /// Загружается ли локация
  bool get isLoadingLocation => locationStatus == LocationStatus.loading;

  /// Копирование с изменениями
  MapState copyWith({
    Location? currentLocation,
    LocationStatus? locationStatus,
    Location? cameraPosition,
    double? zoom,
    String? errorMessage,
    Location? longPressLocation,
    bool clearError = false,
    bool clearLongPress = false,
  }) {
    return MapState(
      currentLocation: currentLocation ?? this.currentLocation,
      locationStatus: locationStatus ?? this.locationStatus,
      cameraPosition: cameraPosition ?? this.cameraPosition,
      zoom: zoom ?? this.zoom,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      longPressLocation: clearLongPress
          ? null
          : (longPressLocation ?? this.longPressLocation),
    );
  }

  @override
  List<Object?> get props => [
    currentLocation,
    locationStatus,
    cameraPosition,
    zoom,
    errorMessage,
    longPressLocation,
  ];
}
