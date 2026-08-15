import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/job_category_suggestion.dart';
import '../repositories/jobs_repository.dart';

class SuggestJobCategoriesParams {
  final String title;
  final String detailedDescription;
  final String? jobType;
  final int maxCount;

  const SuggestJobCategoriesParams({
    required this.title,
    required this.detailedDescription,
    this.jobType,
    this.maxCount = 3,
  });
}

class SuggestJobCategoriesUseCase
    extends UseCase<List<JobCategorySuggestion>, SuggestJobCategoriesParams> {
  final JobsRepository repository;

  SuggestJobCategoriesUseCase(this.repository);

  @override
  Future<Either<Failure, List<JobCategorySuggestion>>> call(
    SuggestJobCategoriesParams params,
  ) {
    return repository.suggestCategories(
      title: params.title,
      detailedDescription: params.detailedDescription,
      jobType: params.jobType,
      maxCount: params.maxCount,
    );
  }
}
