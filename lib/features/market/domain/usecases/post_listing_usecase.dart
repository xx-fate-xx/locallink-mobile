import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/product.dart';
import '../repositories/market_repository.dart';

class PostListingUseCase extends UseCase<Product, PostListingParams> {
  final MarketRepository repository;

  PostListingUseCase(this.repository);

  @override
  Future<Either<Failure, Product>> call(PostListingParams params) {
    return repository.postListing(
      params.product,
      imagePaths: params.imagePaths,
    );
  }
}

class PostListingParams {
  final Product product;
  final List<String> imagePaths;

  const PostListingParams(this.product, {this.imagePaths = const []});
}
