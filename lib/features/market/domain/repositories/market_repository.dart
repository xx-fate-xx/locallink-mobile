import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/category.dart';
import '../entities/listing_type.dart';
import '../entities/product.dart';

abstract class MarketRepository {
  Future<Either<Failure, List<Category>>> getCategories();

  Future<Either<Failure, List<Category>>> getMarketCategoryTree();

  Future<Either<Failure, String>> getMarketCategoriesVersion();

  Future<Either<Failure, List<Category>>> getMarketCategoryChildren({
    String? parentId,
  });

  Future<Either<Failure, List<Category>>> getMarketLeafCategories(String id);

  Future<Either<Failure, List<Product>>> getProducts({
    String? categoryId,
    ListingType? listingType,
    double? priceFrom,
    double? priceTo,
    bool onlyMine,
    int offset,
    String? sortBy,
  });

  Future<Either<Failure, Product>> getProductDetails(String id);

  Future<Either<Failure, Product>> postListing(
    Product product, {
    List<String> imagePaths,
  });

  Future<Either<Failure, List<Product>>> searchProducts({
    required String query,
    String? categoryId,
    ListingType? listingType,
    bool onlyMine,
  });

  Future<Either<Failure, List<Product>>> getSimilarProducts(String id);

  Future<Either<Failure, String?>> applyForProduct({
    required String productId,
    required String interactionType,
    String? message,
    double? expectedPrice,
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
    double? latitude,
    double? longitude,
  });

  Future<Either<Failure, List<Map<String, dynamic>>>> getProductInteractions(
    String productId,
  );

  Future<Either<Failure, void>> replyToProductInteraction({
    required String interactionId,
    required String message,
    String? parentReplyId,
  });

  Future<Either<Failure, String?>> confirmProductInteraction(
    String interactionId,
  );

  Future<Either<Failure, void>> rejectProductInteraction(
    String interactionId, {
    String? reason,
  });

  Future<Either<Failure, void>> startMarketDeal(String dealId);

  Future<Either<Failure, void>> confirmMarketDealCompletion(String dealId);

  Future<Either<Failure, void>> cancelMarketDeal(
    String dealId, {
    required String reason,
  });

  Future<Either<Failure, void>> openMarketDealConflict(
    String dealId, {
    required String reason,
  });

  Future<Either<Failure, List<Map<String, dynamic>>>> getMarketDealReviews(
    String dealId,
  );

  Future<Either<Failure, Map<String, dynamic>>> createMarketDealReview(
    String dealId, {
    required int rating,
    String? body,
  });

  Future<Either<Failure, void>> proposeMarketDealQuantity(
    String dealId, {
    required int quantity,
  });

  Future<Either<Failure, void>> confirmMarketDealQuantityProposal(
    String dealId,
  );

  Future<Either<Failure, void>> rejectMarketDealQuantityProposal(
    String dealId,
  );
}
