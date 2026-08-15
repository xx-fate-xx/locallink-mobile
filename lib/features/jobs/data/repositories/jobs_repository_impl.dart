import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/deal.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_category.dart';
import '../../domain/entities/job_category_suggestion.dart';
import '../../domain/entities/job_interaction.dart';
import '../../domain/entities/job_type.dart';
import '../../domain/repositories/jobs_repository.dart';
import '../datasources/jobs_remote_datasource.dart';
import '../models/job_application_model.dart';
import '../models/job_model.dart';

class JobsRepositoryImpl implements JobsRepository {
  final JobsRemoteDataSource remote;

  JobsRepositoryImpl({required this.remote});

  @override
  Future<Either<Failure, List<JobCategory>>> getJobCategoryTree() async {
    try {
      final categories = await remote.getCategories(tree: true);
      return Right(categories.map<JobCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String>> getJobCategoriesVersion() async {
    try {
      final version = await remote.getCategoriesVersion();
      return Right(version);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<JobCategory>>> getJobCategoryChildren({
    String? parentId,
  }) async {
    try {
      final categories = await remote.getCategories(
        parentId: parentId,
        includeParentFilter: true,
      );
      return Right(categories.map<JobCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<JobCategory>>> getJobCategoryPath(
    String id,
  ) async {
    try {
      final categories = await remote.getCategoryPathById(id);
      return Right(categories.map<JobCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<JobCategory>>> getJobLeafCategories(
    String id,
  ) async {
    try {
      final categories = await remote.getLeafDescendants(id);
      return Right(categories.map<JobCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String?>> applyForJob({
    required String jobId,
    String? message,
    double? expectedPrice,
    String? interactionType,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final applied = await remote.applyForJob(
        JobApplicationModel(
          jobId: jobId,
          message: message,
          expectedPrice: expectedPrice,
          interactionType: interactionType,
          latitude: latitude,
          longitude: longitude,
        ),
      );
      return Right(applied);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<JobInteraction>>> getJobInteractions(
    String jobId,
  ) async {
    try {
      final interactions = await remote.getJobInteractions(jobId);
      return Right(interactions.map<JobInteraction>((item) => item).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Job>> getJobDetails(String id) async {
    try {
      final job = await remote.getJobDetails(id);
      return Right(job);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Job>>> getJobs({
    String? categoryId,
    JobType? jobType,
    double? priceFrom,
    double? priceTo,
    bool onlyMine = false,
    int offset = 0,
    String? sortBy,
  }) async {
    try {
      final jobs = await remote.getJobs(
        categoryId: categoryId,
        jobType: jobType,
        priceFrom: priceFrom,
        priceTo: priceTo,
        onlyMine: onlyMine,
        offset: offset,
        sortBy: sortBy,
      );
      return Right(jobs.map<Job>((item) => item).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Job>> postJob(Job job) async {
    try {
      final model = JobModel(
        id: job.id,
        title: job.title,
        shortDescription: job.shortDescription,
        description: job.description,
        price: job.price,
        currency: job.currency,
        paymentType: job.paymentType,
        location: job.location,
        latitude: job.latitude,
        longitude: job.longitude,
        locationType: job.locationType,
        categoryId: job.categoryId,
        categoryName: job.categoryName,
        aiBadgeLabel: job.aiBadgeLabel,
        jobType: job.jobType,
        workersNeeded: job.workersNeeded,
        skills: job.skills,
        images: job.images,
        status: job.status,
        ownerName: job.ownerName,
        ownerAvatarUrl: job.ownerAvatarUrl,
        isMine: job.isMine,
        createdAt: job.createdAt,
        contactPhoneMode: job.contactPhoneMode,
        customPhone: job.customPhone,
      );
      final created = await remote.postJob(model, imagePaths: job.images.map((img) => img.url).toList());
      return Right(created);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Job>> updateJob(String jobId, Job job) async {
    try {
      final model = JobModel(
        id: job.id,
        title: job.title,
        shortDescription: job.shortDescription,
        description: job.description,
        price: job.price,
        currency: job.currency,
        paymentType: job.paymentType,
        location: job.location,
        latitude: job.latitude,
        longitude: job.longitude,
        locationType: job.locationType,
        categoryId: job.categoryId,
        categoryName: job.categoryName,
        aiBadgeLabel: job.aiBadgeLabel,
        jobType: job.jobType,
        workersNeeded: job.workersNeeded,
        skills: job.skills,
        images: job.images,
        status: job.status,
        ownerName: job.ownerName,
        ownerAvatarUrl: job.ownerAvatarUrl,
        isMine: job.isMine,
        createdAt: job.createdAt,
        contactPhoneMode: job.contactPhoneMode,
        customPhone: job.customPhone,
      );
      final updated = await remote.updateJob(jobId, model, imagePaths: job.images.map((img) => img.url).toList());
      return Right(updated);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Job>>> searchJobs({
    required String query,
    String? categoryId,
    JobType? jobType,
    bool onlyMine = false,
  }) async {
    try {
      final jobs = await remote.searchJobs(
        query: query,
        categoryId: categoryId,
        jobType: jobType,
        onlyMine: onlyMine,
      );
      return Right(jobs.map<Job>((item) => item).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> replyToInteraction(
    String interactionId,
    String message,
    {String? parentReplyId,}
  ) async {
    try {
      await remote.replyToInteraction(
        interactionId,
        message,
        parentReplyId: parentReplyId,
      );
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String?>> confirmInteraction(String interactionId) async {
    try {
      final dealId = await remote.confirmInteraction(interactionId);
      return Right(dealId);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> rejectInteraction(String interactionId) async {
    try {
      await remote.rejectInteraction(interactionId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<JobCategorySuggestion>>> suggestCategories({
    required String title,
    required String detailedDescription,
    String? jobType,
    int maxCount = 3,
  }) async {
    try {
      final models = await remote.suggestCategories(
        title: title,
        detailedDescription: detailedDescription,
        jobType: jobType,
        maxCount: maxCount,
      );
      return Right(
        models
            .map(
              (m) => JobCategorySuggestion(
                categoryId: m.categoryId,
                name: m.name,
                score: m.score,
                reason: m.reason,
              ),
            )
            .toList(),
      );
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<String>>> suggestSkills({
    required String title,
    required String shortDescription,
    required String detailedDescription,
  }) async {
    try {
      final skills = await remote.suggestSkills(
        title: title,
        shortDescription: shortDescription,
        detailedDescription: detailedDescription,
      );
      return Right(skills);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Job>>> getSimilarJobs(String id) async {
    try {
      final models = await remote.getSimilarJobs(id);
      return Right(models.map<Job>((m) => m).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Deal>> getJobDeal(
    String dealId,
  ) async {
    try {
      final data = await remote.getJobDeal(dealId);
      final deal = Deal(
        id: (data['id'] ?? '').toString(),
        status: (data['status'] ?? '').toString(),
        customerUserId: (data['customerUserId'] ?? '').toString(),
        contractorUserId: (data['contractorUserId'] ?? '').toString(),
      );
      return Right(deal);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> startJobDeal(String dealId) async {
    try {
      await remote.startJobDeal(dealId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> confirmJobDealCompletion(
    String dealId, {
    String? comment,
  }) async {
    try {
      await remote.confirmJobDealCompletion(dealId, comment: comment);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> cancelJobDeal(
    String dealId, {
    required String reason,
  }) async {
    try {
      await remote.cancelJobDeal(dealId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> openJobDealConflict(
    String dealId, {
    required String reason,
  }) async {
    try {
      await remote.openJobDealConflict(dealId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getJobDealReviews(
    String dealId,
  ) async {
    try {
      return Right(await remote.getJobDealReviews(dealId));
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> createJobDealReview(
    String dealId, {
    required int rating,
    String? body,
  }) async {
    try {
      return Right(
        await remote.createJobDealReview(dealId, rating: rating, body: body),
      );
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  Failure _mapFailure(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionError:
          return const NetworkFailure(
            'Нет соединения с API. Проверьте базовый URL и доступность сервера.',
          );
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return const TimeoutFailure();
        case DioExceptionType.badResponse:
          final statusCode = error.response?.statusCode;
          final message = _extractMessage(error);
          if (statusCode == 401) {
            return UnauthorizedFailure(message);
          }
          if (statusCode == 403) {
            return ForbiddenFailure(message);
          }
          if (statusCode == 404) {
            return NotFoundFailure(message);
          }
          if (statusCode != null && statusCode >= 500) {
            return ServerFailure(message);
          }
          return ApiFailure(message, statusCode: statusCode);
        case DioExceptionType.unknown:
          if ((error.error?.toString() ?? '').contains('SocketException')) {
            return const NetworkFailure(
              'Сервер недоступен. Проверьте API_BASE_URL и запущен ли backend.',
            );
          }
          return UnknownFailure(error.message ?? 'Неизвестная ошибка сети');
        case DioExceptionType.cancel:
        case DioExceptionType.badCertificate:
          return UnknownFailure(error.message ?? 'Ошибка запроса');
      }
    }

    return UnknownFailure(error.toString());
  }

  String _extractMessage(DioException error) {
    var data = error.response?.data;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {}
    }
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }

    return error.message ?? 'Ошибка запроса';
  }
}
