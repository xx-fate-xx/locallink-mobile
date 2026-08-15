import 'package:equatable/equatable.dart';
import '../../domain/entities/product.dart';

abstract class MarketPostEvent extends Equatable {
  const MarketPostEvent();

  @override
  List<Object?> get props => [];
}

class SubmitListing extends MarketPostEvent {
  final Product product;
  final List<String> imagePaths;

  const SubmitListing(this.product, {this.imagePaths = const []});

  @override
  List<Object?> get props => [product, imagePaths];
}
