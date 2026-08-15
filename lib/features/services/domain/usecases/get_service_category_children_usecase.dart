import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service_category.dart';
import '../repositories/services_repository.dart';

class GetServiceCategoryChildrenParams {
  final String? parentId;
  const GetServiceCategoryChildrenParams({this.parentId});
}

class GetServiceCategoryChildrenUseCase
    extends UseCase<List<ServiceCategory>, GetServiceCategoryChildrenParams> {
  final ServicesRepository repository;

  GetServiceCategoryChildrenUseCase(this.repository);

  @override
  Future<Either<Failure, List<ServiceCategory>>> call(
    GetServiceCategoryChildrenParams params,
  ) {
    return repository.getServiceCategoryChildren(parentId: params.parentId);
  }
}
