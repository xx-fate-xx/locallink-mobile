import 'package:equatable/equatable.dart';
import '../../../domain/entities/job.dart';
import 'jobs_list_event.dart';

class JobsListState extends Equatable {
  final bool isLoading;
  final bool hasLoadedOnce;
  final String? errorMessage;
  final JobsTab activeTab;
  final List<Job> jobs;
  final String searchQuery;
  final List<String> selectedCategoryIds;
  final double? priceFrom;
  final double? priceTo;
  final List<String> jobTypes;
  final int offset;
  final bool hasMore;
  final bool isLoadingMore;
  final String sortBy;

  const JobsListState({
    required this.isLoading,
    required this.hasLoadedOnce,
    required this.errorMessage,
    required this.activeTab,
    required this.jobs,
    required this.searchQuery,
    required this.selectedCategoryIds,
    this.priceFrom,
    this.priceTo,
    this.jobTypes = const [],
    this.offset = 0,
    this.hasMore = true,
    this.isLoadingMore = false,
    this.sortBy = 'Newest',
  });

  factory JobsListState.initial() {
    return const JobsListState(
      isLoading: false,
      hasLoadedOnce: false,
      errorMessage: null,
      activeTab: JobsTab.jobs,
      jobs: [],
      searchQuery: '',
      selectedCategoryIds: [],
      jobTypes: [],
      offset: 0,
      hasMore: true,
      isLoadingMore: false,      sortBy: 'Newest',    );
  }

  JobsListState copyWith({
    bool? isLoading,
    bool? hasLoadedOnce,
    String? errorMessage,
    JobsTab? activeTab,
    List<Job>? jobs,
    String? searchQuery,
    List<String>? selectedCategoryIds,
    double? priceFrom,
    double? priceTo,
    List<String>? jobTypes,
    int? offset,
    bool? hasMore,
    bool? isLoadingMore,
    bool clearPriceFrom = false,
    bool clearPriceTo = false,
    String? sortBy,
  }) {
    return JobsListState(
      isLoading: isLoading ?? this.isLoading,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      errorMessage: errorMessage,
      activeTab: activeTab ?? this.activeTab,
      jobs: jobs ?? this.jobs,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategoryIds: selectedCategoryIds ?? this.selectedCategoryIds,
      priceFrom: clearPriceFrom ? null : (priceFrom ?? this.priceFrom),
      priceTo: clearPriceTo ? null : (priceTo ?? this.priceTo),
      jobTypes: jobTypes ?? this.jobTypes,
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
    jobs,
    searchQuery,
    selectedCategoryIds,
    priceFrom,
    priceTo,
    jobTypes,
    offset,
    hasMore,
    isLoadingMore,
    sortBy,
  ];
}
