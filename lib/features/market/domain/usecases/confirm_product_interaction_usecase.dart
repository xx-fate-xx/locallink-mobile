import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class ConfirmProductInteractionUseCase extends UseCase<String?, String> {
  final MarketRepository repository;

  ConfirmProductInteractionUseCase(this.repository);

  @override
  Future<Either<Failure, String?>> call(String params) {
    return repository.confirmProductInteraction(params);
  }
}
