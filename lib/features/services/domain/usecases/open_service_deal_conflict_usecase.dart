import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class OpenServiceDealConflictParams {
  final String dealId;
  final String reason;

  const OpenServiceDealConflictParams({required this.dealId, required this.reason});
}

class OpenServiceDealConflictUseCase
    extends UseCase<void, OpenServiceDealConflictParams> {
  final ServicesRepository repository;

  OpenServiceDealConflictUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(OpenServiceDealConflictParams params) {
    return repository.openServiceDealConflict(params.dealId, reason: params.reason);
  }
}
