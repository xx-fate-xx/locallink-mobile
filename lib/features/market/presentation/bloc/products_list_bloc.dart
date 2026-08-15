import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../shared/bloc/list_bloc_mixin.dart';
import '../../domain/entities/listing_type.dart';
import '../../domain/entities/product.dart';
import '../../domain/usecases/get_categories_usecase.dart';
import '../../domain/usecases/get_products_usecase.dart';
import '../../domain/usecases/search_products_usecase.dart';
import 'products_list_event.dart';
import 'products_list_state.dart';

class ProductsListBloc extends Bloc<ProductsListEvent, ProductsListState>
		with ListBlocMixin<ProductsListEvent, ProductsListState> {
	static const int _pageSize = 80;
	final GetCategoriesUseCase getCategoriesUseCase;
	final GetProductsUseCase getProductsUseCase;
	final SearchProductsUseCase searchProductsUseCase;

	ProductsListBloc({
		required this.getCategoriesUseCase,
		required this.getProductsUseCase,
		required this.searchProductsUseCase,
	}) : super(ProductsListState.initial()) {
		on<LoadMarket>(_onLoadMarket);
		on<RefreshMarket>(_onRefreshMarket);
		on<ChangeMarketTab>(_onChangeMarketTab);
		on<SelectMarketCategory>(_onSelectCategory);
		on<SelectMarketCategories>(_onSelectCategories);
		on<SearchQueryChanged>(_onSearchQueryChanged);
		on<MarketFiltersChanged>(_onFiltersChanged);
		on<LoadMoreProducts>(_onLoadMoreProducts);
		on<ChangeMarketSortBy>(_onChangeSortBy);
	}

	Future<void> _onLoadMarket(
		LoadMarket event,
		Emitter<ProductsListState> emit,
	) async {
		if (isReloadInProgress) {
			return;
		}

		final now = DateTime.now();
		if (isRefreshThrottled(now)) {
			return;
		}

		lastRefreshAt = now;
		await _reloadCurrentScope(emit, showLoading: !state.hasLoadedOnce);
	}

	Future<void> _onChangeMarketTab(
		ChangeMarketTab event,
		Emitter<ProductsListState> emit,
	) async {
		if (state.activeTab == event.tab) {
			return;
		}

		emit(state.copyWith(
			activeTab: event.tab,
			searchQuery: '',
			errorMessage: null,
			selectedCategoryIds: const [],
			sortBy: 'Newest',
			offset: 0,
			hasMore: true,
			isLoading: true,
			products: const [],
		));
		lastRefreshAt = null; // bypass throttle on tab change
		add(const LoadMarket());
	}

	Future<void> _onSelectCategory(
		SelectMarketCategory event,
		Emitter<ProductsListState> emit,
	) async {
		final nextCategoryIds = event.categoryId == null
			? const <String>[]
			: <String>[event.categoryId!];

		if (_sameCategoryScope(state.selectedCategoryIds, nextCategoryIds)) {
			return;
		}

		final preFiltered = _prepareVisibleProducts(state.products, nextCategoryIds, state.activeTab);
		emit(state.copyWith(selectedCategoryIds: nextCategoryIds, products: preFiltered, isLoading: true));
		lastRefreshAt = null; // bypass throttle on category change
		add(const LoadMarket());
	}

	Future<void> _onSelectCategories(
		SelectMarketCategories event,
		Emitter<ProductsListState> emit,
	) async {
		final uniqueIds = event.categoryIds.toSet().toList();
		if (_sameCategoryScope(state.selectedCategoryIds, uniqueIds)) {
			return;
		}

		final preFiltered = _prepareVisibleProducts(state.products, uniqueIds, state.activeTab);
		emit(state.copyWith(selectedCategoryIds: uniqueIds, products: preFiltered, isLoading: true));
		lastRefreshAt = null; // bypass throttle on category change
		add(const LoadMarket());
	}

	Future<void> _onRefreshMarket(
		RefreshMarket event,
		Emitter<ProductsListState> emit,
	) async {
		if (isReloadInProgress) return;
		final now = DateTime.now();
		if (isRefreshThrottled(now)) return;
		lastRefreshAt = now;
		await _reloadCurrentScope(emit, showLoading: false);
	}

	Future<void> _reloadCurrentScope(
		Emitter<ProductsListState> emit, {
		bool showLoading = true,
	}) async {
		if (isReloadInProgress) {
			return;
		}

		isReloadInProgress = true;

		try {
			final requestId = ++searchRequestId;
			final activeTab = state.activeTab;
			if (showLoading) {
				emit(state.copyWith(isLoading: true, errorMessage: null, offset: 0, hasMore: true, isLoadingMore: false));
			}

			final selectedCategoryIds = state.selectedCategoryIds;
			final singleCategoryId = selectedCategoryIds.length == 1
				? selectedCategoryIds.first
				: null;
			final query = state.searchQuery.trim();

			if (query.isNotEmpty) {
				final searchResult = await searchProductsUseCase(
					SearchProductsParams(
						query: state.searchQuery,
						categoryId: singleCategoryId,
						onlyMine: activeTab == MarketTab.myMarket,
					),
				);

				if (requestId != searchRequestId) {
					return;
				}
				searchResult.fold(
					(failure) => emit(state.copyWith(
						isLoading: false,
						hasLoadedOnce: true,
						errorMessage: failure.message,
					)),
					(products) => emit(state.copyWith(
						isLoading: false,
						hasLoadedOnce: true,
						products: _prepareVisibleProducts(products, selectedCategoryIds, activeTab),
						errorMessage: null,
					)),
				);
				return;
			}

			final result = await getProductsUseCase(
				GetProductsParams(
					categoryId: singleCategoryId,
					priceFrom: state.priceFrom,
					priceTo: state.priceTo,
					listingType: state.listingTypes.isNotEmpty
						? ListingTypeX.fromApiValue(state.listingTypes.first)
							: null,
					onlyMine: activeTab == MarketTab.myMarket,
					sortBy: state.sortBy,
				),
			);

			if (requestId != searchRequestId) {
				return;
			}
			result.fold(
				(failure) => emit(state.copyWith(
					isLoading: false,
					hasLoadedOnce: true,
					errorMessage: failure.message,
				)),
				(products) => emit(state.copyWith(
					isLoading: false,
					hasLoadedOnce: true,
					products: _prepareVisibleProducts(products, selectedCategoryIds, activeTab),
					errorMessage: null,
					offset: products.length,
					hasMore: products.length >= _pageSize,
					isLoadingMore: false,
				)),
			);
		} catch (e) {
			emit(state.copyWith(
				isLoading: false,
				hasLoadedOnce: state.hasLoadedOnce,
				errorMessage: 'Произошла ошибка: ${e.toString()}',
			));
		} finally {
			isReloadInProgress = false;
		}
	}

	Future<void> _onSearchQueryChanged(
		SearchQueryChanged event,
		Emitter<ProductsListState> emit,
	) async {
		if (event.query == state.searchQuery) {
			return;
		}

		emit(state.copyWith(searchQuery: event.query));
		lastRefreshAt = null; // bypass throttle so search fires immediately
		add(const LoadMarket());
	}

	List<Product> _prepareVisibleProducts(
		List<Product> products,
		List<String> selectedCategoryIds,
		MarketTab activeTab,
	) {
		final scoped = _filterBySelectedCategories(products, selectedCategoryIds);
		if (kDebugMode) {
			debugPrint(
				'Filter[market] scope=${selectedCategoryIds.length} raw=${products.length} scoped=${scoped.length} sampleIds=${selectedCategoryIds.take(5).join(',')}',
			);
		}
		if (activeTab == MarketTab.myMarket) {
			return scoped.where((product) => product.isMine).toList();
		}
		return scoped.where((product) => !product.isMine).toList();
	}

	List<Product> _filterBySelectedCategories(
		List<Product> products,
		List<String> selectedCategoryIds,
	) {
		if (selectedCategoryIds.isEmpty) {
			return products;
		}

		final allowedIds = selectedCategoryIds.toSet();
		final filtered = products
			.where((product) => allowedIds.contains(product.categoryId))
			.toList();

		return filtered;
	}

	bool _sameCategoryScope(List<String> left, List<String> right) {
		if (left.length != right.length) {
			return false;
		}

		final leftSet = left.toSet();
		final rightSet = right.toSet();
		return leftSet.length == rightSet.length && leftSet.containsAll(rightSet);
	}

	Future<void> _onFiltersChanged(
		MarketFiltersChanged event,
		Emitter<ProductsListState> emit,
	) async {
		emit(state.copyWith(
			priceFrom: event.priceFrom,
			priceTo: event.priceTo,
			listingTypes: event.listingTypes,
			clearPriceFrom: event.priceFrom == null,
			clearPriceTo: event.priceTo == null,
		));
		lastRefreshAt = null;
		add(const LoadMarket());
	}

	Future<void> _onLoadMoreProducts(
		LoadMoreProducts event,
		Emitter<ProductsListState> emit,
	) async {
		if (isReloadInProgress || state.isLoadingMore || !state.hasMore) return;

		final requestId = ++searchRequestId;
		final activeTab = state.activeTab;
		final selectedCategoryIds = state.selectedCategoryIds;
		final singleCategoryId = selectedCategoryIds.length == 1
			? selectedCategoryIds.first
			: null;

		emit(state.copyWith(isLoadingMore: true));

		try {
			final result = await getProductsUseCase(
				GetProductsParams(
					categoryId: singleCategoryId,
					priceFrom: state.priceFrom,
					priceTo: state.priceTo,
					listingType: state.listingTypes.isNotEmpty
						? ListingTypeX.fromApiValue(state.listingTypes.first)
						: null,
					onlyMine: activeTab == MarketTab.myMarket,
					offset: state.offset,
					sortBy: state.sortBy,
				),
			);

			if (requestId != searchRequestId) {
				emit(state.copyWith(isLoadingMore: false));
				return;
			}

			result.fold(
				(failure) => emit(state.copyWith(isLoadingMore: false)),
				(rawProducts) {
					final filteredNew = _prepareVisibleProducts(rawProducts, selectedCategoryIds, activeTab);
					emit(state.copyWith(
						isLoadingMore: false,
						products: [...state.products, ...filteredNew],
						offset: state.offset + rawProducts.length,
						hasMore: rawProducts.length >= _pageSize,
					));
				},
			);
		} catch (e) {
			emit(state.copyWith(
				isLoadingMore: false,
				errorMessage: 'Произошла ошибка при загрузке',
			));
		}
	}

	Future<void> _onChangeSortBy(
		ChangeMarketSortBy event,
		Emitter<ProductsListState> emit,
	) async {
		if (event.sortBy == state.sortBy) return;
		emit(state.copyWith(sortBy: event.sortBy, offset: 0, hasMore: true));
		lastRefreshAt = null;
		add(const LoadMarket());
	}
}

