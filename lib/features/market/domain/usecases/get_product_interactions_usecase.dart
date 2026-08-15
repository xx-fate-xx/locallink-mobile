import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class GetProductInteractionsUseCase
    extends UseCase<List<Map<String, dynamic>>, String> {
  final MarketRepository repository;

  GetProductInteractionsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> call(String params) {
    return repository.getProductInteractions(params);
  }
}
