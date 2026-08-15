import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/map_marker.dart';
import '../repositories/map_repository.dart';

/// UseCase для получения маркеров по типу
class GetMapMarkersUseCase
    implements UseCase<List<MapMarker>, GetMapMarkersParams> {
  final MapRepository repository;

  GetMapMarkersUseCase(this.repository);

  @override
  Future<Either<Failure, List<MapMarker>>> call(GetMapMarkersParams params) {
    return repository.getMarkersByType(params.type);
  }
}

/// Параметры для GetMapMarkersUseCase
class GetMapMarkersParams extends Equatable {
  final MarkerType type;

  const GetMapMarkersParams({required this.type});

  @override
  List<Object?> get props => [type];
}
