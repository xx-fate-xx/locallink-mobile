import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter/scheduler.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../shared/services/live_listing_manager.dart';
import '../../../../shared/utils/listing_owner_action_handler.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../../shared/services/picker_hierarchy_cache_service.dart';
import '../../../../shared/domain/category_action.dart';
import '../../domain/usecases/get_job_categories_version_usecase.dart';
import '../../domain/usecases/get_job_category_tree_usecase.dart';
import '../../domain/usecases/get_job_category_children_usecase.dart';
import '../../domain/usecases/get_job_category_path_usecase.dart';
import '../../domain/usecases/get_job_leaf_categories_usecase.dart';
import '../../data/models/job_category_model.dart';
import '../../../../shared/theme/picker_palette.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_category.dart';
import '../../domain/entities/job_type.dart';
import '../bloc/jobs_list/jobs_list_bloc.dart';
import '../bloc/jobs_list/jobs_list_event.dart' as jobs_event;
import '../bloc/jobs_list/jobs_list_state.dart';
import '../widgets/job_card.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/bloc/map_bloc.dart';

class JobsPage extends StatelessWidget {
  const JobsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<JobsListBloc>(),
      child: const _JobsView(),
    );
  }
}

class _JobsView extends StatefulWidget {
  const _JobsView();

  @override
  State<_JobsView> createState() => _JobsViewState();
}

enum JobTab { jobs, myJobs }

class _JobsViewState extends State<_JobsView> with WidgetsBindingObserver {
  static const String _rootCategoryCacheKey = '__root__';
  static const String _sortNewest = 'Newest';
  static const String _sortOldest = 'Oldest';
  static const String _sortPriceAsc = 'Price: low to high';
  static const String _sortPriceDesc = 'Price: high to low';

  JobTab _activeTab = JobTab.jobs;
  Timer? _autoRefreshTimer;
  Duration? _autoRefreshInterval;
  bool _wasTickerEnabled = false;
  bool _hasRequestedInitialJobs = false;
  bool _hasLoadedInitialCategories = false;
  String? _lastLoadedLocale;

  bool _hasActivatedOnce = false;
  Future<void>? _categoriesTreeLoadInFlight;
  JobCategory? _selectedCategory;
  List<JobCategory> _breadcrumb = [];
  final Map<String, List<JobCategory>> _childrenByParent =
      <String, List<JobCategory>>{};
  final Map<String, List<JobCategory>> _leafDescendantsByCategory =
      <String, List<JobCategory>>{};
  bool _showBranchJobs = false;
  bool _isCategoriesLoading = true;
  bool _isCategoryLevelLoading = false;
  String? _categoriesError;
  Set<String> _filterIncludedCategoryIds = {};
  Set<String> _filterExcludedCategoryIds = {};
  double? _filterDistanceKm;
  double? _priceFrom;
  double? _priceTo;
  Set<String> _jobTypes = {};
  String _sortBy = _sortNewest;
  String? _pendingRestoreCategoryId;
  bool _pendingRestoreToParent = false;
  String? _lastRestoreQuerySignature;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isTickerEnabled = TickerMode.of(context);
    final isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final canInitialize = isTickerEnabled && isRouteCurrent;

    if (canInitialize && !_hasRequestedInitialJobs) {
      _hasRequestedInitialJobs = true;
      final current = context.read<JobsListBloc>().state;
      if (!current.hasLoadedOnce && !current.isLoading) {
        context.read<JobsListBloc>().add(const jobs_event.LoadJobs());
      }
    }

    final currentLocale = getIt<AppSettingsService>().languageCode;
    if (canInitialize && !_hasLoadedInitialCategories) {
      _hasLoadedInitialCategories = true;
      _lastLoadedLocale = currentLocale;
      unawaited(_loadCategoriesTree());
    } else if (canInitialize &&
        _lastLoadedLocale != null &&
        _lastLoadedLocale != currentLocale) {
      _lastLoadedLocale = currentLocale;
      _selectedCategory = null;
      _breadcrumb.clear();
      _childrenByParent.clear();
      _leafDescendantsByCategory.clear();
      setState(() {
        _isCategoriesLoading = true;
        _categoriesError = null;
      });
      unawaited(_loadCategoriesTree());
    }

    final uri = GoRouterState.of(context).uri;
    final resetToRoot = uri.queryParameters['reset'] == '1';
    final restoreCategoryId = uri.queryParameters['categoryId'];
    final restoreParent = uri.queryParameters['restoreParent'] == '1';
    final returnToken = uri.queryParameters['returnToken'] ?? '';
    final signature =
        '${resetToRoot ? '1' : '0'}|${restoreCategoryId ?? ''}|${restoreParent ? '1' : '0'}|$returnToken';
    if (_lastRestoreQuerySignature != signature) {
      _lastRestoreQuerySignature = signature;
      if (resetToRoot) {
        _applyRouteRootReset();
      } else if (restoreCategoryId != null && restoreCategoryId.isNotEmpty) {
        _pendingRestoreCategoryId = restoreCategoryId;
        _pendingRestoreToParent = restoreParent;
        unawaited(_tryRestoreCategoryFromQuery());
      }
    }

    if (canInitialize && !_wasTickerEnabled) {
      if (_hasActivatedOnce && _shouldAutoRefreshJobs()) {
        _queueJobsRefresh();
      }
      _hasActivatedOnce = true;
    }
    _wasTickerEnabled = isTickerEnabled;
    _restartAutoRefreshIfNeeded();
  }

  void _queueJobsRefresh() {
    if (!mounted) {
      return;
    }

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<JobsListBloc>().add(const jobs_event.RefreshJobs());
    });
  }

  void _startAutoRefresh() {
    if (!_shouldAutoRefreshJobs()) {
      _autoRefreshTimer?.cancel();
      _autoRefreshTimer = null;
      _autoRefreshInterval = null;
      return;
    }

    _autoRefreshInterval = _resolveAutoRefreshInterval();
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(_autoRefreshInterval!, (_) {
      if (!mounted) {
        return;
      }

      if (!_shouldAutoRefreshJobs()) {
        return;
      }

      _queueJobsRefresh();
    });
  }

  Duration _resolveAutoRefreshInterval() {
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    final isVisible = mounted ? TickerMode.of(context) : true;
    final isActive = isVisible && lifecycleState == AppLifecycleState.resumed;
    return isActive
        ? AppConstants.jobsAutoRefreshActiveInterval
        : AppConstants.jobsAutoRefreshIdleInterval;
  }

  void _restartAutoRefreshIfNeeded() {
    if (!mounted) {
      return;
    }

    if (!_shouldAutoRefreshJobs()) {
      _autoRefreshTimer?.cancel();
      _autoRefreshTimer = null;
      _autoRefreshInterval = null;
      return;
    }

    final isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!TickerMode.of(context) || !isRouteCurrent) {
      _autoRefreshTimer?.cancel();
      _autoRefreshTimer = null;
      _autoRefreshInterval = null;
      return;
    }

    final next = _resolveAutoRefreshInterval();
    if (_autoRefreshInterval == next) {
      return;
    }

    _startAutoRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _shouldAutoRefreshJobs()) {
      _queueJobsRefresh();
    }
    if (mounted) {
      _restartAutoRefreshIfNeeded();
    }
  }

  bool _shouldAutoRefreshJobs() {
    return false;
  }

  void _applyRouteRootReset() {
    _pendingRestoreCategoryId = null;
    _pendingRestoreToParent = false;

    final shouldUpdateState =
        _activeTab != JobTab.jobs ||
        _selectedCategory != null ||
        _breadcrumb.isNotEmpty ||
        _showBranchJobs ||
        _filterIncludedCategoryIds.isNotEmpty ||
        _filterExcludedCategoryIds.isNotEmpty ||
        _filterDistanceKm != null ||
        _priceFrom != null ||
        _priceTo != null ||
        _jobTypes.isNotEmpty ||
        _sortBy != _sortNewest;

    if (shouldUpdateState && mounted) {
      setState(() {
        _activeTab = JobTab.jobs;
        _selectedCategory = null;
        _breadcrumb = [];
        _showBranchJobs = false;
        _filterIncludedCategoryIds = {};
        _filterExcludedCategoryIds = {};
        _filterDistanceKm = null;
        _priceFrom = null;
        _priceTo = null;
        _jobTypes = {};
        _sortBy = _sortNewest;
      });
      context.read<JobsListBloc>().add(
        const jobs_event.ChangeJobsSortBy(_sortNewest),
      );
    }

    context.read<JobsListBloc>().add(const jobs_event.SelectJobsCategory(null));
  }

  Future<void> _loadCategoriesTree() async {
    final inFlight = _categoriesTreeLoadInFlight;
    if (inFlight != null) {
      await inFlight;
      return;
    }

    final future = _loadCategoriesTreeInternal();
    _categoriesTreeLoadInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_categoriesTreeLoadInFlight, future)) {
        _categoriesTreeLoadInFlight = null;
      }
    }
  }

  Future<void> _loadCategoriesTreeInternal() async {
    final cacheService = getIt<PickerHierarchyCacheService>();
    final locale = getIt<AppSettingsService>().languageCode;

    // --- Step 1: Show cache immediately if available ---
    final cachedEntry = await cacheService.read(
      PickerHierarchyScope.jobs,
      locale: locale,
    );
    List<JobCategory>? cachedTree;

    if (cachedEntry != null) {
      cachedTree = _tryParseCachedJobsTree(cachedEntry.tree);
      if (cachedTree == null || cachedTree.isEmpty) {
        await cacheService.clear(PickerHierarchyScope.jobs, locale: locale);
        if (kDebugMode) debugPrint('📦 jobs cache: invalid, cleared');
      } else {
        _hydrateCachesFromTree(cachedTree);
        if (mounted) {
          setState(() {
            _isCategoriesLoading = false;
            _categoriesError = null;
          });
        }
        unawaited(_tryRestoreCategoryFromQuery());
        if (kDebugMode) {
          debugPrint(
            '📦 jobs cache: hit, roots=${cachedTree.length}, version=${cachedEntry.version}',
          );
        }
      }
    } else {
      if (kDebugMode) debugPrint('📦 jobs cache: miss');
    }

    // --- Step 2: Always validate version against server ---
    try {
      String remoteVersion = '';
      try {
        final result = await getIt<GetJobCategoriesVersionUseCase>()(
          const NoParams(),
        );
        remoteVersion = result.fold((_) => '', (v) => v);
      } catch (e) {
        if (kDebugMode) debugPrint('📦 jobs version check failed: $e');
      }

      final versionMatch =
          cachedEntry != null &&
          remoteVersion.isNotEmpty &&
          cachedEntry.version == remoteVersion;

      if (versionMatch) {
        if (kDebugMode) {
          debugPrint('📦 jobs cache: version match=$remoteVersion, skip fetch');
        }
        if (mounted && _isCategoriesLoading) {
          setState(() => _isCategoriesLoading = false);
        }
        return;
      }

      // --- Step 3: Fetch fresh tree from server ---
      if (cachedTree == null && mounted) {
        setState(() {
          _isCategoriesLoading = true;
          _categoriesError = null;
        });
      }

      final treeResult = await getIt<GetJobCategoryTreeUseCase>()(
        const NoParams(),
      );
      final tree = treeResult.fold<List<JobCategory>>(
        (_) => const [],
        (v) => v,
      );
      if (tree.isEmpty) throw StateError('Jobs categories tree is empty');

      if (kDebugMode) {
        debugPrint(
          '📦 jobs fetch: roots=${tree.length}, version=${remoteVersion.isEmpty ? 'none' : remoteVersion}',
        );
      }

      _hydrateCachesFromTree(tree);

      final effectiveVersion = remoteVersion.isNotEmpty
          ? remoteVersion
          : 'fallback_${tree.length}';

      await cacheService.write(
        scope: PickerHierarchyScope.jobs,
        locale: locale,
        version: effectiveVersion,
        tree: tree
            .map((item) => item.toJson())
            .toList(growable: false)
            .cast<Map<String, dynamic>>(),
      );

      if (!mounted) return;
      setState(() {
        _isCategoriesLoading = false;
        _categoriesError = null;
      });
      unawaited(_tryRestoreCategoryFromQuery());
    } catch (e) {
      if (kDebugMode) debugPrint('📦 jobs load error: $e');
      if (!mounted) return;
      if (cachedTree != null && cachedTree.isNotEmpty) {
        setState(() => _isCategoriesLoading = false);
      } else {
        setState(() {
          _isCategoriesLoading = false;
          _categoriesError = AppLocalizations.of(context)!.jobsErrorLoadCategories;
        });
      }
    }
  }

  List<JobCategory>? _tryParseCachedJobsTree(List<Map<String, dynamic>> tree) {
    try {
      final parsed = tree
          .map(JobCategoryModel.fromJson)
          .where((item) => item.id.trim().isNotEmpty)
          .toList(growable: false);
      return parsed.isEmpty ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  void _hydrateCachesFromTree(List<JobCategory> roots) {
    final childrenByParent = <String, List<JobCategory>>{};
    final leavesByCategory = <String, List<JobCategory>>{};

    void addNode(JobCategory node, {required String? parentId}) {
      final key = _categoryCacheKey(parentId);
      childrenByParent.putIfAbsent(key, () => <JobCategory>[]).add(node);

      for (final child in node.children) {
        addNode(child, parentId: node.id);
      }
    }

    List<JobCategory> collectLeaves(JobCategory node) {
      if (node.children.isEmpty) {
        final leaves = <JobCategory>[node];
        leavesByCategory[node.id] = leaves;
        return leaves;
      }

      final leaves = <JobCategory>[];
      for (final child in node.children) {
        leaves.addAll(collectLeaves(child));
      }
      leavesByCategory[node.id] = leaves;
      return leaves;
    }

    for (final root in roots) {
      addNode(root, parentId: null);
      collectLeaves(root);
    }

    if (mounted) {
      setState(() {
        _childrenByParent
          ..clear()
          ..addAll(childrenByParent);
        _leafDescendantsByCategory
          ..clear()
          ..addAll(leavesByCategory);
      });
      return;
    }

    _childrenByParent
      ..clear()
      ..addAll(childrenByParent);
    _leafDescendantsByCategory
      ..clear()
      ..addAll(leavesByCategory);
  }

  Future<void> _tryRestoreCategoryFromQuery() async {
    final categoryId = _pendingRestoreCategoryId;
    if (categoryId == null || categoryId.isEmpty) {
      return;
    }

    final restoreToParent = _pendingRestoreToParent;

    List<JobCategory> restoredPath;
    try {
      final pathResult = await getIt<GetJobCategoryPathUseCase>()(categoryId);
      restoredPath = pathResult.fold((_) => [], (v) => v);
    } catch (_) {
      return;
    }

    if (!mounted || restoredPath.isEmpty) {
      _pendingRestoreCategoryId = null;
      _pendingRestoreToParent = false;
      return;
    }

    final shouldStepBackFromLeaf = restoreToParent && restoredPath.length > 1;
    final restoredUiPath = shouldStepBackFromLeaf
        ? restoredPath.sublist(0, restoredPath.length - 1)
        : restoredPath;

    if (!mounted) {
      _pendingRestoreCategoryId = null;
      _pendingRestoreToParent = false;
      return;
    }

    if (restoredUiPath.isNotEmpty &&
        _isSameCategoryPath(_breadcrumb, restoredUiPath) &&
        _selectedCategory?.id == restoredUiPath.last.id &&
        !_showBranchJobs &&
        _filterIncludedCategoryIds.isEmpty &&
        _filterExcludedCategoryIds.isEmpty) {
      _pendingRestoreCategoryId = null;
      _pendingRestoreToParent = false;
      return;
    }

    for (final item in restoredUiPath) {
      if (!item.isLeaf) {
        await _ensureChildrenLoaded(parentId: item.id);
      }
    }

    setState(() {
      _breadcrumb = restoredUiPath;
      _selectedCategory = restoredUiPath.isEmpty ? null : restoredUiPath.last;
      _showBranchJobs = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    _pendingRestoreCategoryId = null;
    _pendingRestoreToParent = false;
  }

  bool _isSameCategoryPath(List<JobCategory> a, List<JobCategory> b) {
    if (a.length != b.length) {
      return false;
    }

    for (var index = 0; index < a.length; index++) {
      if (a[index].id != b[index].id) {
        return false;
      }
    }

    return true;
  }

  List<JobCategory> get _visibleCategories {
    final key = _categoryCacheKey(_selectedCategory?.id);
    return _childrenByParent[key] ?? const <JobCategory>[];
  }

  bool get _isLeafLevel {
    return _selectedCategory != null && _selectedCategory!.isLeaf;
  }

  bool get _isPostFlow {
    if (_breadcrumb.isEmpty) {
      return false;
    }

    return _breadcrumb.first.action == CategoryAction.post;
  }

  bool get _isAdsMode {
    return (_isLeafLevel && !_isPostFlow) || _showBranchJobs;
  }

  Set<String> get _filterIncludedLeafIds {
    final result = <String>{};
    for (final id in _filterIncludedCategoryIds) {
      final leaves = _leafDescendantsByCategory[id];
      if (leaves != null && leaves.isNotEmpty) {
        result.addAll(leaves.map((c) => c.id));
      } else {
        result.add(id);
      }
    }
    return result;
  }

  Set<String> get _filterExcludedLeafIds {
    final result = <String>{};
    for (final id in _filterExcludedCategoryIds) {
      final leaves = _leafDescendantsByCategory[id];
      if (leaves != null && leaves.isNotEmpty) {
        result.addAll(leaves.map((c) => c.id));
      } else {
        result.add(id);
      }
    }
    return result;
  }

  void _resetJobsFilters() {
    setState(() {
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
      _filterDistanceKm = null;
      _priceFrom = null;
      _priceTo = null;
      _jobTypes = {};
      _sortBy = _sortNewest;
    });
    context.read<JobsListBloc>().add(
      const jobs_event.ChangeJobsSortBy(_sortNewest),
    );
    context.read<JobsListBloc>().add(const jobs_event.JobsFiltersChanged());
  }

  void _showJobsFilterSheet() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _JobsFilterSheet(
        l10n: l10n,
        priceFrom: _priceFrom,
        priceTo: _priceTo,
        jobTypes: _jobTypes,
        onApply: (priceFrom, priceTo, jobTypes) {
          setState(() {
            _priceFrom = priceFrom;
            _priceTo = priceTo;
            _jobTypes = jobTypes;
          });
          context.read<JobsListBloc>().add(
            jobs_event.JobsFiltersChanged(
              priceFrom: priceFrom,
              priceTo: priceTo,
              jobTypes: jobTypes.toList(),
            ),
          );
          Navigator.of(ctx).pop();
        },
        onReset: () {
          setState(() {
            _priceFrom = null;
            _priceTo = null;
            _jobTypes = {};
          });
          context.read<JobsListBloc>().add(
            const jobs_event.JobsFiltersChanged(),
          );
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  void _handleSelectCategory(JobCategory category) {
    unawaited(_handleSelectCategoryAsync(category));
  }

  bool _ensureAuthenticatedForPosting() {
    final isAuthenticated = context.read<AuthBloc>().state is AuthAuthenticated;
    if (!isAuthenticated) {
      context.go(RouteNames.profile);
      return false;
    }
    return true;
  }

  Future<void> _handleSelectCategoryAsync(JobCategory category) async {
    final nextBreadcrumb = [..._breadcrumb, category];
    final isPostFlow = nextBreadcrumb.first.action == CategoryAction.post;
    final isLeaf = category.isLeaf;

    if (isPostFlow && nextBreadcrumb.length == 1) {
      if (!_ensureAuthenticatedForPosting()) {
        return;
      }
      context.push('/jobs/post');
      return;
    }

    setState(() {
      _selectedCategory = category;
      _breadcrumb = nextBreadcrumb;
      _showBranchJobs = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    if (!isLeaf) {
      await _loadChildrenForSelection(category.id);
      return;
    }

    if (isPostFlow) {
      if (!_ensureAuthenticatedForPosting()) {
        return;
      }
      context.push(
        '/jobs/post?categoryId=${Uri.encodeComponent(category.id)}&categoryName=${Uri.encodeComponent(category.name)}',
      );
      return;
    }

    final categoryIds = _resolveEquivalentLeafCategoryIds(nextBreadcrumb);
    if (categoryIds.length <= 1) {
      context.read<JobsListBloc>().add(
        jobs_event.SelectJobsCategory(category.id),
      );
      return;
    }

    context.read<JobsListBloc>().add(
      jobs_event.SelectJobsCategories(categoryIds),
    );
  }

  void _handleSelectBreadcrumb(int index) {
    unawaited(_handleSelectBreadcrumbAsync(index));
  }

  Future<void> _handleSelectBreadcrumbAsync(int index) async {
    if (index < 0 || index >= _breadcrumb.length) {
      return;
    }

    final nextBreadcrumb = _breadcrumb.sublist(0, index + 1);
    final targetCategory = nextBreadcrumb.last;
    final isPostFlow = nextBreadcrumb.first.action == CategoryAction.post;
    final isLeaf = targetCategory.isLeaf;

    setState(() {
      _selectedCategory = targetCategory;
      _breadcrumb = nextBreadcrumb;
      _showBranchJobs = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    if (!isLeaf) {
      await _loadChildrenForSelection(targetCategory.id);
    }

    if (!isPostFlow && isLeaf) {
      final categoryIds = _resolveEquivalentLeafCategoryIds(nextBreadcrumb);
      if (categoryIds.length <= 1) {
        context.read<JobsListBloc>().add(
          jobs_event.SelectJobsCategory(targetCategory.id),
        );
      } else {
        context.read<JobsListBloc>().add(
          jobs_event.SelectJobsCategories(categoryIds),
        );
      }
    } else {
      context.read<JobsListBloc>().add(
        const jobs_event.SelectJobsCategory(null),
      );
    }
  }

  void _handleViewBranchJobs() {
    unawaited(_handleViewBranchJobsAsync());
  }

  Future<void> _handleViewBranchJobsAsync() async {
    final category = _selectedCategory;
    if (category == null) {
      return;
    }

    setState(() {
      _showBranchJobs = true;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    final ids = _resolveEquivalentBranchLeafCategoryIds(_breadcrumb);
    if (ids.isEmpty) {
      final fallbackIds = await _resolveFallbackBranchCategoryIds(category);
      if (fallbackIds.isNotEmpty) {
        context.read<JobsListBloc>().add(
          jobs_event.SelectJobsCategories(fallbackIds.toList(growable: false)),
        );
        return;
      }

      context.read<JobsListBloc>().add(
        jobs_event.SelectJobsCategory(category.id),
      );
      return;
    }

    context.read<JobsListBloc>().add(
      jobs_event.SelectJobsCategories(ids.toList(growable: false)),
    );
  }

  void _handleResetSelection() {
    setState(() {
      _selectedCategory = null;
      _breadcrumb = [];
      _showBranchJobs = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    context.read<JobsListBloc>().add(const jobs_event.SelectJobsCategory(null));
  }

  void _showDistanceFilterSheet() {
    final l10n = AppLocalizations.of(context)!;
    final currentLocation = context.read<MapBloc>().state.currentLocation;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _DistanceFilterSheet(
        l10n: l10n,
        initialDistanceKm: _filterDistanceKm ?? 50.0,
        currentLocation: currentLocation,
        onChanged: (km) => setState(() => _filterDistanceKm = km),
        onReset: () {
          setState(() => _filterDistanceKm = null);
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  Future<void> _showStringPicker({
    required String title,
    required List<String> options,
    required String? selected,
    required ValueChanged<String?> onSelected,
    String anyLabel = 'Any',
    List<String>? displayOptions,
  }) async {
    final value = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD6DDE6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 12),
                  child: Text(
                    title,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFD8E2ED)),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _PickerOptionTile(
                        label: anyLabel,
                        isSelected: selected == null,
                        onTap: () => Navigator.of(sheetContext).pop(null),
                        showDivider: options.isNotEmpty,
                      ),
                      ...options.asMap().entries.map(
                        (e) => _PickerOptionTile(
                          label: displayOptions != null ? displayOptions[e.key] : e.value,
                          isSelected: selected == e.value,
                          onTap: () => Navigator.of(sheetContext).pop(e.value),
                          showDivider: e.key < options.length - 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    onSelected(value);
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _showCategoryPicker() {
    if (_isLeafLevel) return;
    final options = _visibleCategories
        .where((c) => c.action != CategoryAction.post)
        .toList();
    if (options.isEmpty) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _CategoryFilterSheet(
        categories: options,
        initialIncluded: _filterIncludedCategoryIds,
        initialExcluded: _filterExcludedCategoryIds,
        onApply: (included, excluded) => setState(() {
          _filterIncludedCategoryIds = included;
          _filterExcludedCategoryIds = excluded;
        }),
      ),
    );
  }

  void _onTabChanged(JobTab tab) {
    if (_activeTab == tab) {
      return;
    }

    // Require auth before switching to "My Jobs"
    if (tab == JobTab.myJobs) {
      final isAuth = context.read<AuthBloc>().state is AuthAuthenticated;
      if (!isAuth) {
        context.go(RouteNames.profile);
        return;
      }
    }

    setState(() {
      _activeTab = tab;
      _selectedCategory = null;
      _breadcrumb = [];
      _showBranchJobs = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
      _filterDistanceKm = null;
      _priceFrom = null;
      _priceTo = null;
      _jobTypes = {};
      _sortBy = _sortNewest;
    });

    context.read<JobsListBloc>().add(
      jobs_event.ChangeJobsTab(
        tab == JobTab.jobs
            ? jobs_event.JobsTab.jobs
            : jobs_event.JobsTab.myJobs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF2E6DA4),
        body: SafeArea(
          child: BlocBuilder<JobsListBloc, JobsListState>(
            buildWhen: (previous, current) =>
                previous.searchQuery != current.searchQuery,
            builder: (context, state) {
              final jobsContent = Container(
                color: const Color(0xFFF1F5FA),
                child: _JobsSection(
                  visibleCategories: _visibleCategories,
                  selectedCategory: _selectedCategory,
                  breadcrumb: _breadcrumb,
                  hasTopBreadcrumbs: _breadcrumb.isNotEmpty,
                  isLeafLevel: _isLeafLevel,
                  isPostFlow: _isPostFlow,
                  isCategoriesLoading: _isCategoriesLoading,
                  isCategoryLevelLoading: _isCategoryLevelLoading,
                  categoriesError: _categoriesError,
                  onSelectCategory: _handleSelectCategory,
                  onViewBranchJobs: _handleViewBranchJobs,
                  searchQuery: state.searchQuery,
                  showBranchJobs: _showBranchJobs,
                  isAdsMode: _isAdsMode,
                  filterIncludedLeafIds: _filterIncludedLeafIds,
                  filterExcludedLeafIds: _filterExcludedLeafIds,
                  filterDistanceKm: _filterDistanceKm,
                  priceActive:
                      _priceFrom != null ||
                      _priceTo != null ||
                      _jobTypes.isNotEmpty,
                  sortBy: _sortBy,
                  onTapCategoryFilter: _showCategoryPicker,
                  onTapDistanceFilter: _showDistanceFilterSheet,
                  onTapPriceFilter: _showJobsFilterSheet,
                  onTapSort: () => _showStringPicker(
                    title: AppLocalizations.of(context)!.commonSortBy,
                    options: const [
                      'Newest',
                      'Oldest',
                      'Price: low to high',
                      'Price: high to low',
                    ],
                    displayOptions: [
                      AppLocalizations.of(context)!.commonSortNewest,
                      AppLocalizations.of(context)!.commonSortOldest,
                      AppLocalizations.of(context)!.commonSortPriceLow,
                      AppLocalizations.of(context)!.commonSortPriceHigh,
                    ],
                    selected: _sortBy,
                    onSelected: (value) {
                      final sort = value ?? _sortNewest;
                      setState(() => _sortBy = sort);
                      context.read<JobsListBloc>().add(
                        jobs_event.ChangeJobsSortBy(sort),
                      );
                    },
                    anyLabel: AppLocalizations.of(context)!.commonSortNewest,
                  ),
                  onTapResetFilters: _resetJobsFilters,
                  onSelectBreadcrumb: _handleSelectBreadcrumb,
                  onResetSelection: _handleResetSelection,
                ),
              );

              final myJobsContent = Container(
                color: const Color(0xFFF1F5FA),
                child: _MyJobsSection(
                  searchQuery: state.searchQuery,
                  filterIncludedLeafIds: _filterIncludedLeafIds,
                  filterExcludedLeafIds: _filterExcludedLeafIds,
                  filterDistanceKm: _filterDistanceKm,
                  priceActive:
                      _priceFrom != null ||
                      _priceTo != null ||
                      _jobTypes.isNotEmpty,
                  sortBy: _sortBy,
                  onTapCategoryFilter: _showCategoryPicker,
                  onTapDistanceFilter: _showDistanceFilterSheet,
                  onTapPriceFilter: _showJobsFilterSheet,
                  onTapSort: () => _showStringPicker(
                    title: AppLocalizations.of(context)!.commonSortBy,
                    options: const [
                      _sortNewest,
                      _sortOldest,
                      _sortPriceAsc,
                      _sortPriceDesc,
                    ],
                    displayOptions: [
                      AppLocalizations.of(context)!.commonSortNewest,
                      AppLocalizations.of(context)!.commonSortOldest,
                      AppLocalizations.of(context)!.commonSortPriceLow,
                      AppLocalizations.of(context)!.commonSortPriceHigh,
                    ],
                    selected: _sortBy,
                    onSelected: (value) {
                      final sort = value ?? _sortNewest;
                      setState(() => _sortBy = sort);
                      context.read<JobsListBloc>().add(
                        jobs_event.ChangeJobsSortBy(sort),
                      );
                    },
                    anyLabel: AppLocalizations.of(context)!.commonSortNewest,
                  ),
                  onTapResetFilters: _resetJobsFilters,
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _JobsTabs(activeTab: _activeTab, onChanged: _onTabChanged),
                  Expanded(
                    child: _activeTab == JobTab.myJobs
                        ? myJobsContent
                        : jobsContent,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _categoryCacheKey(String? parentId) {
    return parentId ?? _rootCategoryCacheKey;
  }

  List<String> _resolveEquivalentLeafCategoryIds(List<JobCategory> breadcrumb) {
    if (breadcrumb.isEmpty) {
      return const <String>[];
    }

    final leaf = breadcrumb.last;
    if (leaf.children.isNotEmpty) {
      return const <String>[];
    }

    final targetKey = _jobCategoryPathKey(breadcrumb);
    if (targetKey.isEmpty) {
      return <String>[leaf.id];
    }

    final ids = <String>{};
    final roots =
        _childrenByParent[_rootCategoryCacheKey] ?? const <JobCategory>[];
    for (final root in roots) {
      _collectLeafIdsByPathKey(
        node: root,
        path: <JobCategory>[root],
        targetKey: targetKey,
        output: ids,
      );
    }

    if (ids.isEmpty) {
      return <String>[leaf.id];
    }

    return ids.toList(growable: false);
  }

  Set<String> _resolveEquivalentBranchLeafCategoryIds(
    List<JobCategory> breadcrumb,
  ) {
    if (breadcrumb.isEmpty) {
      return <String>{};
    }

    final branchKey = _jobCategoryPathKey(breadcrumb);
    final matchAllLeaves = branchKey.isEmpty;

    final ids = <String>{};
    final roots =
        _childrenByParent[_rootCategoryCacheKey] ?? const <JobCategory>[];
    for (final root in roots) {
      _collectLeafIdsByPathPrefix(
        node: root,
        path: <JobCategory>[root],
        branchKey: branchKey,
        matchAllLeaves: matchAllLeaves,
        output: ids,
      );
    }

    return ids;
  }

  void _collectLeafIdsByPathKey({
    required JobCategory node,
    required List<JobCategory> path,
    required String targetKey,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (_jobCategoryPathKey(path) == targetKey) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectLeafIdsByPathKey(
        node: child,
        path: <JobCategory>[...path, child],
        targetKey: targetKey,
        output: output,
      );
    }
  }

  void _collectLeafIdsByPathPrefix({
    required JobCategory node,
    required List<JobCategory> path,
    required String branchKey,
    required bool matchAllLeaves,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (matchAllLeaves) {
        output.add(node.id);
        return;
      }

      final key = _jobCategoryPathKey(path);
      if (key == branchKey || key.startsWith('$branchKey > ')) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectLeafIdsByPathPrefix(
        node: child,
        path: <JobCategory>[...path, child],
        branchKey: branchKey,
        matchAllLeaves: matchAllLeaves,
        output: output,
      );
    }
  }

  Future<Set<String>> _resolveFallbackBranchCategoryIds(
    JobCategory selectedCategory,
  ) async {
    final ids = <String>{};

    final parentId = selectedCategory.parentId;
    if (parentId != null) {
      await _loadChildrenForSelection(parentId);
      final siblings =
          _childrenByParent[_categoryCacheKey(parentId)] ??
          const <JobCategory>[];
      for (final sibling in siblings) {
        if (sibling.isLeaf) {
          ids.add(sibling.id);
          continue;
        }

        final leaves = await _ensureLeafDescendantsLoaded(sibling.id);
        ids.addAll(leaves.map((item) => item.id));
      }
      return ids;
    }

    final roots =
        _childrenByParent[_rootCategoryCacheKey] ?? const <JobCategory>[];
    for (final root in roots) {
      if (root.isLeaf) {
        ids.add(root.id);
        continue;
      }

      final leaves = await _ensureLeafDescendantsLoaded(root.id);
      ids.addAll(leaves.map((item) => item.id));
    }

    return ids;
  }

  String _jobCategoryPathKey(List<JobCategory> path) {
    if (path.isEmpty) {
      return '';
    }

    return path
        .skip(1)
        .map(
          (item) =>
              item.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' '),
        )
        .where((name) => name.isNotEmpty)
        .join(' > ');
  }

  Future<List<JobCategory>> _ensureChildrenLoaded({
    required String? parentId,
    bool force = false,
  }) async {
    final key = _categoryCacheKey(parentId);
    if (!force && _childrenByParent.containsKey(key)) {
      return _childrenByParent[key] ?? const <JobCategory>[];
    }

    final childrenResult = await getIt<GetJobCategoryChildrenUseCase>()(
      GetJobCategoryChildrenParams(parentId: parentId),
    );
    final categories = childrenResult.fold<List<JobCategory>>(
      (_) => [],
      (v) => v,
    );

    if (mounted) {
      setState(() {
        _childrenByParent[key] = categories;
      });
    } else {
      _childrenByParent[key] = categories;
    }

    return categories;
  }

  Future<void> _loadChildrenForSelection(String parentId) async {
    if (_childrenByParent.containsKey(_categoryCacheKey(parentId))) {
      return;
    }

    if (mounted) {
      setState(() {
        _isCategoryLevelLoading = true;
      });
    }

    try {
      await _ensureChildrenLoaded(parentId: parentId);
    } finally {
      if (mounted) {
        setState(() {
          _isCategoryLevelLoading = false;
        });
      }
    }
  }

  Future<List<JobCategory>> _ensureLeafDescendantsLoaded(
    String categoryId,
  ) async {
    if (_leafDescendantsByCategory.containsKey(categoryId)) {
      return _leafDescendantsByCategory[categoryId] ?? const <JobCategory>[];
    }

    final leavesResult = await getIt<GetJobLeafCategoriesUseCase>()(categoryId);
    final leaves = leavesResult.fold<List<JobCategory>>((_) => [], (v) => v);

    if (mounted) {
      setState(() {
        _leafDescendantsByCategory[categoryId] = leaves;
      });
    } else {
      _leafDescendantsByCategory[categoryId] = leaves;
    }

    return leaves;
  }
}

class _JobsTabs extends StatelessWidget {
  final JobTab activeTab;
  final ValueChanged<JobTab> onChanged;

  const _JobsTabs({required this.activeTab, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF2E6DA4),
      child: SizedBox(
        height: 54,
        child: Row(
          children: [
            Expanded(
              child: _TabButton(
                label: AppLocalizations.of(context)!.jobsTabJobs,
                isActive: activeTab == JobTab.jobs,
                onTap: () => onChanged(JobTab.jobs),
              ),
            ),
            Expanded(
              child: _TabButton(
                label: AppLocalizations.of(context)!.jobsTabMyJobs,
                isActive: activeTab == JobTab.myJobs,
                onTap: () => onChanged(JobTab.myJobs),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: Center(
          child: Text(
            label,
            style: AdaptiveFonts.icebergLike(
              text: label,
              fontSize: 22,
              color: Colors.white.withValues(alpha: isActive ? 1.0 : 0.45),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _JobsSection extends StatelessWidget {
  final List<JobCategory> visibleCategories;
  final JobCategory? selectedCategory;
  final List<JobCategory> breadcrumb;
  final bool isLeafLevel;
  final bool isPostFlow;
  final bool isCategoriesLoading;
  final bool isCategoryLevelLoading;
  final String? categoriesError;
  final ValueChanged<JobCategory> onSelectCategory;
  final VoidCallback onViewBranchJobs;
  final String searchQuery;
  final bool hasTopBreadcrumbs;
  final bool showBranchJobs;
  final bool isAdsMode;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final bool priceActive;
  final String sortBy;
  final VoidCallback onTapCategoryFilter;
  final VoidCallback onTapDistanceFilter;
  final VoidCallback onTapPriceFilter;
  final VoidCallback onTapSort;
  final VoidCallback onTapResetFilters;
  final ValueChanged<int> onSelectBreadcrumb;
  final VoidCallback onResetSelection;

  const _JobsSection({
    required this.visibleCategories,
    required this.selectedCategory,
    required this.breadcrumb,
    required this.isLeafLevel,
    required this.isPostFlow,
    required this.isCategoriesLoading,
    required this.isCategoryLevelLoading,
    required this.categoriesError,
    required this.onSelectCategory,
    required this.onViewBranchJobs,
    required this.searchQuery,
    required this.hasTopBreadcrumbs,
    required this.showBranchJobs,
    required this.isAdsMode,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.priceActive,
    required this.sortBy,
    required this.onTapCategoryFilter,
    required this.onTapDistanceFilter,
    required this.onTapPriceFilter,
    required this.onTapSort,
    required this.onTapResetFilters,
    required this.onSelectBreadcrumb,
    required this.onResetSelection,
  });

  @override
  Widget build(BuildContext context) {
    if (isCategoriesLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (categoriesError != null && visibleCategories.isEmpty) {
      return _JobsStatusText(categoriesError!);
    }

    if (!isAdsMode) {
      final isRootScreen = selectedCategory == null && !showBranchJobs;

      return LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: isRootScreen
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (breadcrumb.isNotEmpty)
                    _BreadcrumbsRow(
                      breadcrumb: breadcrumb,
                      onSelectBreadcrumb: onSelectBreadcrumb,
                      onResetSelection: onResetSelection,
                    ),
                  const SizedBox(height: 8),
                  _JobsHeader(
                    title: isPostFlow
                        ? AppLocalizations.of(context)!.jobsPostModeTitle
                        : AppLocalizations.of(context)!.jobsBrowseModeTitle,
                    subtitle: isPostFlow
                        ? AppLocalizations.of(context)!.jobsPostCategorySubtitle
                        : AppLocalizations.of(
                            context,
                          )!.jobsBrowseCategorySubtitle,
                  ),
                  const SizedBox(height: 12),
                  if (!isRootScreen)
                    _PaddedJobsSearchBar(initialValue: searchQuery),
                  if (hasTopBreadcrumbs &&
                      !isPostFlow &&
                      !showBranchJobs &&
                      !isLeafLevel)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: onViewBranchJobs,
                          icon: const Icon(Icons.list_alt_rounded),
                          label: Text(
                            AppLocalizations.of(
                              context,
                            )!.commonViewAllInSection,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (!showBranchJobs)
                    _CategorySection(
                      categories: visibleCategories,
                      isLeafLevel: isLeafLevel,
                      isLevelLoading: isCategoryLevelLoading,
                      onSelectCategory: onSelectCategory,
                    ),
                  if ((isLeafLevel && !isPostFlow) || showBranchJobs)
                    _JobsFeed(
                      filterIncludedLeafIds: filterIncludedLeafIds,
                      filterExcludedLeafIds: filterExcludedLeafIds,
                      filterDistanceKm: filterDistanceKm,
                      sortBy: sortBy,
                    ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              _FeedScrollWrapper(
                padding: const EdgeInsets.only(bottom: 88),
                builder: (scrollController) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    if (breadcrumb.isNotEmpty)
                      _BreadcrumbsRow(
                        breadcrumb: breadcrumb,
                        onSelectBreadcrumb: onSelectBreadcrumb,
                        onResetSelection: onResetSelection,
                      ),
                    const SizedBox(height: 10),
                    _PaddedJobsSearchBar(initialValue: searchQuery),
                    const SizedBox(height: 10),
                    _JobsFiltersBar(
                      categoryActive:
                          filterIncludedLeafIds.isNotEmpty ||
                          filterExcludedLeafIds.isNotEmpty,
                      showCategoryFilter: !isLeafLevel,
                      distanceActive: filterDistanceKm != null,
                      priceActive: priceActive,
                      sortBy: sortBy,
                      onTapCategory: onTapCategoryFilter,
                      onTapDistance: onTapDistanceFilter,
                      onTapPrice: onTapPriceFilter,
                      onTapReset: onTapResetFilters,
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          color: const Color(0xFFC5C5C5),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (hasTopBreadcrumbs &&
                        !isPostFlow &&
                        !showBranchJobs &&
                        !isLeafLevel)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: onViewBranchJobs,
                            icon: const Icon(Icons.list_alt_rounded),
                            label: Text(
                              AppLocalizations.of(
                                context,
                              )!.commonViewAllInSection,
                            ),
                          ),
                        ),
                      ),
                    if (hasTopBreadcrumbs &&
                        !isPostFlow &&
                        !showBranchJobs &&
                        !isLeafLevel)
                      const SizedBox(height: 6),
                    if (!showBranchJobs)
                      _CategorySection(
                        categories: visibleCategories,
                        isLeafLevel: isLeafLevel,
                        isLevelLoading: isCategoryLevelLoading,
                        onSelectCategory: onSelectCategory,
                      ),
                    if ((isLeafLevel && !isPostFlow) || showBranchJobs)
                      _JobsFeed(
                        scrollController: scrollController,
                        filterIncludedLeafIds: filterIncludedLeafIds,
                        filterExcludedLeafIds: filterExcludedLeafIds,
                        filterDistanceKm: filterDistanceKm,
                        sortBy: sortBy,
                      ),
                  ],
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: SafeArea(
                  minimum: const EdgeInsets.only(bottom: 4),
                  child: _FloatingSortButton(
                    isActive: sortBy != 'Newest',
                    onTap: onTapSort,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _JobsHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _JobsHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: AdaptiveFonts.copseLike(
              fontSize: 30,
              color: const Color(0xFF3473B1),
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: GoogleFonts.balsamiqSans(
              fontSize: 14,
              color: const Color(0xFF696969),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PaddedJobsSearchBar extends StatefulWidget {
  final String initialValue;

  const _PaddedJobsSearchBar({required this.initialValue});

  @override
  State<_PaddedJobsSearchBar> createState() => _PaddedJobsSearchBarState();
}

class _PaddedJobsSearchBarState extends State<_PaddedJobsSearchBar> {
  late final TextEditingController _controller;
  Timer? _searchDebounce;
  String _lastDispatchedQuery = '';
  bool _showClear = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _lastDispatchedQuery = widget.initialValue;
    _showClear = widget.initialValue.isNotEmpty;
  }

  @override
  void didUpdateWidget(covariant _PaddedJobsSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue &&
        widget.initialValue != _controller.text) {
      _controller.text = widget.initialValue;
      _lastDispatchedQuery = widget.initialValue;
      setState(() => _showClear = widget.initialValue.isNotEmpty);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: _controller,
        textInputAction: TextInputAction.search,
        style: AdaptiveFonts.soraLike(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: const Color(0xFF1E3552),
        ),
        decoration: InputDecoration(
          hintText: AppLocalizations.of(context)!.jobsSearchHint,
          hintStyle: AdaptiveFonts.soraLike(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: const Color(0xFF7A8EA4),
          ),
          filled: true,
          fillColor: const Color(0xFFF1F5FA),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: Color(0xFF7A8EA4),
          ),
          suffixIcon: _showClear
              ? IconButton(
                  onPressed: () {
                    _controller.clear();
                    setState(() => _showClear = false);
                    _searchDebounce?.cancel();
                    _lastDispatchedQuery = '';
                    context.read<JobsListBloc>().add(
                      jobs_event.SearchJobsQueryChanged(''),
                    );
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF7A8EA4),
                  ),
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8E2ED), width: 1.0),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
        onChanged: (value) {
          setState(() => _showClear = value.isNotEmpty);
          _searchDebounce?.cancel();
          _searchDebounce = Timer(const Duration(milliseconds: 320), () {
            if (!mounted) return;
            if (value == _lastDispatchedQuery) return;
            _lastDispatchedQuery = value;
            context.read<JobsListBloc>().add(
              jobs_event.SearchJobsQueryChanged(value),
            );
          });
        },
      ),
    );
  }
}

class _BreadcrumbsRow extends StatefulWidget {
  final List<JobCategory> breadcrumb;
  final ValueChanged<int> onSelectBreadcrumb;
  final VoidCallback onResetSelection;

  const _BreadcrumbsRow({
    required this.breadcrumb,
    required this.onSelectBreadcrumb,
    required this.onResetSelection,
  });

  @override
  State<_BreadcrumbsRow> createState() => _BreadcrumbsRowState();
}

class _BreadcrumbsRowState extends State<_BreadcrumbsRow> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollToEnd();
  }

  @override
  void didUpdateWidget(covariant _BreadcrumbsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final didPathChange =
        oldWidget.breadcrumb.length != widget.breadcrumb.length ||
        (oldWidget.breadcrumb.isNotEmpty &&
            widget.breadcrumb.isNotEmpty &&
            oldWidget.breadcrumb.last.id != widget.breadcrumb.last.id);
    if (didPathChange) {
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      _BreadcrumbNode(
        label: AppLocalizations.of(context)!.jobsBreadcrumb,
        isRoot: true,
        onTap: widget.onResetSelection,
      ),
    ];

    for (var index = 0; index < widget.breadcrumb.length; index++) {
      items.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Icon(
            Icons.arrow_forward_ios_rounded,
            size: 13,
            color: Color(0xFF8A96A8),
          ),
        ),
      );
      items.add(
        _BreadcrumbNode(
          label: widget.breadcrumb[index].name,
          isRoot: false,
          onTap: () => widget.onSelectBreadcrumb(index),
        ),
      );
    }

    return Container(
      width: double.infinity,
      color: const Color(0xFFF1F5FA),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        child: Row(children: items),
      ),
    );
  }
}

class _BreadcrumbNode extends StatelessWidget {
  final String label;
  final bool isRoot;
  final VoidCallback onTap;

  const _BreadcrumbNode({
    required this.label,
    required this.isRoot,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isRoot ? PickerPalette.base : null,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isRoot ? PickerPalette.base : const Color(0xFFC5C5C5),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.balsamiqSans(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isRoot ? Colors.white : const Color(0xFF3F5067),
          ),
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final List<JobCategory> categories;
  final bool isLeafLevel;
  final bool isLevelLoading;
  final Function(JobCategory) onSelectCategory;

  const _CategorySection({
    required this.categories,
    required this.isLeafLevel,
    required this.isLevelLoading,
    required this.onSelectCategory,
  });

  @override
  Widget build(BuildContext context) {
    if (isLevelLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.3),
          ),
        ),
      );
    }

    if (categories.isEmpty) {
      if (isLeafLevel) {
        return const SizedBox.shrink();
      }

      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(AppLocalizations.of(context)!.jobsNoCategories),
      );
    }

    if (isLeafLevel) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.3,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final category = categories[index];
            return JobCategoryChip(
              category: category,
              colorIndex: index,
              onTap: () => onSelectCategory(category),
            );
          },
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: categories
            .asMap()
            .entries
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: JobCategoryCard(
                  category: entry.value,
                  colorIndex: entry.key,
                  onTap: () => onSelectCategory(entry.value),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _MyJobsSection extends StatelessWidget {
  final String searchQuery;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final bool priceActive;
  final String sortBy;
  final VoidCallback onTapCategoryFilter;
  final VoidCallback onTapDistanceFilter;
  final VoidCallback onTapPriceFilter;
  final VoidCallback onTapSort;
  final VoidCallback onTapResetFilters;

  const _MyJobsSection({
    required this.searchQuery,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.priceActive,
    required this.sortBy,
    required this.onTapCategoryFilter,
    required this.onTapDistanceFilter,
    required this.onTapPriceFilter,
    required this.onTapSort,
    required this.onTapResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        _PaddedJobsSearchBar(initialValue: searchQuery),
        const SizedBox(height: 10),
        _JobsFiltersBar(
          categoryActive:
              filterIncludedLeafIds.isNotEmpty ||
              filterExcludedLeafIds.isNotEmpty,
          showCategoryFilter: false,
          distanceActive: filterDistanceKm != null,
          priceActive: priceActive,
          sortBy: sortBy,
          onTapCategory: onTapCategoryFilter,
          onTapDistance: onTapDistanceFilter,
          onTapPrice: onTapPriceFilter,
          onTapReset: onTapResetFilters,
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              color: const Color(0xFFC5C5C5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Stack(
            children: [
              _FeedScrollWrapper(
                padding: const EdgeInsets.only(bottom: 88),
                builder: (scrollController) => _MyJobsFeed(
                  scrollController: scrollController,
                  filterIncludedLeafIds: filterIncludedLeafIds,
                  filterExcludedLeafIds: filterExcludedLeafIds,
                  filterDistanceKm: filterDistanceKm,
                  sortBy: sortBy,
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: SafeArea(
                  minimum: const EdgeInsets.only(bottom: 4),
                  child: _FloatingSortButton(
                    isActive: sortBy != 'Newest',
                    onTap: onTapSort,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _JobsFiltersBar extends StatelessWidget {
  final bool categoryActive;
  final bool showCategoryFilter;
  final bool distanceActive;
  final bool priceActive;
  final String sortBy;
  final VoidCallback onTapCategory;
  final VoidCallback onTapDistance;
  final VoidCallback onTapPrice;
  final VoidCallback onTapReset;

  const _JobsFiltersBar({
    required this.categoryActive,
    this.showCategoryFilter = true,
    required this.distanceActive,
    required this.priceActive,
    required this.sortBy,
    required this.onTapCategory,
    required this.onTapDistance,
    required this.onTapPrice,
    required this.onTapReset,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (showCategoryFilter)
                      _FilterPill(
                        label: AppLocalizations.of(
                          context,
                        )!.commonCategory.toUpperCase(),
                        isActive: categoryActive,
                        onTap: onTapCategory,
                      ),
                    _FilterPill(
                      label: AppLocalizations.of(
                        context,
                      )!.commonDistance.toUpperCase(),
                      isActive: distanceActive,
                      onTap: onTapDistance,
                    ),
                    _FilterPill(
                      label: AppLocalizations.of(
                        context,
                      )!.commonPrice.toUpperCase(),
                      isActive: priceActive,
                      onTap: onTapPrice,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                children: [
                  _FilterIconButton(
                    icon: Icons.refresh,
                    isActive:
                        categoryActive ||
                        distanceActive ||
                        priceActive ||
                        sortBy != 'Newest',
                    onTap: onTapReset,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FloatingSortButton extends StatelessWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _FloatingSortButton({required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Ink(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? const Color(0xFF2C6297) : const Color(0xFF3473B1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(Icons.swap_vert, color: Colors.white, size: 26),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isActive ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: AdaptiveFonts.soraLike(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isActive ? Colors.white : const Color(0xFF60778F),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterIconButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterIconButton({
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive
          ? const Color(0xFF2E6DA4).withValues(alpha: 0.12)
          : const Color(0xFFF1F5FA),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isActive ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 17,
            color: isActive ? const Color(0xFF2E6DA4) : const Color(0xFF60778F),
          ),
        ),
      ),
    );
  }
}

class _PickerOptionTile extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool showDivider;

  const _PickerOptionTile({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF2E6DA4)
                          : const Color(0xFF1E3552),
                    ),
                  ),
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: Color(0xFF2E6DA4),
                  ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: Color(0xFFEDF1F7),
          ),
      ],
    );
  }
}

class _FeedScrollWrapper extends StatefulWidget {
  final EdgeInsets padding;
  final Widget Function(ScrollController) builder;
  const _FeedScrollWrapper({required this.padding, required this.builder});
  @override
  State<_FeedScrollWrapper> createState() => _FeedScrollWrapperState();
}

class _FeedScrollWrapperState extends State<_FeedScrollWrapper> {
  final ScrollController _controller = ScrollController();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    padding: widget.padding,
    child: widget.builder(_controller),
  );
}

class _JobsFeed extends StatefulWidget {
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final String sortBy;
  final ScrollController? scrollController;

  const _JobsFeed({
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    this.filterDistanceKm,
    required this.sortBy,
    this.scrollController,
  });

  @override
  State<_JobsFeed> createState() => _JobsFeedState();
}

class _JobsFeedState extends State<_JobsFeed> {
  static const int _pageSize = 15;
  int _visibleCount = _pageSize;
  int _totalCount = 0;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController?.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(_JobsFeed old) {
    super.didUpdateWidget(old);
    if (old.filterIncludedLeafIds != widget.filterIncludedLeafIds ||
        old.filterExcludedLeafIds != widget.filterExcludedLeafIds ||
        old.filterDistanceKm != widget.filterDistanceKm ||
        old.sortBy != widget.sortBy) {
      _visibleCount = _pageSize;
    }
    if (old.scrollController != widget.scrollController) {
      old.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore) return;
    if (widget.scrollController == null || !widget.scrollController!.hasClients)
      return;
    final pos = widget.scrollController!.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      if (_visibleCount < _totalCount) {
        _isLoadingMore = true;
        setState(() => _visibleCount += _pageSize);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _isLoadingMore = false;
        });
      } else {
        final bloc = context.read<JobsListBloc>();
        if (bloc.state.hasMore && !bloc.state.isLoadingMore) {
          bloc.add(const jobs_event.LoadMoreJobs());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<JobsListBloc, JobsListState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.isLoadingMore != current.isLoadingMore ||
          previous.errorMessage != current.errorMessage ||
          previous.jobs != current.jobs,
      builder: (context, state) {
        if (state.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (state.errorMessage != null &&
            state.errorMessage!.isNotEmpty &&
            state.jobs.isEmpty) {
          return _JobsStatusText(state.errorMessage!);
        }

        final userLocation = context.read<MapBloc>().state.currentLocation;
        final allVisible = _applyJobFiltersAndSort(
          jobs: state.jobs,
          filterIncludedLeafIds: widget.filterIncludedLeafIds,
          filterExcludedLeafIds: widget.filterExcludedLeafIds,
          filterDistanceKm: widget.filterDistanceKm,
          userLocation: userLocation,
          sortBy: widget.sortBy,
        );

        if (allVisible.isEmpty && !state.isLoadingMore) {
          return _JobsStatusText(AppLocalizations.of(context)!.jobsNoJobsFound);
        }

        _totalCount = allVisible.length;
        final displayed = widget.scrollController != null
            ? allVisible.take(_visibleCount).toList()
            : allVisible;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _JobsList(jobs: displayed),
            if (widget.scrollController != null &&
                _visibleCount < allVisible.length)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (state.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (state.errorMessage != null && state.errorMessage!.isNotEmpty && !state.isLoadingMore)
              _PaginationErrorWidget(
                message: state.errorMessage!,
                onRetry: () => context.read<JobsListBloc>().add(
                  const jobs_event.LoadMoreJobs(),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MyJobsFeed extends StatefulWidget {
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final String sortBy;
  final ScrollController? scrollController;

  const _MyJobsFeed({
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    this.filterDistanceKm,
    required this.sortBy,
    this.scrollController,
  });

  @override
  State<_MyJobsFeed> createState() => _MyJobsFeedState();
}

class _MyJobsFeedState extends State<_MyJobsFeed> {
  static const int _pageSize = 15;
  int _visibleCount = _pageSize;
  int _totalCount = 0;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController?.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(_MyJobsFeed old) {
    super.didUpdateWidget(old);
    if (old.filterIncludedLeafIds != widget.filterIncludedLeafIds ||
        old.filterExcludedLeafIds != widget.filterExcludedLeafIds ||
        old.filterDistanceKm != widget.filterDistanceKm ||
        old.sortBy != widget.sortBy) {
      _visibleCount = _pageSize;
    }
    if (old.scrollController != widget.scrollController) {
      old.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore) return;
    if (widget.scrollController == null || !widget.scrollController!.hasClients)
      return;
    final pos = widget.scrollController!.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      if (_visibleCount < _totalCount) {
        _isLoadingMore = true;
        setState(() => _visibleCount += _pageSize);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _isLoadingMore = false;
        });
      } else {
        final bloc = context.read<JobsListBloc>();
        if (bloc.state.hasMore && !bloc.state.isLoadingMore) {
          bloc.add(const jobs_event.LoadMoreJobs());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<JobsListBloc, JobsListState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.isLoadingMore != current.isLoadingMore ||
          previous.errorMessage != current.errorMessage ||
          previous.jobs != current.jobs,
      builder: (context, state) {
        if (state.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (state.errorMessage != null &&
            state.errorMessage!.isNotEmpty &&
            state.jobs.isEmpty) {
          return _JobsStatusText(state.errorMessage!);
        }

        final userLocation2 = context.read<MapBloc>().state.currentLocation;
        final allVisible = _applyJobFiltersAndSort(
          jobs: state.jobs,
          filterIncludedLeafIds: widget.filterIncludedLeafIds,
          filterExcludedLeafIds: widget.filterExcludedLeafIds,
          filterDistanceKm: widget.filterDistanceKm,
          userLocation: userLocation2,
          sortBy: widget.sortBy,
        );

        if (allVisible.isEmpty && !state.isLoadingMore) {
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.55,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.work_outline,
                    size: 48,
                    color: Color(0xFF7B8BA0),
                  ),
                  const SizedBox(height: 12),
                  _JobsStatusText(AppLocalizations.of(context)!.jobsNoJobsYet),
                ],
              ),
            ),
          );
        }

        _totalCount = allVisible.length;
        final displayed = widget.scrollController != null
            ? allVisible.take(_visibleCount).toList()
            : allVisible;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _JobsList(jobs: displayed),
            if (widget.scrollController != null &&
                _visibleCount < allVisible.length)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (state.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (state.errorMessage != null && state.errorMessage!.isNotEmpty && !state.isLoadingMore)
              _PaginationErrorWidget(
                message: state.errorMessage!,
                onRetry: () => context.read<JobsListBloc>().add(
                  const jobs_event.LoadMoreJobs(),
                ),
              ),
          ],
        );
      },
    );
  }
}

List<Job> _applyJobFiltersAndSort({
  required List<Job> jobs,
  required Set<String> filterIncludedLeafIds,
  required Set<String> filterExcludedLeafIds,
  required double? filterDistanceKm,
  required Location? userLocation,
  required String sortBy,
}) {
  var filtered = List<Job>.from(jobs);

  if (filterIncludedLeafIds.isNotEmpty) {
    filtered = filtered
        .where((job) => filterIncludedLeafIds.contains(job.categoryId))
        .toList();
  }

  if (filterExcludedLeafIds.isNotEmpty) {
    filtered = filtered
        .where((job) => !filterExcludedLeafIds.contains(job.categoryId))
        .toList();
  }

  if (filterDistanceKm != null && userLocation != null) {
    filtered = filtered.where((job) {
      final lat = job.latitude;
      final lon = job.longitude;
      if (lat == null || lon == null) return false;
      final dist = userLocation.distanceTo(
        Location(latitude: lat, longitude: lon),
      );
      return dist <= filterDistanceKm;
    }).toList();
  }

  return filtered;
}

class _JobsList extends StatelessWidget {
  final List<Job> jobs;

  const _JobsList({required this.jobs});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: jobs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final job = jobs[index];
          final jobLat = job.latitude;
          final jobLon = job.longitude;
          void refresh() {
            context.read<JobsListBloc>().add(const jobs_event.LoadJobs());
          }

          return JobCard(
            job: job,
            onTap: () => context.push('/jobs/${job.id}'),
            onRespondTap: () => context.push('/jobs/${job.id}'),
            onEditTap: () => context.push('/jobs/post?jobId=${job.id}'),
            onRequestLiveTap: () => handleListingRequestLive(
              context: context,
              type: 'job',
              id: job.id.toString(),
              onDone: refresh,
            ),
            onStartLiveTrackingTap: () => handleListingStartApprovedLive(
              context: context,
              type: 'job',
              id: job.id.toString(),
              onDone: refresh,
            ),
            onStopLiveTrackingTap: () => handleListingStopLive(
              context: context,
              type: 'job',
              id: job.id.toString(),
              onDone: refresh,
            ),
            onToggleActiveTap: () => handleListingToggleActive(
              context: context,
              type: 'job',
              id: job.id.toString(),
              currentlyActive: job.status.toUpperCase() == 'ACTIVE',
              onDone: refresh,
            ),
            onDeleteTap: () => handleListingDelete(
              context: context,
              type: 'job',
              id: job.id.toString(),
              onDone: refresh,
            ),
            onMapTap: () {
              if (jobLat != null && jobLon != null) {
                context.go(
                  '/map?lat=${jobLat.toStringAsFixed(6)}&lon=${jobLon.toStringAsFixed(6)}',
                );
                return;
              }

              context.go('/map');
            },
          );
        },
      ),
    );
  }
}

class _JobsStatusText extends StatelessWidget {
  final String text;

  const _JobsStatusText(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Text(
        text,
        style: GoogleFonts.balsamiqSans(
          fontSize: 14,
          color: const Color(0xFF696969),
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _PaginationErrorWidget extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _PaginationErrorWidget({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            style: GoogleFonts.balsamiqSans(
              fontSize: 14,
              color: const Color(0xFF696969),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l10n.commonRetry),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF2E6DA4),
              side: const BorderSide(color: Color(0xFF2E6DA4)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class JobCategoryCard extends StatelessWidget {
  final JobCategory category;
  final int colorIndex;
  final VoidCallback onTap;

  const JobCategoryCard({
    required this.category,
    required this.colorIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 120),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: PickerPalette.gradient(colorIndex),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2E6DA4).withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              category.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.coinyLike(
                text: category.name,
                fontSize: 22,
                color: Colors.white,
                height: 1.1,
              ),
            ),
            if (category.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                category.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AdaptiveFonts.soraLike(
                  text: category.description,
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.80),
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class JobCategoryChip extends StatelessWidget {
  final JobCategory category;
  final int colorIndex;
  final VoidCallback onTap;

  const JobCategoryChip({
    required this.category,
    required this.colorIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: PickerPalette.gradient(colorIndex),
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2E6DA4).withValues(alpha: 0.16),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              category.name,
              style: AdaptiveFonts.coinyLike(
                text: category.name,
                fontSize: 13,
                color: Colors.white,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Jobs filter bottom sheet ────────────────────────────────────────────────

class _JobsFilterSheet extends StatefulWidget {
  const _JobsFilterSheet({
    required this.l10n,
    required this.priceFrom,
    required this.priceTo,
    required this.jobTypes,
    required this.onApply,
    required this.onReset,
  });

  final AppLocalizations l10n;
  final double? priceFrom;
  final double? priceTo;
  final Set<String> jobTypes;
  final void Function(double? priceFrom, double? priceTo, Set<String> jobTypes)
  onApply;
  final VoidCallback onReset;

  @override
  State<_JobsFilterSheet> createState() => _JobsFilterSheetState();
}

class _JobsFilterSheetState extends State<_JobsFilterSheet> {
  late final TextEditingController _priceFromCtrl;
  late final TextEditingController _priceToCtrl;
  late Set<String> _draftJobTypes;

  @override
  void initState() {
    super.initState();
    _priceFromCtrl = TextEditingController(
      text: _formatPrice(widget.priceFrom?.toStringAsFixed(0) ?? ''),
    );
    _priceToCtrl = TextEditingController(
      text: _formatPrice(widget.priceTo?.toStringAsFixed(0) ?? ''),
    );
    _draftJobTypes = Set<String>.from(widget.jobTypes);
    _priceFromCtrl.addListener(() => setState(() {}));
    _priceToCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _priceFromCtrl.dispose();
    _priceToCtrl.dispose();
    super.dispose();
  }

  static String _formatPrice(String digits) {
    final normalized = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (normalized.isEmpty) return '';
    final stripped = normalized.replaceFirst(RegExp(r'^0+'), '');
    final toFormat = stripped.isEmpty ? '0' : stripped;
    final chunks = <String>[];
    for (int end = toFormat.length; end > 0; end -= 3) {
      final start = (end - 3).clamp(0, end);
      chunks.insert(0, toFormat.substring(start, end));
    }
    return chunks.join(',\u202F');
  }

  bool get _hasAny =>
      _draftJobTypes.isNotEmpty ||
      _priceFromCtrl.text.trim().isNotEmpty ||
      _priceToCtrl.text.trim().isNotEmpty;

  void _toggleJobType(String key) {
    setState(() {
      if (_draftJobTypes.contains(key)) {
        _draftJobTypes.remove(key);
      } else {
        _draftJobTypes.add(key);
      }
    });
  }

  void _apply() {
    final rawFrom = _priceFromCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final rawTo = _priceToCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    widget.onApply(
      rawFrom.isEmpty ? null : double.tryParse(rawFrom),
      rawTo.isEmpty ? null : double.tryParse(rawTo),
      Set<String>.from(_draftJobTypes),
    );
  }

  Widget _chip(String key, String label) {
    final isOn = _draftJobTypes.contains(key);
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Material(
        color: isOn ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isOn ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
          ),
        ),
        child: InkWell(
          onTap: () => _toggleJobType(key),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isOn ? Colors.white : const Color(0xFF60778F),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _priceField({
    required TextEditingController ctrl,
    required String hint,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        _JobsPriceFormatter(),
      ],
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
          color: const Color(0xFF7A8EA4),
        ),
        suffixText: 'UZS',
        suffixStyle: AdaptiveFonts.soraLike(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF7A8EA4),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final jobTypeItems = <({String key, String label})>[
      (key: 'emergency', label: l10n.jobsTypeEmergency),
      (key: 'one_time', label: l10n.jobsTypeOneTime),
      (key: 'short_term', label: l10n.jobsTypeShortTerm),
      (key: 'long_term', label: l10n.jobsTypeLongTerm),
      (key: 'hashar', label: l10n.jobsTypeHashar),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6DDE6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                l10n.mapFilterGlobal,
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 16),
            _FilterShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.mapFilterJobType,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    children: jobTypeItems
                        .map((e) => _chip(e.key, e.label))
                        .toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _FilterShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.mapFilterPriceRange,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _priceField(
                          ctrl: _priceFromCtrl,
                          hint: l10n.mapFilterPriceFrom,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _priceField(
                          ctrl: _priceToCtrl,
                          hint: l10n.mapFilterPriceTo,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _apply,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E6DA4),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                l10n.mapFilterApply,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (_hasAny) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: widget.onReset,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF60778F),
                  minimumSize: const Size.fromHeight(48),
                  side: const BorderSide(color: Color(0xFFD8E2ED)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.mapFilterReset,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _FilterShell extends StatelessWidget {
  const _FilterShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class _JobsPriceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue();
    }
    final stripped = digits.replaceFirst(RegExp(r'^0+'), '');
    final toFormat = stripped.isEmpty ? '0' : stripped;
    final chunks = <String>[];
    for (int end = toFormat.length; end > 0; end -= 3) {
      final start = (end - 3).clamp(0, end);
      chunks.insert(0, toFormat.substring(start, end));
    }
    final formatted = chunks.join(',\u202F');
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

// ── Distance filter sheet ────────────────────────────────────────────────────

class _DistanceFilterSheet extends StatefulWidget {
  final AppLocalizations l10n;
  final double initialDistanceKm;
  final Location? currentLocation;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;

  const _DistanceFilterSheet({
    required this.l10n,
    required this.initialDistanceKm,
    required this.currentLocation,
    required this.onChanged,
    required this.onReset,
  });

  @override
  State<_DistanceFilterSheet> createState() => _DistanceFilterSheetState();
}

class _DistanceFilterSheetState extends State<_DistanceFilterSheet> {
  late double _draftDistance;

  @override
  void initState() {
    super.initState();
    _draftDistance = widget.initialDistanceKm;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6DDE6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                l10n.commonDistance,
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 16),
            _JobsSectionShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.mapFilterSearchRadius,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E6DA4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.mapFilterDistanceKm(
                            _draftDistance.round().toString(),
                          ),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF2E6DA4),
                      inactiveTrackColor: const Color(0xFFD8E2ED),
                      thumbColor: const Color(0xFF2E6DA4),
                      overlayColor: const Color(0x1F2E6DA4),
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8,
                      ),
                    ),
                    child: Slider(
                      value: _draftDistance,
                      min: 1,
                      max: 100,
                      divisions: 99,
                      onChanged: (v) {
                        setState(() => _draftDistance = v);
                        widget.onChanged(v);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  _JobsRadiusMiniMap(
                    radiusKm: _draftDistance,
                    currentLocation: widget.currentLocation,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: widget.onReset,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E6DA4),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                l10n.mapFilterReset,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _JobsSectionShell extends StatelessWidget {
  const _JobsSectionShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child: child,
    );
  }
}

class _JobsRadiusMiniMap extends StatefulWidget {
  const _JobsRadiusMiniMap({
    required this.radiusKm,
    required this.currentLocation,
  });

  final double radiusKm;
  final Location? currentLocation;

  @override
  State<_JobsRadiusMiniMap> createState() => _JobsRadiusMiniMapState();
}

class _JobsRadiusMiniMapState extends State<_JobsRadiusMiniMap> {
  GoogleMapController? _ctrl;
  bool _mapReady = false;
  bool _mapCreated = false;
  Animation<double>? _routeAnimation;
  AnimationStatusListener? _animListener;

  LatLng get _center => widget.currentLocation != null
      ? LatLng(
          widget.currentLocation!.latitude,
          widget.currentLocation!.longitude,
        )
      : const LatLng(41.2995, 69.2401);

  double get _zoom {
    const mapHeightPx = 160.0;
    const fillFraction = 0.88;
    const metersPerPxZoom0 = 156543.03392;
    final latRad = _center.latitude * math.pi / 180;
    final cosLat = math.cos(latRad).clamp(0.0001, 1.0);
    final targetDiamPx = mapHeightPx * fillFraction;
    final radiusM = widget.radiusKm.clamp(1.0, 500.0) * 1000.0;
    final z =
        math.log(targetDiamPx * metersPerPxZoom0 * cosLat / (2.0 * radiusM)) /
        math.log(2);
    return z.clamp(3.0, 16.0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null || animation.status == AnimationStatus.completed) {
        _showMap();
        return;
      }
      _routeAnimation = animation;
      _animListener = (AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          _routeAnimation?.removeStatusListener(_animListener!);
          _routeAnimation = null;
          _animListener = null;
          if (mounted) _showMap();
        }
      };
      _routeAnimation!.addStatusListener(_animListener!);
    });
  }

  void _showMap() {
    if (!mounted || _mapReady) return;
    setState(() => _mapReady = true);
  }

  @override
  void didUpdateWidget(_JobsRadiusMiniMap old) {
    super.didUpdateWidget(old);
    if (_ctrl != null && old.radiusKm != widget.radiusKm) {
      _ctrl!.animateCamera(CameraUpdate.newLatLngZoom(_center, _zoom));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 160,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_mapReady)
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _center,
                  zoom: _zoom,
                ),
                mapType: getIt<AppSettingsService>().alwaysSchematicMap
                    ? MapType.normal
                    : MapType.hybrid,
                myLocationEnabled: false,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                zoomGesturesEnabled: false,
                scrollGesturesEnabled: false,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                mapToolbarEnabled: false,
                circles: {
                  Circle(
                    circleId: const CircleId('filter_radius'),
                    center: _center,
                    radius: widget.radiusKm * 1000,
                    fillColor: const Color(0x2D3A7BD5),
                    strokeColor: const Color(0xFF3A7BD5),
                    strokeWidth: 2,
                  ),
                },
                onMapCreated: (c) {
                  _ctrl = c;
                  Future.delayed(const Duration(milliseconds: 400), () {
                    if (mounted) setState(() => _mapCreated = true);
                  });
                },
              ),
            AnimatedOpacity(
              opacity: _mapCreated ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 300),
              child: Container(
                color: const Color(0xFFEFF3F7),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        AppLocalizations.of(context)!.mapLoadingMap,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF5F6F83),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (_animListener != null) {
      _routeAnimation?.removeStatusListener(_animListener!);
    }
    _ctrl?.dispose();
    super.dispose();
  }
}

// ── Category filter sheet ────────────────────────────────────────────────────

class _CategoryFilterSheet extends StatefulWidget {
  final List<JobCategory> categories;
  final Set<String> initialIncluded;
  final Set<String> initialExcluded;
  final void Function(Set<String> included, Set<String> excluded) onApply;

  const _CategoryFilterSheet({
    required this.categories,
    required this.initialIncluded,
    required this.initialExcluded,
    required this.onApply,
  });

  @override
  State<_CategoryFilterSheet> createState() => _CategoryFilterSheetState();
}

class _CategoryFilterSheetState extends State<_CategoryFilterSheet> {
  late Set<String> _included;
  late Set<String> _excluded;

  @override
  void initState() {
    super.initState();
    _included = Set<String>.from(widget.initialIncluded);
    _excluded = Set<String>.from(widget.initialExcluded);
  }

  // neutral → included → excluded → neutral
  void _toggle(String id) {
    setState(() {
      if (_excluded.contains(id)) {
        _excluded.remove(id);
        // back to neutral
      } else if (_included.contains(id)) {
        _included.remove(id);
        _excluded.add(id);
      } else {
        _included.add(id);
      }
    });
    widget.onApply(Set.from(_included), Set.from(_excluded));
  }

  void _doubleTap(String id) {
    // double-tap directly toggles excluded state
    setState(() {
      if (_excluded.contains(id)) {
        _excluded.remove(id);
      } else {
        _included.remove(id);
        _excluded.add(id);
      }
    });
    widget.onApply(Set.from(_included), Set.from(_excluded));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6DDE6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                l10n.commonCategory,
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (int i = 0; i < widget.categories.length; i++) ...[
                      _CategoryFilterRow(
                        category: widget.categories[i],
                        isIncluded: _included.contains(widget.categories[i].id),
                        isExcluded: _excluded.contains(widget.categories[i].id),
                        onTap: () => _toggle(widget.categories[i].id),
                        onDoubleTap: () => _doubleTap(widget.categories[i].id),
                      ),
                      if (i < widget.categories.length - 1)
                        const Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: Color(0xFFEDF1F7),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_included.isNotEmpty || _excluded.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _included.clear();
                      _excluded.clear();
                    });
                    widget.onApply({}, {});
                  },
                  child: Text(
                    l10n.mapFilterReset,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF2E6DA4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryFilterRow extends StatelessWidget {
  final JobCategory category;
  final bool isIncluded;
  final bool isExcluded;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  const _CategoryFilterRow({
    required this.category,
    required this.isIncluded,
    required this.isExcluded,
    required this.onTap,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color textColor = isExcluded
        ? const Color(0xFFD0021B)
        : isIncluded
        ? const Color(0xFF2E6DA4)
        : const Color(0xFF1E3552);

    final Widget? trailing = isIncluded
        ? const Icon(Icons.check_rounded, size: 20, color: Color(0xFF2E6DA4))
        : isExcluded
        ? const Icon(Icons.close_rounded, size: 20, color: Color(0xFFD0021B))
        : null;

    return GestureDetector(
      onDoubleTap: onDoubleTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  category.name,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 14,
                    fontWeight: isIncluded || isExcluded
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: textColor,
                  ),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }
}
