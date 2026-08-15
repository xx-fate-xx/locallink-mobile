import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/category.dart';
import '../repositories/market_repository.dart';

class GetMarketCategoryChildrenParams {
  final String? parentId;
  const GetMarketCategoryChildrenParams({this.parentId});
}

class GetMarketCategoryChildrenUseCase
    extends UseCase<List<Category>, GetMarketCategoryChildrenParams> {
  final MarketRepository repository;

  GetMarketCategoryChildrenUseCase(this.repository);

  @override
  Future<Either<Failure, List<Category>>> call(
    GetMarketCategoryChildrenParams params,
  ) {
    return repository.getMarketCategoryChildren(parentId: params.parentId);
  }
}
