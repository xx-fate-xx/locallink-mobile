import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class CreateMarketDealReviewParams {
  final String dealId;
  final int rating;
  final String? body;

  const CreateMarketDealReviewParams({
    required this.dealId,
    required this.rating,
    this.body,
  });
}

class CreateMarketDealReviewUseCase
    extends UseCase<Map<String, dynamic>, CreateMarketDealReviewParams> {
  final MarketRepository repository;

  CreateMarketDealReviewUseCase(this.repository);

  @override
  Future<Either<Failure, Map<String, dynamic>>> call(
    CreateMarketDealReviewParams params,
  ) {
    return repository.createMarketDealReview(
      params.dealId,
      rating: params.rating,
      body: params.body,
    );
  }
}
