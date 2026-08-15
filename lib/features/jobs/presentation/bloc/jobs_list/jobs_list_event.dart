import 'package:equatable/equatable.dart';

enum JobsTab { jobs, myJobs }

abstract class JobsListEvent extends Equatable {
  const JobsListEvent();

  @override
  List<Object?> get props => [];
}

class LoadJobs extends JobsListEvent {
  const LoadJobs();
}

class RefreshJobs extends JobsListEvent {
  const RefreshJobs();
}

class ChangeJobsTab extends JobsListEvent {
  final JobsTab tab;

  const ChangeJobsTab(this.tab);

  @override
  List<Object?> get props => [tab];
}

class SelectJobsCategory extends JobsListEvent {
  final String? categoryId;

  const SelectJobsCategory(this.categoryId);

  @override
  List<Object?> get props => [categoryId];
}

class SelectJobsCategories extends JobsListEvent {
  final List<String> categoryIds;

  const SelectJobsCategories(this.categoryIds);

  @override
  List<Object?> get props => [categoryIds];
}

class SearchJobsQueryChanged extends JobsListEvent {
  final String query;

  const SearchJobsQueryChanged(this.query);

  @override
  List<Object?> get props => [query];
}

class JobsFiltersChanged extends JobsListEvent {
  final double? priceFrom;
  final double? priceTo;
  final List<String> jobTypes;

  const JobsFiltersChanged({
    this.priceFrom,
    this.priceTo,
    this.jobTypes = const [],
  });

  @override
  List<Object?> get props => [priceFrom, priceTo, jobTypes];
}

class LoadMoreJobs extends JobsListEvent {
  const LoadMoreJobs();
}

class ChangeJobsSortBy extends JobsListEvent {
  final String sortBy;

  const ChangeJobsSortBy(this.sortBy);

  @override
  List<Object?> get props => [sortBy];
}
