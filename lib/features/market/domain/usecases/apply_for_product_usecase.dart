import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/market_repository.dart';

class ApplyForProductParams {
  final String productId;
  final String interactionType;
  final String? message;
  final double? expectedPrice;
  final int requestedQuantity;
  final bool priceIsPerUnit;
  final double? latitude;
  final double? longitude;

  const ApplyForProductParams({
    required this.productId,
    required this.interactionType,
    this.message,
    this.expectedPrice,
    this.requestedQuantity = 1,
    this.priceIsPerUnit = false,
    this.latitude,
    this.longitude,
  });
}

class ApplyForProductUseCase extends UseCase<String?, ApplyForProductParams> {
  final MarketRepository repository;

  ApplyForProductUseCase(this.repository);

  @override
  Future<Either<Failure, String?>> call(ApplyForProductParams params) {
    return repository.applyForProduct(
      productId: params.productId,
      interactionType: params.interactionType,
      message: params.message,
      expectedPrice: params.expectedPrice,
      requestedQuantity: params.requestedQuantity,
      priceIsPerUnit: params.priceIsPerUnit,
      latitude: params.latitude,
      longitude: params.longitude,
    );
  }
}
