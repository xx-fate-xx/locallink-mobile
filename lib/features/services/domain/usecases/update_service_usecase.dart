import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service.dart';
import '../repositories/services_repository.dart';

class UpdateServiceUseCase extends UseCase<Service, UpdateServiceParams> {
  final ServicesRepository repository;

  UpdateServiceUseCase(this.repository);

  @override
  Future<Either<Failure, Service>> call(UpdateServiceParams params) {
    return repository.updateService(params.serviceId, params.service);
  }
}

class UpdateServiceParams {
  final String serviceId;
  final Service service;

  const UpdateServiceParams({required this.serviceId, required this.service});
}
