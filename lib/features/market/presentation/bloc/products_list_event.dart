import 'package:equatable/equatable.dart';

enum MarketTab {
	market,
	myMarket,
}

abstract class ProductsListEvent extends Equatable {
	const ProductsListEvent();

	@override
	List<Object?> get props => [];
}

class LoadMarket extends ProductsListEvent {
	const LoadMarket();
}

class RefreshMarket extends ProductsListEvent {
	const RefreshMarket();
}

class ChangeMarketTab extends ProductsListEvent {
	final MarketTab tab;

	const ChangeMarketTab(this.tab);

	@override
	List<Object?> get props => [tab];
}

class SelectMarketCategory extends ProductsListEvent {
	final String? categoryId;

	const SelectMarketCategory(this.categoryId);

	@override
	List<Object?> get props => [categoryId];
}

class SelectMarketCategories extends ProductsListEvent {
	final List<String> categoryIds;

	const SelectMarketCategories(this.categoryIds);

	@override
	List<Object?> get props => [categoryIds];
}

class SearchQueryChanged extends ProductsListEvent {
	final String query;

	const SearchQueryChanged(this.query);

	@override
	List<Object?> get props => [query];
}

class MarketFiltersChanged extends ProductsListEvent {
	final double? priceFrom;
	final double? priceTo;
	final List<String> listingTypes;

	const MarketFiltersChanged({
		this.priceFrom,
		this.priceTo,
		this.listingTypes = const [],
	});

	@override
	List<Object?> get props => [priceFrom, priceTo, listingTypes];
}

class LoadMoreProducts extends ProductsListEvent {
	const LoadMoreProducts();
}

class ChangeMarketSortBy extends ProductsListEvent {
	final String sortBy;

	const ChangeMarketSortBy(this.sortBy);

	@override
	List<Object?> get props => [sortBy];
}
