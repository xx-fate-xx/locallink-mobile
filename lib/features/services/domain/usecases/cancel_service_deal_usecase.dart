import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class CancelServiceDealParams {
  final String dealId;
  final String reason;

  const CancelServiceDealParams({required this.dealId, required this.reason});
}

class CancelServiceDealUseCase extends UseCase<void, CancelServiceDealParams> {
  final ServicesRepository repository;

  CancelServiceDealUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(CancelServiceDealParams params) {
    return repository.cancelServiceDeal(params.dealId, reason: params.reason);
  }
}
