import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service.dart';
import '../repositories/services_repository.dart';

class GetSimilarServicesUseCase extends UseCase<List<Service>, String> {
  final ServicesRepository repository;

  GetSimilarServicesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Service>>> call(String params) {
    return repository.getSimilarServices(params);
  }
}
