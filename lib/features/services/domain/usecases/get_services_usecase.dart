import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service.dart';
import '../repositories/services_repository.dart';

class GetServicesUseCase extends UseCase<List<Service>, GetServicesParams> {
  final ServicesRepository repository;

  GetServicesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Service>>> call(GetServicesParams params) {
    return repository.getServices(
      categoryId: params.categoryId,
      priceFrom: params.priceFrom,
      priceTo: params.priceTo,
      onlyMine: params.onlyMine,
      offset: params.offset,
      sortBy: params.sortBy,
    );
  }
}

class GetServicesParams {
  final String? categoryId;
  final double? priceFrom;
  final double? priceTo;
  final bool onlyMine;
  final int offset;
  final String? sortBy;

  const GetServicesParams({this.categoryId, this.priceFrom, this.priceTo, this.onlyMine = false, this.offset = 0, this.sortBy});
}
