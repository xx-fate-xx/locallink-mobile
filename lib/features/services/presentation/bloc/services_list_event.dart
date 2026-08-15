import 'package:equatable/equatable.dart';

enum ServicesTab { services, myServices }

abstract class ServicesListEvent extends Equatable {
  const ServicesListEvent();

  @override
  List<Object?> get props => [];
}

class LoadServices extends ServicesListEvent {
  const LoadServices();
}

class RefreshServices extends ServicesListEvent {
  const RefreshServices();
}

class LoadServiceCategories extends ServicesListEvent {
  const LoadServiceCategories();
}

class ChangeServicesTab extends ServicesListEvent {
  final ServicesTab tab;

  const ChangeServicesTab(this.tab);

  @override
  List<Object?> get props => [tab];
}

class SelectServiceCategory extends ServicesListEvent {
  final String? categoryId;

  const SelectServiceCategory(this.categoryId);

  @override
  List<Object?> get props => [categoryId];
}

class SelectServiceCategories extends ServicesListEvent {
  final List<String> categoryIds;

  const SelectServiceCategories(this.categoryIds);

  @override
  List<Object?> get props => [categoryIds];
}

class SearchServicesQueryChanged extends ServicesListEvent {
  final String query;

  const SearchServicesQueryChanged(this.query);

  @override
  List<Object?> get props => [query];
}

class ServicesFiltersChanged extends ServicesListEvent {
  final double? priceFrom;
  final double? priceTo;

  const ServicesFiltersChanged({this.priceFrom, this.priceTo});

  @override
  List<Object?> get props => [priceFrom, priceTo];
}

class LoadMoreServices extends ServicesListEvent {
  const LoadMoreServices();
}

class ChangeServicesSortBy extends ServicesListEvent {
  final String sortBy;

  const ChangeServicesSortBy(this.sortBy);

  @override
  List<Object?> get props => [sortBy];
}
