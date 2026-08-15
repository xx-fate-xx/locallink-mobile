import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class CreateJobDealReviewParams {
  final String dealId;
  final int rating;
  final String? body;

  const CreateJobDealReviewParams({
    required this.dealId,
    required this.rating,
    this.body,
  });
}

class CreateJobDealReviewUseCase
    extends UseCase<Map<String, dynamic>, CreateJobDealReviewParams> {
  final JobsRepository repository;

  CreateJobDealReviewUseCase(this.repository);

  @override
  Future<Either<Failure, Map<String, dynamic>>> call(
    CreateJobDealReviewParams params,
  ) {
    return repository.createJobDealReview(
      params.dealId,
      rating: params.rating,
      body: params.body,
    );
  }
}
