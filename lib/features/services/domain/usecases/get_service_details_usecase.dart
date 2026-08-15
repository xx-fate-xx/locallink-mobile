import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service.dart';
import '../repositories/services_repository.dart';

class GetServiceDetailsUseCase extends UseCase<Service, String> {
  final ServicesRepository repository;

  GetServiceDetailsUseCase(this.repository);

  @override
  Future<Either<Failure, Service>> call(String params) {
    return repository.getServiceDetails(params);
  }
}
