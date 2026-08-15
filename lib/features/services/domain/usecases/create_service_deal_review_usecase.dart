import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/services_repository.dart';

class CreateServiceDealReviewParams {
  final String dealId;
  final int rating;
  final String? body;

  const CreateServiceDealReviewParams({
    required this.dealId,
    required this.rating,
    this.body,
  });
}

class CreateServiceDealReviewUseCase
    extends UseCase<Map<String, dynamic>, CreateServiceDealReviewParams> {
  final ServicesRepository repository;

  CreateServiceDealReviewUseCase(this.repository);

  @override
  Future<Either<Failure, Map<String, dynamic>>> call(
    CreateServiceDealReviewParams params,
  ) {
    return repository.createServiceDealReview(
      params.dealId,
      rating: params.rating,
      body: params.body,
    );
  }
}
