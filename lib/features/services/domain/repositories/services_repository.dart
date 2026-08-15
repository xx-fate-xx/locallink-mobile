import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/service.dart';
import '../entities/service_category.dart';

abstract class ServicesRepository {
  Future<Either<Failure, List<ServiceCategory>>> getServiceCategories();

  Future<Either<Failure, List<ServiceCategory>>> getServiceCategoryTree();

  Future<Either<Failure, String>> getServiceCategoriesVersion();

  Future<Either<Failure, List<ServiceCategory>>> getServiceCategoryChildren({
    String? parentId,
  });

  Future<Either<Failure, List<ServiceCategory>>> getServiceLeafCategories(
    String id,
  );

  Future<Either<Failure, List<Service>>> getServices({
    String? categoryId,
    double? priceFrom,
    double? priceTo,
    bool onlyMine,
    int offset,
    String? sortBy,
  });

  Future<Either<Failure, Service>> getServiceDetails(String id);

  Future<Either<Failure, Service>> postService(Service service);

  Future<Either<Failure, Service>> updateService(String serviceId, Service service);

  Future<Either<Failure, List<Service>>> searchServices({
    required String query,
    String? categoryId,
    bool onlyMine,
  });

  Future<Either<Failure, List<Service>>> getSimilarServices(String id);

  Future<Either<Failure, String?>> applyForService({
    required String serviceId,
    required String interactionType,
    String? message,
    double? expectedPrice,
    double? latitude,
    double? longitude,
  });

  Future<Either<Failure, List<Map<String, dynamic>>>> getServiceInteractions(
    String serviceId,
  );

  Future<Either<Failure, void>> replyToServiceInteraction({
    required String interactionId,
    required String message,
    String? parentReplyId,
  });

  Future<Either<Failure, String?>> acceptServiceInteraction(
    String interactionId,
  );

  Future<Either<Failure, void>> declineServiceInteraction(
    String interactionId, {
    String? reason,
  });

  Future<Either<Failure, void>> startServiceDeal(String dealId);

  Future<Either<Failure, void>> confirmServiceDealCompletion(String dealId);

  Future<Either<Failure, void>> cancelServiceDeal(
    String dealId, {
    required String reason,
  });

  Future<Either<Failure, void>> openServiceDealConflict(
    String dealId, {
    required String reason,
  });

  Future<Either<Failure, List<Map<String, dynamic>>>> getServiceDealReviews(
    String dealId,
  );

  Future<Either<Failure, Map<String, dynamic>>> createServiceDealReview(
    String dealId, {
    required int rating,
    String? body,
  });
}
