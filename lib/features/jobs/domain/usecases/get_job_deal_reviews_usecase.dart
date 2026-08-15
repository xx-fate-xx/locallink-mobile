import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/jobs_repository.dart';

class GetJobDealReviewsUseCase
    extends UseCase<List<Map<String, dynamic>>, String> {
  final JobsRepository repository;

  GetJobDealReviewsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> call(String params) {
    return repository.getJobDealReviews(params);
  }
}
