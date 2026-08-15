import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/service.dart';
import '../repositories/services_repository.dart';

class SearchServicesUseCase
    extends UseCase<List<Service>, SearchServicesParams> {
  final ServicesRepository repository;

  SearchServicesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Service>>> call(SearchServicesParams params) {
    return repository.searchServices(
      query: params.query,
      categoryId: params.categoryId,
      onlyMine: params.onlyMine,
    );
  }
}

class SearchServicesParams {
  final String query;
  final String? categoryId;
  final bool onlyMine;

  const SearchServicesParams({
    required this.query,
    this.categoryId,
    this.onlyMine = false,
  });
}
