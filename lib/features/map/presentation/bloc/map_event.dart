import 'package:equatable/equatable.dart';
import '../../domain/entities/location.dart';

/// События карты
abstract class MapEvent extends Equatable {
  const MapEvent();

  @override
  List<Object?> get props => [];
}

/// Инициализация карты
class MapInitialized extends MapEvent {
  const MapInitialized();
}

/// Запрос текущей геолокации
class MapLocationRequested extends MapEvent {
  const MapLocationRequested();
}

/// Геолокация успешно получена
class MapLocationReceived extends MapEvent {
  final Location location;

  const MapLocationReceived(this.location);

  @override
  List<Object?> get props => [location];
}

/// Перемещение камеры к точке
class MapCameraMoved extends MapEvent {
  final double latitude;
  final double longitude;
  final double? zoom;

  const MapCameraMoved({
    required this.latitude,
    required this.longitude,
    this.zoom,
  });

  @override
  List<Object?> get props => [latitude, longitude, zoom];
}

/// Изменение зума карты
class MapZoomChanged extends MapEvent {
  final double zoom;

  const MapZoomChanged(this.zoom);

  @override
  List<Object?> get props => [zoom];
}

/// Тап по карте
class MapTapped extends MapEvent {
  final Location location;

  const MapTapped(this.location);

  @override
  List<Object?> get props => [location];
}

/// Долгий тап по карте (для добавления маркера)
class MapLongPressed extends MapEvent {
  final Location location;

  const MapLongPressed(this.location);

  @override
  List<Object?> get props => [location];
}
