import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service_category.dart';
import '../repositories/services_repository.dart';

class GetServiceCategoryTreeUseCase
    extends UseCase<List<ServiceCategory>, NoParams> {
  final ServicesRepository repository;

  GetServiceCategoryTreeUseCase(this.repository);

  @override
  Future<Either<Failure, List<ServiceCategory>>> call(NoParams params) {
    return repository.getServiceCategoryTree();
  }
}
