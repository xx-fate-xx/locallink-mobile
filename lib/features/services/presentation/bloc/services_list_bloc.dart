import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../shared/bloc/list_bloc_mixin.dart';
import '../../domain/entities/service.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/get_service_categories_usecase.dart';
import '../../domain/usecases/get_services_usecase.dart';
import '../../domain/usecases/search_services_usecase.dart';
import 'services_list_event.dart';
import 'services_list_state.dart';

class ServicesListBloc extends Bloc<ServicesListEvent, ServicesListState>
    with ListBlocMixin<ServicesListEvent, ServicesListState> {
  static const int _pageSize = 50;
  final GetServiceCategoriesUseCase getServiceCategoriesUseCase;
  final GetServicesUseCase getServicesUseCase;
  final SearchServicesUseCase searchServicesUseCase;

  ServicesListBloc({
    required this.getServiceCategoriesUseCase,
    required this.getServicesUseCase,
    required this.searchServicesUseCase,
  }) : super(ServicesListState.initial()) {
    on<LoadServiceCategories>(_onLoadCategories);
    on<LoadServices>(_onLoadServices);
    on<RefreshServices>(_onRefreshServices);
    on<ChangeServicesTab>(_onChangeTab);
    on<SelectServiceCategory>(_onSelectCategory);
    on<SelectServiceCategories>(_onSelectCategories);
    on<SearchServicesQueryChanged>(_onSearch);
    on<ServicesFiltersChanged>(_onFiltersChanged);
    on<LoadMoreServices>(_onLoadMoreServices);
    on<ChangeServicesSortBy>(_onChangeSortBy);
  }

  Future<void> _onLoadCategories(
    LoadServiceCategories event,
    Emitter<ServicesListState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, errorMessage: null));
    final result = await getServiceCategoriesUseCase(const NoParams());
    result.fold(
      (failure) =>
        emit(state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message)),
      (categories) =>
        emit(state.copyWith(isLoading: false, hasLoadedOnce: true, categories: categories)),
    );
  }

  Future<void> _onLoadServices(
    LoadServices event,
    Emitter<ServicesListState> emit,
  ) async {
    if (isReloadInProgress) {
      return;
    }
    final now = DateTime.now();
    if (isRefreshThrottled(now)) return;
    lastRefreshAt = now;
    await _reloadCurrentScope(emit, showLoading: !state.hasLoadedOnce);
  }

  Future<void> _onRefreshServices(
    RefreshServices event,
    Emitter<ServicesListState> emit,
  ) async {
    if (isReloadInProgress) {
      return;
    }

    final now = DateTime.now();
    if (isRefreshThrottled(now)) {
      return;
    }

    lastRefreshAt = now;
    await _reloadCurrentScope(emit, showLoading: false);
  }

  Future<void> _onChangeTab(
    ChangeServicesTab event,
    Emitter<ServicesListState> emit,
  ) async {
    if (state.activeTab == event.tab) {
      return;
    }

    emit(
      state.copyWith(
        activeTab: event.tab,
        searchQuery: '',
        errorMessage: null,
        selectedCategoryIds: const <String>[],
        sortBy: 'Newest',
        offset: 0,
        hasMore: true,
        isLoading: true,
        services: const [],
      ),
    );
    lastRefreshAt = null; // bypass throttle on tab change
    add(const LoadServices());
  }

  Future<void> _onSelectCategory(
    SelectServiceCategory event,
    Emitter<ServicesListState> emit,
  ) async {
    final nextCategoryIds = event.categoryId == null
        ? const <String>[]
        : <String>[event.categoryId!];

    if (_sameCategoryScope(state.selectedCategoryIds, nextCategoryIds)) {
      return;
    }

    final preFiltered = _prepareVisibleServices(state.services, nextCategoryIds, state.activeTab);
    emit(state.copyWith(selectedCategoryIds: nextCategoryIds, services: preFiltered, isLoading: true));
    lastRefreshAt = null;
    add(const LoadServices());
  }

  Future<void> _onSelectCategories(
    SelectServiceCategories event,
    Emitter<ServicesListState> emit,
  ) async {
    final uniqueIds = event.categoryIds.toSet().toList();
    if (_sameCategoryScope(state.selectedCategoryIds, uniqueIds)) {
      return;
    }

    final preFiltered = _prepareVisibleServices(state.services, uniqueIds, state.activeTab);
    emit(state.copyWith(selectedCategoryIds: uniqueIds, services: preFiltered, isLoading: true));
    lastRefreshAt = null;
    add(const LoadServices());
  }

  Future<void> _onSearch(
    SearchServicesQueryChanged event,
    Emitter<ServicesListState> emit,
  ) async {
    if (event.query == state.searchQuery) {
      return;
    }

    final requestId = ++searchRequestId;
    emit(state.copyWith(searchQuery: event.query, isLoading: true));

    if (event.query.trim().isEmpty) {
      add(const LoadServices());
      return;
    }

    final result = await searchServicesUseCase(
      SearchServicesParams(
        query: event.query,
        categoryId: state.selectedCategoryIds.length == 1
            ? state.selectedCategoryIds.first
            : null,
        onlyMine: state.activeTab == ServicesTab.myServices,
      ),
    );

    if (requestId != searchRequestId) {
      return;
    }

    result.fold(
      (failure) =>
          emit(state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message)),
      (services) => emit(
        state.copyWith(
          isLoading: false,
          hasLoadedOnce: true,
          services: _prepareVisibleServices(services, state.selectedCategoryIds, state.activeTab),
          errorMessage: null,
        ),
      ),
    );
  }

  Future<void> _reloadCurrentScope(
    Emitter<ServicesListState> emit, {
    required bool showLoading,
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
        final searchResult = await searchServicesUseCase(
          SearchServicesParams(
            query: state.searchQuery,
            categoryId: singleCategoryId,
            onlyMine: activeTab == ServicesTab.myServices,
          ),
        );

        if (requestId != searchRequestId) {
          return;
        }

        searchResult.fold(
          (failure) => emit(
            state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message),
          ),
          (services) => emit(
            state.copyWith(
              isLoading: false,
              hasLoadedOnce: true,
              services: _prepareVisibleServices(services, selectedCategoryIds, activeTab),
              errorMessage: null,
              offset: 0,
              hasMore: false,
            ),
          ),
        );
        return;
      }

      final result = await getServicesUseCase(
        GetServicesParams(
          categoryId: singleCategoryId,
          priceFrom: state.priceFrom,
          priceTo: state.priceTo,
          onlyMine: activeTab == ServicesTab.myServices,
          sortBy: state.sortBy,
        ),
      );

      if (requestId != searchRequestId) {
        return;
      }

      result.fold(
        (failure) =>
            emit(state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message)),
        (services) => emit(
          state.copyWith(
            isLoading: false,
            hasLoadedOnce: true,
            services: _prepareVisibleServices(services, selectedCategoryIds, activeTab),
            errorMessage: null,
            offset: services.length,
            hasMore: services.length >= _pageSize,
            isLoadingMore: false,
          ),
        ),
      );
    } finally {
      isReloadInProgress = false;
    }
  }

  List<Service> _prepareVisibleServices(
    List<Service> services,
    List<String> selectedCategoryIds,
    ServicesTab activeTab,
  ) {
    final scoped = _filterBySelectedCategories(services, selectedCategoryIds);
    if (kDebugMode) {
      debugPrint(
        'Filter[services] scope=${selectedCategoryIds.length} raw=${services.length} scoped=${scoped.length} sampleIds=${selectedCategoryIds.take(5).join(',')}',
      );
    }
    if (activeTab == ServicesTab.myServices) {
      return scoped.where((service) => service.isMine).toList();
    }
    return scoped.where((service) => !service.isMine).toList();
  }

  List<Service> _filterBySelectedCategories(
    List<Service> services,
    List<String> selectedCategoryIds,
  ) {
    if (selectedCategoryIds.isEmpty) {
      return services;
    }

    final allowedIds = selectedCategoryIds.toSet();
    final filtered = services
        .where((service) => allowedIds.contains(service.categoryId))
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
    ServicesFiltersChanged event,
    Emitter<ServicesListState> emit,
  ) async {
    emit(state.copyWith(
      priceFrom: event.priceFrom,
      priceTo: event.priceTo,
      clearPriceFrom: event.priceFrom == null,
      clearPriceTo: event.priceTo == null,
    ));
    lastRefreshAt = null;
    add(const LoadServices());
  }

  Future<void> _onLoadMoreServices(
    LoadMoreServices event,
    Emitter<ServicesListState> emit,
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
      final result = await getServicesUseCase(
        GetServicesParams(
          categoryId: singleCategoryId,
          priceFrom: state.priceFrom,
          priceTo: state.priceTo,
          onlyMine: activeTab == ServicesTab.myServices,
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
        (rawServices) {
          final filteredNew = _prepareVisibleServices(rawServices, selectedCategoryIds, activeTab);
          emit(state.copyWith(
            isLoadingMore: false,
            services: [...state.services, ...filteredNew],
            offset: state.offset + rawServices.length,
            hasMore: rawServices.length >= _pageSize,
          ));
        },
      );
    } catch (_) {
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onChangeSortBy(
    ChangeServicesSortBy event,
    Emitter<ServicesListState> emit,
  ) async {
    if (event.sortBy == state.sortBy) return;
    emit(state.copyWith(sortBy: event.sortBy, offset: 0, hasMore: true));
    lastRefreshAt = null;
    add(const LoadServices());
  }
}
