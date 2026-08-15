import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/location.dart';
import '../repositories/map_repository.dart';

/// UseCase для получения и обновления текущей локации
class UpdateLocationUseCase implements UseCase<Location, NoParams> {
  final MapRepository repository;

  UpdateLocationUseCase(this.repository);

  @override
  Future<Either<Failure, Location>> call(NoParams params) async {
    // Получаем текущую локацию
    final result = await repository.getCurrentLocation();

    // Если успешно - сохраняем как последнюю известную
    result.fold(
      (failure) => null,
      (location) => repository.saveLastLocation(location),
    );

    return result;
  }
}

/// UseCase для получения последней сохранённой локации
class GetLastLocationUseCase implements UseCase<Location?, NoParams> {
  final MapRepository repository;

  GetLastLocationUseCase(this.repository);

  @override
  Future<Either<Failure, Location?>> call(NoParams params) {
    return repository.getLastLocation();
  }
}
