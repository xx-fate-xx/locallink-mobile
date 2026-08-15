import 'package:equatable/equatable.dart';
import '../../domain/entities/product.dart';
import 'products_list_event.dart';

class ProductsListState extends Equatable {
	final bool isLoading;
	final bool hasLoadedOnce;
	final String? errorMessage;
	final MarketTab activeTab;
	final List<Product> products;
	final String searchQuery;
	final List<String> selectedCategoryIds;
	final double? priceFrom;
	final double? priceTo;
	final List<String> listingTypes;
	final int offset;
	final bool hasMore;
	// Stored as nullable so that a runtime null (AOT edge-case) is handled
	// gracefully by the getter below instead of throwing a type error.
	final bool? _isLoadingMore;
	bool get isLoadingMore => _isLoadingMore ?? false;
	final String sortBy;

	const ProductsListState({
		required this.isLoading,
		required this.hasLoadedOnce,
		required this.errorMessage,
		required this.activeTab,
		required this.products,
		required this.searchQuery,
		required this.selectedCategoryIds,
		this.priceFrom,
		this.priceTo,
		this.listingTypes = const [],
		this.offset = 0,
		this.hasMore = true,
		bool isLoadingMore = false,
		this.sortBy = 'Newest',
	}) : _isLoadingMore = isLoadingMore;

	factory ProductsListState.initial() {
		return const ProductsListState(
			isLoading: false,
			hasLoadedOnce: false,
			errorMessage: null,
			activeTab: MarketTab.market,
			products: [],
			searchQuery: '',
			selectedCategoryIds: [],
			listingTypes: [],
			offset: 0,
			hasMore: true,
			isLoadingMore: false,
			sortBy: 'Newest',
		);
	}

	ProductsListState copyWith({
		bool? isLoading,
		bool? hasLoadedOnce,
		String? errorMessage,
		MarketTab? activeTab,
		List<Product>? products,
		String? searchQuery,
		List<String>? selectedCategoryIds,
		double? priceFrom,
		double? priceTo,
		List<String>? listingTypes,		int? offset,
		bool? hasMore,
		bool? isLoadingMore,
		String? sortBy,		bool clearPriceFrom = false,
		bool clearPriceTo = false,
	}) {
		return ProductsListState(
			isLoading: isLoading ?? this.isLoading,
			hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
			errorMessage: errorMessage,
			activeTab: activeTab ?? this.activeTab,
			products: products ?? this.products,
			searchQuery: searchQuery ?? this.searchQuery,
			selectedCategoryIds: selectedCategoryIds ?? this.selectedCategoryIds,
			priceFrom: clearPriceFrom ? null : (priceFrom ?? this.priceFrom),
			priceTo: clearPriceTo ? null : (priceTo ?? this.priceTo),
			listingTypes: listingTypes ?? this.listingTypes,
			offset: offset ?? this.offset,
			hasMore: hasMore ?? this.hasMore,
			isLoadingMore: isLoadingMore ?? this.isLoadingMore,
			sortBy: sortBy ?? this.sortBy,
		);
	}

	@override
	List<Object?> get props => [
				isLoading,
				hasLoadedOnce,
				errorMessage,
				activeTab,
				products,
				searchQuery,
				selectedCategoryIds,
				priceFrom,
				priceTo,
				listingTypes,
				offset,
				hasMore,
				isLoadingMore,
				sortBy,
			];
}
