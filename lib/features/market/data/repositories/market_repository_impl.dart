import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/listing_type.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/market_repository.dart';
import '../datasources/market_local_datasource.dart';
import '../datasources/market_remote_datasource.dart';
import '../models/product_model.dart';

class MarketRepositoryImpl implements MarketRepository {
  final MarketRemoteDataSource remote;
  final MarketLocalDataSource local;
  final NetworkInfo networkInfo;

  MarketRepositoryImpl({
    required this.remote,
    required this.local,
    required this.networkInfo,
  });

  @override
  Future<Either<Failure, List<Category>>> getCategories() async {
    try {
      final isConnected = await networkInfo.isConnected;
      if (!isConnected) {
        final cached = await local.getCachedCategories();
        if (cached.isNotEmpty) {
          final items = cached.map<Category>((category) => category).toList();
          return Right(items);
        }
      }

      final categories = await remote.getCategories();
      await local.cacheCategories(categories);
      final items = categories.map<Category>((category) => category).toList();
      return Right(items);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Category>>> getMarketCategoryTree() async {
    try {
      final categories = await remote.getCategories(tree: true);
      return Right(categories.map<Category>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String>> getMarketCategoriesVersion() async {
    try {
      final version = await remote.getCategoriesVersion();
      return Right(version);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Category>>> getMarketCategoryChildren({
    String? parentId,
  }) async {
    try {
      final categories = await remote.getCategories(
        tree: false,
        parentId: parentId,
        includeParentFilter: true,
      );
      return Right(categories.map<Category>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Category>>> getMarketLeafCategories(
    String id,
  ) async {
    try {
      final categories = await remote.getLeafDescendants(id);
      return Right(categories.map<Category>((c) => c).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts({
    String? categoryId,
    ListingType? listingType,
    double? priceFrom,
    double? priceTo,
    bool onlyMine = false,
    int offset = 0,
    String? sortBy,
  }) async {
    try {
      final isConnected = await networkInfo.isConnected;
      if (!isConnected && offset == 0) {
        final cached = await local.getCachedProducts();
        if (cached.isNotEmpty) {
          final filtered = _filterProducts(
            cached,
            categoryId,
            listingType,
            onlyMine,
          );
          final items = filtered.map<Product>((product) => product).toList();
          return Right(items);
        }
      }

      final products = await remote.getProducts(
        categoryId: categoryId,
        listingType: listingType,
        priceFrom: priceFrom,
        priceTo: priceTo,
        onlyMine: onlyMine,
        offset: offset,
        sortBy: sortBy,
      );
      if (offset == 0) await local.cacheProducts(products);
      final items = products.map<Product>((product) => product).toList();
      return Right(items);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Product>> getProductDetails(String id) async {
    try {
      final product = await remote.getProductDetails(id);
      return Right(product);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Product>> postListing(
    Product product, {
    List<String> imagePaths = const [],
  }) async {
    try {
      final model = ProductModel(
        id: product.id,
        title: product.title,
        description: product.description,
        price: product.price,
        currency: product.currency,
        unit: product.unit,
        availableQuantity: product.availableQuantity,
        location: product.location,
        latitude: product.latitude,
        longitude: product.longitude,
        locationType: product.locationType,
        createdAt: product.createdAt,
        rating: product.rating,
        reviewsCount: product.reviewsCount,
        status: product.status,
        ownerId: product.ownerId,
        ownerName: product.ownerName,
        ownerAvatarUrl: product.ownerAvatarUrl,
        listingType: product.listingType,
        categoryId: product.categoryId,
        categoryName: product.categoryName,
        images: product.images,
        isMine: product.isMine,
        isRequest: product.isRequest,
        aiBadge: product.aiBadge,
        contactPhoneMode: product.contactPhoneMode,
        customPhone: product.customPhone,
      );
      final created = await remote.postListing(model, imagePaths: imagePaths);
      return Right(created);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Product>>> searchProducts({
    required String query,
    String? categoryId,
    ListingType? listingType,
    bool onlyMine = false,
  }) async {
    try {
      final results = await remote.searchProducts(
        query: query,
        categoryId: categoryId,
        listingType: listingType,
        onlyMine: onlyMine,
      );
      final items = results.map<Product>((product) => product).toList();
      return Right(items);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Product>>> getSimilarProducts(String id) async {
    try {
      final models = await remote.getSimilarProducts(id);
      return Right(models.map<Product>((m) => m).toList());
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, String?>> applyForProduct({
    required String productId,
    required String interactionType,
    String? message,
    double? expectedPrice,
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final interactionId = await remote.applyForProduct(
        productId: productId,
        interactionType: interactionType,
        message: message,
        expectedPrice: expectedPrice,
        requestedQuantity: requestedQuantity,
        priceIsPerUnit: priceIsPerUnit,
        latitude: latitude,
        longitude: longitude,
      );
      return Right(interactionId);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getProductInteractions(
    String productId,
  ) async {
    try {
      final items = await remote.getProductInteractions(productId);
      return Right(items);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> replyToProductInteraction({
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
  Future<Either<Failure, String?>> confirmProductInteraction(
    String interactionId,
  ) async {
    try {
      final dealId = await remote.confirmInteraction(interactionId);
      return Right(dealId);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> rejectProductInteraction(
    String interactionId, {
    String? reason,
  }) async {
    try {
      await remote.rejectInteraction(interactionId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> startMarketDeal(String dealId) async {
    try {
      await remote.startMarketDeal(dealId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> confirmMarketDealCompletion(String dealId) async {
    try {
      await remote.confirmMarketDealCompletion(dealId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> cancelMarketDeal(
    String dealId, {
    required String reason,
  }) async {
    try {
      await remote.cancelMarketDeal(dealId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> openMarketDealConflict(
    String dealId, {
    required String reason,
  }) async {
    try {
      await remote.openMarketDealConflict(dealId, reason: reason);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getMarketDealReviews(
    String dealId,
  ) async {
    try {
      return Right(await remote.getMarketDealReviews(dealId));
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> createMarketDealReview(
    String dealId, {
    required int rating,
    String? body,
  }) async {
    try {
      final result = await remote.createMarketDealReview(
        dealId,
        rating: rating,
        body: body,
      );
      return Right(result);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> proposeMarketDealQuantity(
    String dealId, {
    required int quantity,
  }) async {
    try {
      await remote.proposeMarketDealQuantity(dealId, quantity: quantity);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> confirmMarketDealQuantityProposal(
    String dealId,
  ) async {
    try {
      await remote.confirmMarketDealQuantityProposal(dealId);
      return const Right(null);
    } catch (error) {
      return Left(_mapFailure(error));
    }
  }

  @override
  Future<Either<Failure, void>> rejectMarketDealQuantityProposal(
    String dealId,
  ) async {
    try {
      await remote.rejectMarketDealQuantityProposal(dealId);
      return const Right(null);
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

  List<ProductModel> _filterProducts(
    List<ProductModel> products,
    String? categoryId,
    ListingType? listingType,
    bool onlyMine,
  ) {
    return products.where((product) {
      final matchesCategory =
          categoryId == null || product.categoryId == categoryId;
      final matchesListing =
          listingType == null || product.listingType == listingType;
      final matchesMine = !onlyMine || product.isMine;
      return matchesCategory && matchesListing && matchesMine;
    }).toList();
  }
}
