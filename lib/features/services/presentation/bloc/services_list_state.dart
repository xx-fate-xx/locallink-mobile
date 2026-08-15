import 'package:equatable/equatable.dart';
import '../../domain/entities/service.dart';
import '../../domain/entities/service_category.dart';
import 'services_list_event.dart';

class ServicesListState extends Equatable {
  final bool isLoading;
  final bool hasLoadedOnce;
  final String? errorMessage;
  final ServicesTab activeTab;
  final List<ServiceCategory> categories;
  final List<Service> services;
  final String searchQuery;
  final List<String> selectedCategoryIds;
  final double? priceFrom;
  final double? priceTo;
  final int offset;
  final bool hasMore;
  final bool isLoadingMore;
  final String sortBy;

  const ServicesListState({
    required this.isLoading,
    required this.hasLoadedOnce,
    required this.errorMessage,
    required this.activeTab,
    required this.categories,
    required this.services,
    required this.searchQuery,
    required this.selectedCategoryIds,
    this.priceFrom,
    this.priceTo,
    this.offset = 0,
    this.hasMore = true,
    this.isLoadingMore = false,
    this.sortBy = 'Newest',
  });

  factory ServicesListState.initial() {
    return const ServicesListState(
      isLoading: false,
      hasLoadedOnce: false,
      errorMessage: null,
      activeTab: ServicesTab.services,
      categories: [],
      services: [],
      searchQuery: '',
      selectedCategoryIds: [],
      offset: 0,
      hasMore: true,
      isLoadingMore: false,
      sortBy: 'Newest',
    );
  }

  ServicesListState copyWith({
    bool? isLoading,
    bool? hasLoadedOnce,
    String? errorMessage,
    ServicesTab? activeTab,
    List<ServiceCategory>? categories,
    List<Service>? services,
    String? searchQuery,
    List<String>? selectedCategoryIds,
    double? priceFrom,
    double? priceTo,
    int? offset,
    bool? hasMore,
    bool? isLoadingMore,
    String? sortBy,
    bool clearPriceFrom = false,
    bool clearPriceTo = false,
  }) {
    return ServicesListState(
      isLoading: isLoading ?? this.isLoading,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      errorMessage: errorMessage,
      activeTab: activeTab ?? this.activeTab,
      categories: categories ?? this.categories,
      services: services ?? this.services,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategoryIds: selectedCategoryIds ?? this.selectedCategoryIds,
      priceFrom: clearPriceFrom ? null : (priceFrom ?? this.priceFrom),
      priceTo: clearPriceTo ? null : (priceTo ?? this.priceTo),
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
    categories,
    services,
    searchQuery,
    selectedCategoryIds,
    priceFrom,
    priceTo,
    offset,
    hasMore,
    isLoadingMore,
    sortBy,
  ];
}
