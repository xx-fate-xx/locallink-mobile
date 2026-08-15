import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class GetServiceCategoriesVersionUseCase extends UseCase<String, NoParams> {
  final ServicesRepository repository;

  GetServiceCategoriesVersionUseCase(this.repository);

  @override
  Future<Either<Failure, String>> call(NoParams params) {
    return repository.getServiceCategoriesVersion();
  }
}
