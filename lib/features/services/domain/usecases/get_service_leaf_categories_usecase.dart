import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service_category.dart';
import '../repositories/services_repository.dart';

class GetServiceLeafCategoriesUseCase
    extends UseCase<List<ServiceCategory>, String> {
  final ServicesRepository repository;

  GetServiceLeafCategoriesUseCase(this.repository);

  @override
  Future<Either<Failure, List<ServiceCategory>>> call(String params) {
    return repository.getServiceLeafCategories(params);
  }
}
