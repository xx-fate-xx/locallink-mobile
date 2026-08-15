import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/deal.dart';
import '../entities/job.dart';
import '../entities/job_category.dart';
import '../entities/job_category_suggestion.dart';
import '../entities/job_interaction.dart';
import '../entities/job_type.dart';

abstract class JobsRepository {
  Future<Either<Failure, List<JobCategory>>> getJobCategoryTree();

  Future<Either<Failure, String>> getJobCategoriesVersion();

  Future<Either<Failure, List<JobCategory>>> getJobCategoryChildren({
    String? parentId,
  });

  Future<Either<Failure, List<JobCategory>>> getJobCategoryPath(String id);

  Future<Either<Failure, List<JobCategory>>> getJobLeafCategories(String id);

  Future<Either<Failure, List<Job>>> getJobs({
    String? categoryId,
    JobType? jobType,
    double? priceFrom,
    double? priceTo,
    bool onlyMine,
    int offset,
    String? sortBy,
  });

  Future<Either<Failure, Job>> getJobDetails(String id);

  Future<Either<Failure, Job>> postJob(Job job);

  Future<Either<Failure, Job>> updateJob(String jobId, Job job);

  Future<Either<Failure, List<Job>>> searchJobs({
    required String query,
    String? categoryId,
    JobType? jobType,
    bool onlyMine,
  });

  Future<Either<Failure, String?>> applyForJob({
    required String jobId,
    String? message,
    double? expectedPrice,
    String? interactionType,
    double? latitude,
    double? longitude,
  });

  Future<Either<Failure, List<JobInteraction>>> getJobInteractions(
    String jobId,
  );

  Future<Either<Failure, void>> replyToInteraction(
    String interactionId,
    String message,
    {String? parentReplyId,}
  );

  Future<Either<Failure, String?>> confirmInteraction(String interactionId);

  Future<Either<Failure, void>> rejectInteraction(String interactionId);

  Future<Either<Failure, List<JobCategorySuggestion>>> suggestCategories({
    required String title,
    required String detailedDescription,
    String? jobType,
    int maxCount,
  });

  Future<Either<Failure, List<String>>> suggestSkills({
    required String title,
    required String shortDescription,
    required String detailedDescription,
  });

  Future<Either<Failure, List<Job>>> getSimilarJobs(String id);

  Future<Either<Failure, Deal>> getJobDeal(String dealId);

  Future<Either<Failure, void>> startJobDeal(String dealId);

  Future<Either<Failure, void>> confirmJobDealCompletion(
    String dealId, {
    String? comment,
  });

  Future<Either<Failure, void>> cancelJobDeal(
    String dealId, {
    required String reason,
  });

  Future<Either<Failure, void>> openJobDealConflict(
    String dealId, {
    required String reason,
  });

  Future<Either<Failure, List<Map<String, dynamic>>>> getJobDealReviews(
    String dealId,
  );

  Future<Either<Failure, Map<String, dynamic>>> createJobDealReview(
    String dealId, {
    required int rating,
    String? body,
  });
}
