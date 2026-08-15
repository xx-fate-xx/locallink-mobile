import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/service.dart';
import '../../domain/entities/service_category.dart';
import '../../domain/repositories/services_repository.dart';
import '../datasources/services_local_datasource.dart';
import '../datasources/services_remote_datasource.dart';
import '../models/service_model.dart';

class ServicesRepositoryImpl implements ServicesRepository {
  final ServicesRemoteDataSource remote;
  final ServicesLocalDataSource local;
  final NetworkInfo networkInfo;

  ServicesRepositoryImpl({
    required this.remote,
    required this.local,
    required this.networkInfo,
  });

  @override
  Future<Either<Failure, List<ServiceCategory>>> getServiceCategories() async {
    try {
      final isConnected = await networkInfo.isConnected;
      if (!isConnected) {
        final cached = await local.getCachedCategories();
        if (cached.isNotEmpty) {
          return Right(cached.map<ServiceCategory>((item) => item).toList());
        }
      }

      final categories = await remote.getCategories();
      await local.cacheCategories(categories);
      return Right(categories.map<ServiceCategory>((item) => item).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<ServiceCategory>>> getServiceCategoryTree() async {
    try {
      final categories = await remote.getCategories(tree: true);
      return Right(categories.map<ServiceCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String>> getServiceCategoriesVersion() async {
    try {
      final version = await remote.getCategoriesVersion();
      return Right(version);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<ServiceCategory>>> getServiceCategoryChildren({
    String? parentId,
  }) async {
    try {
      final categories = await remote.getCategories(
        tree: false,
        parentId: parentId,
        includeParentFilter: true,
      );
      return Right(categories.map<ServiceCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<ServiceCategory>>> getServiceLeafCategories(
    String id,
  ) async {
    try {
      final categories = await remote.getLeafDescendants(id);
      return Right(categories.map<ServiceCategory>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Service>> getServiceDetails(String id) async {
    try {
      final service = await remote.getServiceDetails(id);
      return Right(service);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Service>>> getServices({
    String? categoryId,
    double? priceFrom,
    double? priceTo,
    bool onlyMine = false,
    int offset = 0,
    String? sortBy,
  }) async {
    try {
      final isConnected = await networkInfo.isConnected;
      if (!isConnected && offset == 0) {
        final cached = await local.getCachedServices();
        if (cached.isNotEmpty) {
          final filtered = _filterServices(cached, categoryId, onlyMine);
          return Right(filtered.map<Service>((item) => item).toList());
        }
      }

      final services = await remote.getServices(
        categoryId: categoryId,
        priceFrom: priceFrom,
        priceTo: priceTo,
        onlyMine: onlyMine,
        offset: offset,
        sortBy: sortBy,
      );
      if (offset == 0) await local.cacheServices(services);
      final normalizedServices = _normalizeMineFlag(services, onlyMine);
      return Right(normalizedServices);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Service>> postService(Service service) async {
    try {
      final model = ServiceModel(
        id: service.id,
        title: service.title,
        description: service.description,
        price: service.price,
        priceType: service.priceType,
        currency: service.currency,
        location: service.location,
        categoryId: service.categoryId,
        categoryName: service.categoryName,
        aiBadge: service.aiBadge,
        rating: service.rating,
        reviewsCount: service.reviewsCount,
        status: service.status,
        ownerName: service.ownerName,
        ownerAvatarUrl: service.ownerAvatarUrl,
        isMine: service.isMine,
        createdAt: service.createdAt,
        latitude: service.latitude,
        longitude: service.longitude,
        locationType: service.locationType,
        schedule: service.schedule,
        images: service.images,
        contactPhoneMode: service.contactPhoneMode,
        customPhone: service.customPhone,
      );
      final created = await remote.postService(model);
      return Right(created);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Service>> updateService(
    String serviceId,
    Service service,
  ) async {
    try {
      final model = ServiceModel(
        id: service.id,
        title: service.title,
        description: service.description,
        price: service.price,
        priceType: service.priceType,
        currency: service.currency,
        location: service.location,
        categoryId: service.categoryId,
        categoryName: service.categoryName,
        aiBadge: service.aiBadge,
        listingType: service.listingType,
        rating: service.rating,
        reviewsCount: service.reviewsCount,
        status: service.status,
        ownerName: service.ownerName,
        ownerAvatarUrl: service.ownerAvatarUrl,
        isMine: service.isMine,
        createdAt: service.createdAt,
        latitude: service.latitude,
        longitude: service.longitude,
        locationType: service.locationType,
        schedule: service.schedule,
        images: service.images,
        contactPhoneMode: service.contactPhoneMode,
        customPhone: service.customPhone,
      );
      final updated = await remote.updateService(serviceId, model);
      return Right(updated);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Service>>> searchServices({
    required String query,
    String? categoryId,
    bool onlyMine = false,
  }) async {
    try {
      final services = await remote.searchServices(
        query: query,
        categoryId: categoryId,
        onlyMine: onlyMine,
      );
      final normalizedServices = _normalizeMineFlag(services, onlyMine);
      return Right(normalizedServices);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Service>>> getSimilarServices(String id) async {
    try {
      final models = await remote.getSimilarServices(id);
      return Right(models.map<Service>((m) => m).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String?>> applyForService({
    required String serviceId,
    required String interactionType,
    String? message,
    double? expectedPrice,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final interactionId = await remote.applyForService(
        serviceId: serviceId,
        interactionType: interactionType,
        message: message,
        expectedPrice: expectedPrice,
        latitude: latitude,
        longitude: longitude,
      );
      return Right(interactionId);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getServiceInteractions(
    String serviceId,
  ) async {
    try {
      final items = await remote.getServiceInteractions(serviceId);
      return Right(items);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> replyToServiceInteraction({
    required String interactionId,
    required String message,
    String? parentReplyId,
  }) async {
    try {
      await remote.replyToInteraction(
        interactionId: interactionId,
        message: message,
        parentReplyId: parentReplyId,
      );
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String?>> acceptServiceInteraction(
    String interactionId,
  ) async {
    try {
      final dealId = await remote.acceptServiceInteraction(interactionId);
      return Right(dealId);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> declineServiceInteraction(
    String interactionId, {
    String? reason,
  }) async {
    try {
      await remote.declineServiceInteraction(interactionId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> startServiceDeal(String dealId) async {
    try {
      await remote.startServiceDeal(dealId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> confirmServiceDealCompletion(String dealId) async {
    try {
      await remote.confirmServiceDealCompletion(dealId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> cancelServiceDeal(
    String dealId, {
    required String reason,
  }) async {
    try {
      await remote.cancelServiceDeal(dealId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> openServiceDealConflict(
    String dealId, {
    required String reason,
  }) async {
    try {
      await remote.openServiceDealConflict(dealId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getServiceDealReviews(
    String dealId,
  ) async {
    try {
      return Right(await remote.getServiceDealReviews(dealId));
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> createServiceDealReview(
    String dealId, {
    required int rating,
    String? body,
  }) async {
    try {
      final result = await remote.createServiceDealReview(
        dealId,
        rating: rating,
        body: body,
      );
      return Right(result);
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
      final errors = data['errors'];
      if (errors is Map) {
        for (final entry in errors.entries) {
          final value = entry.value;
          if (value is List && value.isNotEmpty) {
            final first = value.first;
            if (first is String && first.trim().isNotEmpty) {
              final normalized = first.toLowerCase();
              if (normalized.contains('failed to upload') &&
                  entry.key.toString().startsWith('images.')) {
                return 'One of the images failed to upload. Use JPG, JPEG, PNG, WEBP up to 5 MB.';
              }
              return first;
            }
          }
        }
      }

      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        final normalized = message.toLowerCase();
        if (normalized.contains('failed to upload') &&
            normalized.contains('images.')) {
          return 'One of the images failed to upload. Use JPG, JPEG, PNG, WEBP up to 5 MB.';
        }
        return message;
      }
    }

    return error.message ?? 'Ошибка запроса';
  }

  List<ServiceModel> _filterServices(
    List<ServiceModel> services,
    String? categoryId,
    bool onlyMine,
  ) {
    final categoryScoped = services.where((service) {
      final matchesCategory =
          categoryId == null ||
          categoryId.isEmpty ||
          service.categoryId == categoryId;
      return matchesCategory;
    }).toList();

    if (!onlyMine) {
      return categoryScoped;
    }

    final onlyMineItems = categoryScoped
        .where((service) => service.isMine)
        .toList();
    if (onlyMineItems.isNotEmpty) {
      return onlyMineItems;
    }

    return categoryScoped;
  }

  List<Service> _normalizeMineFlag(List<ServiceModel> services, bool onlyMine) {
    if (!onlyMine) {
      return services.map<Service>((item) => item).toList();
    }

    return services
        .map<Service>(
          (item) => item.isMine ? item : item.copyWith(isMine: true),
        )
        .toList(growable: false);
  }
}
