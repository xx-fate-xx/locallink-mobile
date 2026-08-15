import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/post_listing_usecase.dart';
import 'market_post_event.dart';
import 'market_post_state.dart';

class MarketPostBloc extends Bloc<MarketPostEvent, MarketPostState> {
  final PostListingUseCase postListingUseCase;

  MarketPostBloc({required this.postListingUseCase})
    : super(const MarketPostInitial()) {
    on<SubmitListing>(_onSubmitListing);
  }

  Future<void> _onSubmitListing(
    SubmitListing event,
    Emitter<MarketPostState> emit,
  ) async {
    emit(const MarketPostLoading());
    final result = await postListingUseCase(
      PostListingParams(event.product, imagePaths: event.imagePaths),
    );
    result.fold(
      (failure) => emit(MarketPostError(failure.message)),
      (product) => emit(MarketPostSuccess(product)),
    );
  }
}
