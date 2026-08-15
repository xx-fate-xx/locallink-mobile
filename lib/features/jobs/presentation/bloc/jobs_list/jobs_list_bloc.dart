import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../shared/bloc/list_bloc_mixin.dart';
import '../../../domain/entities/job.dart';
import '../../../domain/entities/job_type.dart';
import '../../../domain/usecases/get_jobs_usecase.dart';
import '../../../domain/usecases/search_jobs_usecase.dart';
import 'jobs_list_event.dart';
import 'jobs_list_state.dart';

class JobsListBloc extends Bloc<JobsListEvent, JobsListState>
    with ListBlocMixin<JobsListEvent, JobsListState> {
  static const int _pageSize = 50;
  final GetJobsUseCase getJobsUseCase;
  final SearchJobsUseCase searchJobsUseCase;

  JobsListBloc({required this.getJobsUseCase, required this.searchJobsUseCase})
    : super(JobsListState.initial()) {
    on<LoadJobs>(_onLoadJobs);
    on<RefreshJobs>(_onRefreshJobs);
    on<ChangeJobsTab>(_onChangeTab);
    on<SelectJobsCategory>(_onSelectCategory);
    on<SelectJobsCategories>(_onSelectCategories);
    on<SearchJobsQueryChanged>(_onSearch);
    on<JobsFiltersChanged>(_onFiltersChanged);
    on<LoadMoreJobs>(_onLoadMoreJobs);
    on<ChangeJobsSortBy>(_onChangeSortBy);
  }

  Future<void> _onLoadJobs(LoadJobs event, Emitter<JobsListState> emit) async {
    if (isReloadInProgress) return;
    final now = DateTime.now();
    if (isRefreshThrottled(now)) return;
    lastRefreshAt = now;
    await _reloadCurrentScope(emit, showLoading: !state.hasLoadedOnce);
  }

  Future<void> _onRefreshJobs(
    RefreshJobs event,
    Emitter<JobsListState> emit,
  ) async {
    if (isReloadInProgress) return;
    final now = DateTime.now();
    if (isRefreshThrottled(now)) return;
    lastRefreshAt = now;
    await _reloadCurrentScope(emit, showLoading: false);
  }

  Future<void> _onChangeTab(
    ChangeJobsTab event,
    Emitter<JobsListState> emit,
  ) async {
    if (state.activeTab == event.tab) {
      return;
    }

    emit(
      state.copyWith(
        activeTab: event.tab,
        searchQuery: '',
        errorMessage: null,
        selectedCategoryIds: const [],
        sortBy: 'Newest',
        offset: 0,
        hasMore: true,
        isLoading: true,
        jobs: const [],
      ),
    );
    lastRefreshAt = null; // bypass throttle on tab change
    add(const LoadJobs());
  }

  Future<void> _onSelectCategory(
    SelectJobsCategory event,
    Emitter<JobsListState> emit,
  ) async {
    final nextCategoryIds = event.categoryId == null
        ? const <String>[]
        : <String>[event.categoryId!];

    if (_sameCategoryScope(state.selectedCategoryIds, nextCategoryIds)) {
      return;
    }

    final preFiltered = _prepareVisibleJobs(state.jobs, nextCategoryIds, state.activeTab);
    emit(state.copyWith(selectedCategoryIds: nextCategoryIds, jobs: preFiltered, isLoading: true));
    lastRefreshAt = null;
    add(const LoadJobs());
  }

  Future<void> _onSelectCategories(
    SelectJobsCategories event,
    Emitter<JobsListState> emit,
  ) async {
    final uniqueIds = event.categoryIds.toSet().toList();
    if (_sameCategoryScope(state.selectedCategoryIds, uniqueIds)) {
      return;
    }

    final preFiltered = _prepareVisibleJobs(state.jobs, uniqueIds, state.activeTab);
    emit(state.copyWith(selectedCategoryIds: uniqueIds, jobs: preFiltered, isLoading: true));
    lastRefreshAt = null;
    add(const LoadJobs());
  }

  Future<void> _onSearch(
    SearchJobsQueryChanged event,
    Emitter<JobsListState> emit,
  ) async {
    if (event.query == state.searchQuery) {
      return;
    }

    final requestId = ++searchRequestId;
    final activeTab = state.activeTab;

    emit(state.copyWith(searchQuery: event.query, isLoading: true));

    if (event.query.trim().isEmpty) {
      add(const LoadJobs());
      return;
    }

    final result = await searchJobsUseCase(
      SearchJobsParams(
        query: event.query,
        categoryId: state.selectedCategoryIds.length == 1
            ? state.selectedCategoryIds.first
            : null,
        onlyMine: activeTab == JobsTab.myJobs,
      ),
    );

    if (requestId != searchRequestId) {
      return;
    }

    result.fold(
      (failure) =>
          emit(state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message)),
      (jobs) => emit(
        state.copyWith(
          isLoading: false,
          hasLoadedOnce: true,
          jobs: _prepareVisibleJobs(jobs, state.selectedCategoryIds, activeTab),
          errorMessage: null,
        ),
      ),
    );
  }

  Future<void> _reloadCurrentScope(
    Emitter<JobsListState> emit, {
    required bool showLoading,
  }) async {
    if (isReloadInProgress) return;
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
        final searchResult = await searchJobsUseCase(
          SearchJobsParams(
            query: state.searchQuery,
            categoryId: singleCategoryId,
            onlyMine: activeTab == JobsTab.myJobs,
          ),
        );

        if (requestId != searchRequestId) {
          return;
        }

        searchResult.fold(
          (failure) => emit(
            state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message),
          ),
          (jobs) => emit(
            state.copyWith(
              isLoading: false,
              hasLoadedOnce: true,
              jobs: _prepareVisibleJobs(jobs, selectedCategoryIds, activeTab),
              errorMessage: null,
              offset: 0,
              hasMore: false,
            ),
          ),
        );
        return;
      }

      final result = await getJobsUseCase(
        GetJobsParams(
          categoryId: singleCategoryId,
          priceFrom: state.priceFrom,
          priceTo: state.priceTo,
          jobType: state.jobTypes.isNotEmpty
              ? JobTypeMapper.fromJson(state.jobTypes.first)
              : null,
          onlyMine: activeTab == JobsTab.myJobs,
          sortBy: state.sortBy,
        ),
      );

      if (requestId != searchRequestId) {
        return;
      }

      result.fold(
        (failure) =>
            emit(state.copyWith(isLoading: false, hasLoadedOnce: true, errorMessage: failure.message)),
        (jobs) => emit(
          state.copyWith(
            isLoading: false,
            hasLoadedOnce: true,
            jobs: _prepareVisibleJobs(jobs, selectedCategoryIds, activeTab),
            errorMessage: null,
            offset: jobs.length,
            hasMore: jobs.length >= _pageSize,
            isLoadingMore: false,
          ),
        ),
      );
    } finally {
      isReloadInProgress = false;
    }
  }

  List<Job> _prepareVisibleJobs(List<Job> jobs, List<String> selectedCategoryIds, JobsTab activeTab) {
    final scoped = _filterBySelectedCategories(jobs, selectedCategoryIds);
    final result = activeTab == JobsTab.myJobs
        ? scoped.where((job) => job.isMine).toList()
        : scoped.where((job) => !job.isMine).toList();
    if (kDebugMode) {
      debugPrint(
        'Filter[jobs] tab=${activeTab.name} raw=${jobs.length} scoped=${scoped.length} visible=${result.length} isMineCount=${jobs.where((j) => j.isMine).length}',
      );
    }
    return result;
  }

  List<Job> _filterBySelectedCategories(
    List<Job> jobs,
    List<String> selectedCategoryIds,
  ) {
    if (selectedCategoryIds.isEmpty) {
      return jobs;
    }

    final allowedIds = selectedCategoryIds.toSet();
    final filtered = jobs
        .where((job) => allowedIds.contains(job.categoryId))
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
    JobsFiltersChanged event,
    Emitter<JobsListState> emit,
  ) async {
    emit(state.copyWith(
      priceFrom: event.priceFrom,
      priceTo: event.priceTo,
      jobTypes: event.jobTypes,
      clearPriceFrom: event.priceFrom == null,
      clearPriceTo: event.priceTo == null,
    ));
    lastRefreshAt = null;
    add(const LoadJobs());
  }

  Future<void> _onLoadMoreJobs(
    LoadMoreJobs event,
    Emitter<JobsListState> emit,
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
      final result = await getJobsUseCase(
        GetJobsParams(
          categoryId: singleCategoryId,
          priceFrom: state.priceFrom,
          priceTo: state.priceTo,
          jobType: state.jobTypes.isNotEmpty
              ? JobTypeMapper.fromJson(state.jobTypes.first)
              : null,
          onlyMine: activeTab == JobsTab.myJobs,
          offset: state.offset,
          sortBy: state.sortBy,
        ),
      );

      if (requestId != searchRequestId) {
        emit(state.copyWith(isLoadingMore: false));
        return;
      }

      result.fold(
        (failure) => emit(state.copyWith(isLoadingMore: false, errorMessage: failure.message)),
        (rawJobs) {
          final filteredNew = _prepareVisibleJobs(rawJobs, selectedCategoryIds, activeTab);
          emit(state.copyWith(
            isLoadingMore: false,
            jobs: [...state.jobs, ...filteredNew],
            offset: state.offset + rawJobs.length,
            hasMore: rawJobs.length >= _pageSize,
          ));
        },
      );
    } catch (_) {
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onChangeSortBy(
    ChangeJobsSortBy event,
    Emitter<JobsListState> emit,
  ) async {
    if (event.sortBy == state.sortBy) return;
    emit(state.copyWith(sortBy: event.sortBy, offset: 0, hasMore: true));
    lastRefreshAt = null;
    add(const LoadJobs());
  }
}
