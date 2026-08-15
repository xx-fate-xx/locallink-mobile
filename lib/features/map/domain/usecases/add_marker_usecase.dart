import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/location.dart';
import '../entities/map_marker.dart';
import '../repositories/map_repository.dart';

/// UseCase для добавления нового маркера
class AddMarkerUseCase implements UseCase<MapMarker, AddMarkerParams> {
  final MapRepository repository;

  AddMarkerUseCase(this.repository);

  @override
  Future<Either<Failure, MapMarker>> call(AddMarkerParams params) {
    final marker = MapMarker(
      id: 0, // ID будет присвоен сервером
      type: params.type,
      title: params.title,
      description: params.description,
      location: params.location,
      price: params.price,
      category: params.category,
      imageUrl: params.imageUrl,
      createdAt: DateTime.now(),
    );

    return repository.addMarker(marker);
  }
}

/// Параметры для AddMarkerUseCase
class AddMarkerParams extends Equatable {
  final MarkerType type;
  final String title;
  final String description;
  final Location location;
  final double? price;
  final String? category;
  final String? imageUrl;

  const AddMarkerParams({
    required this.type,
    required this.title,
    required this.description,
    required this.location,
    this.price,
    this.category,
    this.imageUrl,
  });

  @override
  List<Object?> get props => [
    type,
    title,
    description,
    location,
    price,
    category,
    imageUrl,
  ];
}
