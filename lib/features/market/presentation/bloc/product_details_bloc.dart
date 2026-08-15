import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/get_product_details_usecase.dart';
import 'product_details_event.dart';
import 'product_details_state.dart';

class ProductDetailsBloc
		extends Bloc<ProductDetailsEvent, ProductDetailsState> {
	final GetProductDetailsUseCase getProductDetailsUseCase;

	ProductDetailsBloc({required this.getProductDetailsUseCase})
			: super(const ProductDetailsInitial()) {
		on<LoadProductDetails>(_onLoadProductDetails);
	}

	Future<void> _onLoadProductDetails(
		LoadProductDetails event,
		Emitter<ProductDetailsState> emit,
	) async {
		emit(const ProductDetailsLoading());
		final result = await getProductDetailsUseCase(
			GetProductDetailsParams(event.id),
		);
		result.fold(
			(failure) => emit(ProductDetailsError(failure.message)),
			(product) => emit(ProductDetailsLoaded(product)),
		);
	}
}
