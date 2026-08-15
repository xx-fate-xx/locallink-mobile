import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../shared/utils/listing_owner_action_handler.dart';
import '../../../../shared/widgets/error_widget.dart';
import '../../../../shared/widgets/loading_indicator.dart';
import '../../../../shared/services/picker_hierarchy_cache_service.dart';
import '../../../../shared/domain/category_action.dart';
import '../../../../shared/theme/picker_palette.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../data/models/service_category_model.dart';
import '../../domain/entities/service.dart';
import '../../domain/entities/service_category.dart';
import '../../domain/usecases/get_service_categories_version_usecase.dart';
import '../../domain/usecases/get_service_category_tree_usecase.dart';
import '../../domain/usecases/get_service_category_children_usecase.dart';
import '../../domain/usecases/get_service_leaf_categories_usecase.dart';
import '../../../../core/usecases/usecase.dart';
import '../bloc/services_list_bloc.dart';
import '../bloc/services_list_event.dart';
import '../bloc/services_list_state.dart';
import '../widgets/service_card.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/bloc/map_bloc.dart';
import 'package:locallink/l10n/app_localizations.dart';

enum _ServicesLoadError { timeout, cantLoad }

class ServicesPage extends StatelessWidget {
  const ServicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<ServicesListBloc>(),
      child: const _ServicesView(),
    );
  }
}

class _ServicesView extends StatefulWidget {
  const _ServicesView();

  @override
  State<_ServicesView> createState() => _ServicesViewState();
}

class _ServicesViewState extends State<_ServicesView>
    with WidgetsBindingObserver {
  static const String _rootCategoryCacheKey = '__root__';

  ServicesTab _activeTab = ServicesTab.services;
  Timer? _autoRefreshTimer;
  Duration? _autoRefreshInterval;
  bool _wasTickerEnabled = false;
  bool _hasRequestedInitialServices = false;
  bool _hasLoadedInitialCategories = false;
  String? _lastLoadedLocale;

  bool _hasActivatedOnce = false;
  Future<void>? _categoriesTreeLoadInFlight;
  ServiceCategory? _selectedCategory;
  List<ServiceCategory> _breadcrumb = [];
  final Map<String, List<ServiceCategory>> _childrenByParent =
      <String, List<ServiceCategory>>{};
  final Map<String, List<ServiceCategory>> _leafDescendantsByCategory =
      <String, List<ServiceCategory>>{};
  bool _isCategoriesLoading = true;
  _ServicesLoadError? _categoriesError;
  bool _isCategoryLevelLoading = false;
  bool _showBranchServices = false;
  Set<String> _filterIncludedCategoryIds = {};
  Set<String> _filterExcludedCategoryIds = {};
  double? _filterDistanceKm;
  double? _priceFrom;
  double? _priceTo;
  String? _filterStatus;
  String _sortBy = 'Newest';
  String? _lastResetQuerySignature;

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

    if (canInitialize && !_hasRequestedInitialServices) {
      _hasRequestedInitialServices = true;
      final current = context.read<ServicesListBloc>().state;
      if (!current.hasLoadedOnce && !current.isLoading) {
        context.read<ServicesListBloc>().add(const LoadServices());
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
    final returnToken = uri.queryParameters['returnToken'] ?? '';
    final signature = '${resetToRoot ? '1' : '0'}|$returnToken';
    if (_lastResetQuerySignature != signature) {
      _lastResetQuerySignature = signature;
      if (resetToRoot) {
        _applyRouteRootReset();
      }
    }

    if (canInitialize && !_wasTickerEnabled) {
      if (_hasActivatedOnce && _shouldAutoRefreshServices()) {
        _queueServicesRefresh();
      }
      _hasActivatedOnce = true;
    }
    _wasTickerEnabled = isTickerEnabled;
    _restartAutoRefreshIfNeeded();
  }

  void _applyRouteRootReset() {
    final shouldUpdateState =
        _activeTab != ServicesTab.services ||
        _selectedCategory != null ||
        _breadcrumb.isNotEmpty ||
        _showBranchServices ||
        _filterIncludedCategoryIds.isNotEmpty || _filterExcludedCategoryIds.isNotEmpty ||
        _filterDistanceKm != null ||
        _priceFrom != null ||
        _priceTo != null ||
        _filterStatus != null ||
        _sortBy != 'Newest';

    if (shouldUpdateState && mounted) {
      setState(() {
        _activeTab = ServicesTab.services;
        _selectedCategory = null;
        _breadcrumb = [];
        _showBranchServices = false;
        _filterIncludedCategoryIds = {};
        _filterExcludedCategoryIds = {};
        _filterDistanceKm = null;
        _priceFrom = null;
        _priceTo = null;
        _filterStatus = null;
        _sortBy = 'Newest';
      });
      context.read<ServicesListBloc>().add(const ChangeServicesSortBy('Newest'));
    }

    context.read<ServicesListBloc>().add(const SelectServiceCategory(null));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _shouldAutoRefreshServices()) {
      _queueServicesRefresh();
    }
    if (mounted) {
      _restartAutoRefreshIfNeeded();
    }
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _queueServicesRefresh() {
    if (!mounted) {
      return;
    }

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<ServicesListBloc>().add(const RefreshServices());
    });
  }

  bool _ensureAuthenticatedForPosting() {
    final isAuthenticated = context.read<AuthBloc>().state is AuthAuthenticated;
    if (!isAuthenticated) {
      context.go(RouteNames.profile);
      return false;
    }
    return true;
  }

  void _startAutoRefresh() {
    if (!_shouldAutoRefreshServices()) {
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
      if (!_shouldAutoRefreshServices()) {
        return;
      }
      _queueServicesRefresh();
    });
  }

  bool _shouldAutoRefreshServices() {
    return false;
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

    if (!_shouldAutoRefreshServices()) {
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
    final cachedEntry = await cacheService.read(PickerHierarchyScope.services, locale: locale);
    List<ServiceCategory>? cachedTree;

    if (cachedEntry != null) {
      cachedTree = _tryParseCachedServicesTree(cachedEntry.tree);
      if (cachedTree == null || cachedTree.isEmpty) {
        await cacheService.clear(PickerHierarchyScope.services, locale: locale);
        if (kDebugMode) debugPrint('рџ“¦ services cache: invalid, cleared');
      } else {
        _hydrateCachesFromTree(cachedTree);
        if (mounted) {
          setState(() {
            _isCategoriesLoading = false;
            _categoriesError = null;
          });
        }
        if (kDebugMode) {
          debugPrint(
            'рџ“¦ services cache: hit, roots=${cachedTree.length}, version=${cachedEntry.version}',
          );
        }
      }
    } else {
      if (kDebugMode) debugPrint('рџ“¦ services cache: miss');
    }

    // --- Step 2: Always validate version against server ---
    try {
      String remoteVersion = '';
      try {
        final result = await getIt<GetServiceCategoriesVersionUseCase>()(const NoParams());
        remoteVersion = result.fold((_) => '', (v) => v);
      } catch (e) {
        if (kDebugMode) debugPrint('рџ“¦ services version check failed: $e');
      }

      final versionMatch = cachedEntry != null &&
          remoteVersion.isNotEmpty &&
          cachedEntry.version == remoteVersion;

      if (versionMatch) {
        if (kDebugMode) {
          debugPrint(
            'рџ“¦ services cache: version match=$remoteVersion, skip fetch',
          );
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

      final treeResult = await getIt<GetServiceCategoryTreeUseCase>()(const NoParams())
          .timeout(const Duration(seconds: 12));
      final tree = treeResult.fold<List<ServiceCategory>>((_) => const [], (v) => v);
      if (tree.isEmpty) throw StateError('Services categories tree is empty');

      if (kDebugMode) {
        debugPrint(
          'рџ“¦ services fetch: roots=${tree.length}, version=${remoteVersion.isEmpty ? 'none' : remoteVersion}',
        );
      }

      _hydrateCachesFromTree(tree);

      final effectiveVersion = remoteVersion.isNotEmpty
          ? remoteVersion
          : 'fallback_${tree.length}';

      await cacheService.write(
        scope: PickerHierarchyScope.services,
        locale: locale,
        version: effectiveVersion,
        tree: tree.map((item) => item.toJson()).toList(growable: false).cast<Map<String, dynamic>>(),
      );

      if (!mounted) return;
      setState(() {
        _isCategoriesLoading = false;
        _categoriesError = null;
      });
      if (kDebugMode) debugPrint('рџ“¦ services load timeout');
      if (!mounted) return;
      if (cachedTree != null && cachedTree.isNotEmpty) {
        setState(() => _isCategoriesLoading = false);
      } else {
        setState(() {
          _isCategoriesLoading = false;
          _categoriesError = _ServicesLoadError.timeout;
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('рџ“¦ services load error: $e');
      if (!mounted) return;
      if (cachedTree != null && cachedTree.isNotEmpty) {
        setState(() => _isCategoriesLoading = false);
      } else {
        setState(() {
          _isCategoriesLoading = false;
          _categoriesError = _ServicesLoadError.cantLoad;
        });
      }
    }
  }

  List<ServiceCategory>? _tryParseCachedServicesTree(
    List<Map<String, dynamic>> tree,
  ) {
    try {
      final parsed = tree
          .map(ServiceCategoryModel.fromJson)
          .where((item) => item.id.trim().isNotEmpty)
          .toList(growable: false);
      return parsed.isEmpty ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  void _hydrateCachesFromTree(List<ServiceCategory> roots) {
    final childrenByParent = <String, List<ServiceCategory>>{};
    final leavesByCategory = <String, List<ServiceCategory>>{};

    void addNode(ServiceCategory node, {required String? parentId}) {
      final key = _categoryCacheKey(parentId);
      childrenByParent.putIfAbsent(key, () => <ServiceCategory>[]).add(node);

      for (final child in node.children) {
        addNode(child, parentId: node.id);
      }
    }

    List<ServiceCategory> collectLeaves(ServiceCategory node) {
      if (node.children.isEmpty) {
        final leaves = <ServiceCategory>[node];
        leavesByCategory[node.id] = leaves;
        return leaves;
      }

      final leaves = <ServiceCategory>[];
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

  String _categoryCacheKey(String? parentId) {
    return parentId ?? _rootCategoryCacheKey;
  }

  List<ServiceCategory> _getRootCategories() {
    return _childrenByParent[_rootCategoryCacheKey] ??
        const <ServiceCategory>[];
  }

  List<ServiceCategory> _visibleCategories() {
    if (_selectedCategory == null) {
      return _getRootCategories();
    }

    return _childrenByParent[_categoryCacheKey(_selectedCategory!.id)] ??
        const <ServiceCategory>[];
  }

  bool get _isLeafLevel {
    return _selectedCategory != null && _selectedCategory!.isLeaf;
  }

  bool get _isAdsMode {
    return _isLeafLevel || _showBranchServices;
  }

  Future<List<ServiceCategory>> _ensureChildrenLoaded({
    required String? parentId,
    bool force = false,
  }) async {
    final key = _categoryCacheKey(parentId);
    if (!force && _childrenByParent.containsKey(key)) {
      return _childrenByParent[key] ?? const <ServiceCategory>[];
    }

    final childrenResult = await getIt<GetServiceCategoryChildrenUseCase>()(
      GetServiceCategoryChildrenParams(parentId: parentId),
    );
    final categories = childrenResult.fold<List<ServiceCategory>>((_) => [], (v) => v);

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

    await _ensureChildrenLoaded(parentId: parentId);
  }

  Future<List<ServiceCategory>> _ensureLeafDescendantsLoaded(
    String categoryId,
  ) async {
    if (_leafDescendantsByCategory.containsKey(categoryId)) {
      return _leafDescendantsByCategory[categoryId] ??
          const <ServiceCategory>[];
    }

    final leavesResult = await getIt<GetServiceLeafCategoriesUseCase>()(categoryId);
    final leaves = leavesResult.fold<List<ServiceCategory>>((_) => [], (v) => v);

    if (mounted) {
      setState(() {
        _leafDescendantsByCategory[categoryId] = leaves;
      });
    } else {
      _leafDescendantsByCategory[categoryId] = leaves;
    }

    return leaves;
  }

  void _resetFilters() {
    setState(() {
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
      _filterDistanceKm = null;
      _priceFrom = null;
      _priceTo = null;
      _filterStatus = null;
      _sortBy = 'Newest';
    });
    context.read<ServicesListBloc>().add(const ChangeServicesSortBy('Newest'));
    context.read<ServicesListBloc>().add(const ServicesFiltersChanged());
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

  void _showServicesFilterSheet() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _ServicesFilterSheet(
        l10n: l10n,
        priceFrom: _priceFrom,
        priceTo: _priceTo,
        onApply: (priceFrom, priceTo) {
          setState(() {
            _priceFrom = priceFrom;
            _priceTo = priceTo;
          });
          context.read<ServicesListBloc>().add(ServicesFiltersChanged(
            priceFrom: priceFrom,
            priceTo: priceTo,
          ));
          Navigator.of(ctx).pop();
        },
        onReset: () {
          setState(() {
            _priceFrom = null;
            _priceTo = null;
          });
          context.read<ServicesListBloc>().add(const ServicesFiltersChanged());
          Navigator.of(ctx).pop();
        },
      ),
    );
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

  void _showCategoryPicker() {
    if (_isLeafLevel) return;
    final options = _visibleCategories().where((c) => c.action != CategoryAction.post).toList();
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
                      width: 36, height: 4,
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
                      fontSize: 17, fontWeight: FontWeight.w700,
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
                      ...options.asMap().entries.map((e) => _PickerOptionTile(
                        label: displayOptions != null ? displayOptions[e.key] : e.value,
                        isSelected: selected == e.value,
                        onTap: () => Navigator.of(sheetContext).pop(e.value),
                        showDivider: e.key < options.length - 1,
                      )),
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

  Future<void> _handleViewBranchServices() async {
    final selectedCategory = _selectedCategory;
    if (selectedCategory == null) {
      return;
    }
    final servicesBloc = context.read<ServicesListBloc>();

    setState(() {
      _showBranchServices = true;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    var ids = _resolveEquivalentBranchLeafCategoryIds(_breadcrumb).toSet();
    if (ids.isEmpty) {
      final leaves = await _ensureLeafDescendantsLoaded(selectedCategory.id);
      ids = <String>{selectedCategory.id};
      ids.addAll(leaves.map((item) => item.id));
    }

    if (ids.isEmpty) {
      servicesBloc.add(SelectServiceCategory(selectedCategory.id));
      return;
    }

    if (!selectedCategory.isLeaf && ids.length == 1) {
      final fallbackIds = await _resolveFallbackBranchServiceCategoryIds(
        selectedCategory,
      );
      if (fallbackIds.isNotEmpty) {
        servicesBloc.add(
          SelectServiceCategories(fallbackIds.toList(growable: false)),
        );
        return;
      }
    }

    final scopedIds = ids.toList(growable: false);
    servicesBloc.add(SelectServiceCategories(scopedIds));

    if (kDebugMode) {
      debugPrint(
        'ViewAll[services] category=${selectedCategory.id} scopedIds=${scopedIds.length} breadcrumb=${_breadcrumb.map((c) => c.name).join(' > ')}',
      );
    }
  }

  Future<Set<String>> _resolveFallbackBranchServiceCategoryIds(
    ServiceCategory selectedCategory,
  ) async {
    final ids = <String>{};

    final parentId = selectedCategory.parentId;
    if (parentId != null) {
      await _loadChildrenForSelection(parentId);
      final siblings =
          _childrenByParent[_categoryCacheKey(parentId)] ??
          const <ServiceCategory>[];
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

    final roots = _getRootCategories();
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

  List<String> _resolveEquivalentLeafCategoryIds(
    List<ServiceCategory> breadcrumb,
  ) {
    if (breadcrumb.isEmpty) {
      return const <String>[];
    }

    final leaf = breadcrumb.last;
    if (leaf.children.isNotEmpty) {
      return const <String>[];
    }

    final targetKey = _serviceCategoryPathKey(breadcrumb);
    if (targetKey.isEmpty) {
      return <String>[leaf.id];
    }

    final ids = <String>{};
    for (final root in _getRootCategories()) {
      _collectServiceLeafIdsByPathKey(
        node: root,
        path: <ServiceCategory>[root],
        targetKey: targetKey,
        output: ids,
      );
    }

    if (ids.isEmpty) {
      return <String>[leaf.id];
    }

    return ids.toList(growable: false);
  }

  List<String> _resolveEquivalentBranchLeafCategoryIds(
    List<ServiceCategory> breadcrumb,
  ) {
    if (breadcrumb.isEmpty) {
      return const <String>[];
    }

    final branchKey = _serviceCategoryPathKey(breadcrumb);
    final matchAllLeaves = branchKey.isEmpty;

    final ids = <String>{};
    for (final root in _getRootCategories()) {
      _collectServiceLeafIdsByPathPrefix(
        node: root,
        path: <ServiceCategory>[root],
        branchKey: branchKey,
        matchAllLeaves: matchAllLeaves,
        output: ids,
      );
    }

    return ids.toList(growable: false);
  }

  void _collectServiceLeafIdsByPathKey({
    required ServiceCategory node,
    required List<ServiceCategory> path,
    required String targetKey,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (_serviceCategoryPathKey(path) == targetKey) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectServiceLeafIdsByPathKey(
        node: child,
        path: <ServiceCategory>[...path, child],
        targetKey: targetKey,
        output: output,
      );
    }
  }

  void _collectServiceLeafIdsByPathPrefix({
    required ServiceCategory node,
    required List<ServiceCategory> path,
    required String branchKey,
    required bool matchAllLeaves,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (matchAllLeaves) {
        output.add(node.id);
        return;
      }

      final key = _serviceCategoryPathKey(path);
      if (key == branchKey || key.startsWith('$branchKey > ')) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectServiceLeafIdsByPathPrefix(
        node: child,
        path: <ServiceCategory>[...path, child],
        branchKey: branchKey,
        matchAllLeaves: matchAllLeaves,
        output: output,
      );
    }
  }

  String _serviceCategoryPathKey(List<ServiceCategory> path) {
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

  void _onTabChanged(ServicesTab tab) {
    if (_activeTab == tab) {
      return;
    }

    // Require auth before switching to "My Services"
    if (tab == ServicesTab.myServices) {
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
      _showBranchServices = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
      _filterDistanceKm = null;
      _priceFrom = null;
      _priceTo = null;
      _filterStatus = null;
      _sortBy = 'Newest';
    });

    context.read<ServicesListBloc>().add(ChangeServicesTab(tab));
    context.read<ServicesListBloc>().add(const SelectServiceCategory(null));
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
        child: BlocBuilder<ServicesListBloc, ServicesListState>(
            buildWhen: (previous, current) =>
                previous.searchQuery != current.searchQuery ||
                previous.isLoading != current.isLoading ||
                previous.errorMessage != current.errorMessage ||
                previous.categories != current.categories ||
                previous.services != current.services,
            builder: (context, state) {
            Widget buildMyServicesContent() {
              return Container(
                color: const Color(0xFFF1F5FA),
                child: _MyServicesSection(
                  services: state.services,
                  isLoading: state.isLoading,
                  searchQuery: state.searchQuery,
                  filterIncludedLeafIds: _filterIncludedLeafIds,
                  filterExcludedLeafIds: _filterExcludedLeafIds,
                  filterDistanceKm: _filterDistanceKm,
                  priceActive: _priceFrom != null || _priceTo != null,
                  filterStatus: _filterStatus,
                  sortBy: _sortBy,
                  onTapCategoryFilter: _showCategoryPicker,
                  onTapLocationFilter: _showDistanceFilterSheet,
                  onTapPriceFilter: _showServicesFilterSheet,
                  onTapStatusFilter: () {
                    final l10n = AppLocalizations.of(context)!;
                    _showStringPicker(
                      title: l10n.servicesStatusPickerTitle,
                      options: const ['Active', 'Paused', 'Draft'],
                      displayOptions: [
                        l10n.servicesStatusActive,
                        l10n.servicesStatusPaused,
                        l10n.servicesStatusDraft,
                      ],
                      selected: _filterStatus,
                      onSelected: (value) =>
                          setState(() => _filterStatus = value),
                      anyLabel: l10n.servicesAnyStatus,
                    );
                  },
                  onTapSort: () {
                    final l10n = AppLocalizations.of(context)!;
                    _showStringPicker(
                      title: l10n.commonSortBy,
                      options: const [
                        'Newest',
                        'Oldest',
                        'Price: low to high',
                        'Price: high to low',
                        'Status',
                      ],
                      displayOptions: [
                        l10n.commonSortNewest,
                        l10n.commonSortOldest,
                        l10n.commonSortPriceLow,
                        l10n.commonSortPriceHigh,
                        l10n.commonStatus,
                      ],
                      selected: _sortBy,
                      onSelected: (value) {
                          final sort = value ?? 'Newest';
                          setState(() => _sortBy = sort);
                          context.read<ServicesListBloc>().add(ChangeServicesSortBy(sort));
                        },
                      anyLabel: l10n.commonSortNewest,
                    );
                  },
                  onTapResetFilters: _resetFilters,
                ),
              );
            }

            Widget buildServicesContent() {
              return Container(
                color: const Color(0xFFF1F5FA),
                child: _ServicesSection(
                  state: state,
                  visibleCategories: _visibleCategories(),
                  selectedCategory: _selectedCategory,
                  breadcrumb: _breadcrumb,
                  isLeafLevel: _isLeafLevel,
                  isAdsMode: _isAdsMode,
                  isCategoriesLoading: _isCategoriesLoading,
                  categoriesError: _categoriesError,
                  onRetryCategories: _loadCategoriesTree,
                  isCategoryLevelLoading: _isCategoryLevelLoading,
                  hasTopBreadcrumbs: _breadcrumb.isNotEmpty,
                  canViewBranchServices:
                      _selectedCategory != null &&
                      !_isLeafLevel &&
                      !_showBranchServices,
                  showBranchServices: _showBranchServices,
                  filterIncludedLeafIds: _filterIncludedLeafIds,
                  filterExcludedLeafIds: _filterExcludedLeafIds,
                  filterDistanceKm: _filterDistanceKm,
                  priceActive: _priceFrom != null || _priceTo != null,
                  filterStatus: _filterStatus,
                  sortBy: _sortBy,
                  onSelectCategory: (category) async {
                    if (category.action == CategoryAction.post) {
                      if (!_ensureAuthenticatedForPosting()) {
                        return;
                      }
                      context.push('/services/post');
                      return;
                    }

                    final nextBreadcrumb = [..._breadcrumb, category];

                    final shouldLoadChildren =
                        !category.isLeaf &&
                        !_childrenByParent.containsKey(
                          _categoryCacheKey(category.id),
                        );
                    final shouldLoadLeaves =
                        !category.isLeaf &&
                        !_leafDescendantsByCategory.containsKey(category.id);

                    setState(() {
                      _selectedCategory = category;
                      _breadcrumb = nextBreadcrumb;
                      _showBranchServices = false;
                      _filterIncludedCategoryIds = {};
                      _filterExcludedCategoryIds = {};
                      _isCategoryLevelLoading =
                          shouldLoadChildren || shouldLoadLeaves;
                    });

                    if (category.isLeaf) {
                      final categoryIds = _resolveEquivalentLeafCategoryIds(
                        nextBreadcrumb,
                      );
                      if (categoryIds.length <= 1) {
                        context.read<ServicesListBloc>().add(
                          SelectServiceCategory(category.id),
                        );
                      } else {
                        context.read<ServicesListBloc>().add(
                          SelectServiceCategories(categoryIds),
                        );
                      }
                      return;
                    }

                    try {
                      if (shouldLoadChildren) {
                        await _loadChildrenForSelection(category.id);
                      }
                      if (shouldLoadLeaves) {
                        await _ensureLeafDescendantsLoaded(category.id);
                      }
                    } finally {
                      if (mounted) {
                        setState(() {
                          _isCategoryLevelLoading = false;
                        });
                      }
                    }
                  },
                  onViewBranchServices: _handleViewBranchServices,
                  onResetSelection: () {
                    setState(() {
                      _selectedCategory = null;
                      _breadcrumb = [];
                      _showBranchServices = false;
                      _filterIncludedCategoryIds = {};
                      _filterExcludedCategoryIds = {};
                    });

                    context.read<ServicesListBloc>().add(
                      const SelectServiceCategory(null),
                    );
                  },
                  onTapCategoryFilter: _showCategoryPicker,
                  onTapLocationFilter: _showDistanceFilterSheet,
                  onTapPriceFilter: _showServicesFilterSheet,
                  onTapStatusFilter: () {
                    final l10n = AppLocalizations.of(context)!;
                    _showStringPicker(
                      title: l10n.servicesStatusPickerTitle,
                      options: const ['Active', 'Paused', 'Draft'],
                      displayOptions: [
                        l10n.servicesStatusActive,
                        l10n.servicesStatusPaused,
                        l10n.servicesStatusDraft,
                      ],
                      selected: _filterStatus,
                      onSelected: (value) => setState(() => _filterStatus = value),
                      anyLabel: l10n.servicesAnyStatus,
                    );
                  },
                  onTapSort: () {
                    final l10n = AppLocalizations.of(context)!;
                    _showStringPicker(
                      title: l10n.commonSortBy,
                      options: const [
                        'Newest',
                        'Oldest',
                        'Price: low to high',
                        'Price: high to low',
                        'Status',
                      ],
                      displayOptions: [
                        l10n.commonSortNewest,
                        l10n.commonSortOldest,
                        l10n.commonSortPriceLow,
                        l10n.commonSortPriceHigh,
                        l10n.commonStatus,
                      ],
                      selected: _sortBy,
                      onSelected: (value) {
                          final sort = value ?? 'Newest';
                          setState(() => _sortBy = sort);
                          context.read<ServicesListBloc>().add(ChangeServicesSortBy(sort));
                        },
                      anyLabel: l10n.commonSortNewest,
                    );
                  },
                  onTapResetFilters: _resetFilters,
                  onSelectBreadcrumb: (index) {
                    if (index < 0 || index >= _breadcrumb.length) {
                      return;
                    }

                    final nextBreadcrumb = _breadcrumb.sublist(0, index + 1);
                    final targetCategory = nextBreadcrumb.last;
                    final isLeaf = targetCategory.isLeaf;

                    setState(() {
                      _breadcrumb = nextBreadcrumb;
                      _selectedCategory = targetCategory;
                      _showBranchServices = false;
                      _filterIncludedCategoryIds = {};
                      _filterExcludedCategoryIds = {};
                    });

                    if (isLeaf) {
                      final categoryIds = _resolveEquivalentLeafCategoryIds(
                        nextBreadcrumb,
                      );
                      if (categoryIds.length <= 1) {
                        context.read<ServicesListBloc>().add(
                          SelectServiceCategory(targetCategory.id),
                        );
                      } else {
                        context.read<ServicesListBloc>().add(
                          SelectServiceCategories(categoryIds),
                        );
                      }
                      return;
                    }

                    context.read<ServicesListBloc>().add(
                      const SelectServiceCategory(null),
                    );

                    if (!isLeaf) {
                      _loadChildrenForSelection(targetCategory.id);
                    }
                  },
                ),
              );
            }

            return Column(
            children: [
              _ServicesTabs(
                activeTab: _activeTab,
                onChanged: _onTabChanged,
              ),
              Expanded(
                child: _activeTab == ServicesTab.myServices
                  ? buildMyServicesContent()
                  : buildServicesContent(),
              ),
            ],
            );
            },
          ),
        ),
    ),
    );
  }
}

class _ServicesTabs extends StatelessWidget {
  final ServicesTab activeTab;
  final ValueChanged<ServicesTab> onChanged;

  const _ServicesTabs({required this.activeTab, required this.onChanged});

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
                label: AppLocalizations.of(context)!.servicesTabServices,
                isActive: activeTab == ServicesTab.services,
                onTap: () => onChanged(ServicesTab.services),
              ),
            ),
            Expanded(
              child: _TabButton(
                label: AppLocalizations.of(context)!.servicesTabMyServices,
                isActive: activeTab == ServicesTab.myServices,
                onTap: () => onChanged(ServicesTab.myServices),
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
              color: Colors.white
                  .withValues(alpha: isActive ? 1.0 : 0.45),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _ServicesSection extends StatelessWidget {
  final ServicesListState state;
  final List<ServiceCategory> visibleCategories;
  final ServiceCategory? selectedCategory;
  final List<ServiceCategory> breadcrumb;
  final bool isLeafLevel;
  final bool isAdsMode;
  final bool isCategoriesLoading;
  final _ServicesLoadError? categoriesError;
  final Future<void> Function() onRetryCategories;
  final bool isCategoryLevelLoading;
  final bool hasTopBreadcrumbs;
  final bool canViewBranchServices;
  final bool showBranchServices;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final bool priceActive;
  final String? filterStatus;
  final String sortBy;
  final Function(ServiceCategory) onSelectCategory;
  final VoidCallback onViewBranchServices;
  final VoidCallback onResetSelection;
  final VoidCallback onTapCategoryFilter;
  final VoidCallback onTapLocationFilter;
  final VoidCallback onTapPriceFilter;
  final VoidCallback onTapStatusFilter;
  final VoidCallback onTapSort;
  final VoidCallback onTapResetFilters;
  final ValueChanged<int> onSelectBreadcrumb;

  const _ServicesSection({
    required this.state,
    required this.visibleCategories,
    required this.selectedCategory,
    required this.breadcrumb,
    required this.isLeafLevel,
    required this.isAdsMode,
    required this.isCategoriesLoading,
    required this.categoriesError,
    required this.onRetryCategories,
    required this.isCategoryLevelLoading,
    required this.hasTopBreadcrumbs,
    required this.canViewBranchServices,
    required this.showBranchServices,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.priceActive,
    required this.filterStatus,
    required this.sortBy,
    required this.onSelectCategory,
    required this.onViewBranchServices,
    required this.onResetSelection,
    required this.onTapCategoryFilter,
    required this.onTapLocationFilter,
    required this.onTapPriceFilter,
    required this.onTapStatusFilter,
    required this.onTapSort,
    required this.onTapResetFilters,
    required this.onSelectBreadcrumb,
  });

  @override
  Widget build(BuildContext context) {
    if (isCategoriesLoading &&
        visibleCategories.isEmpty &&
        state.services.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (categoriesError != null &&
        visibleCategories.isEmpty &&
        state.services.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      final errorText = categoriesError == _ServicesLoadError.timeout
          ? l10n.servicesCategoryTimeout
          : l10n.marketCantLoadCategories;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ServicesStatusText(errorText),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetryCategories,
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    }

    final isRootScreen = selectedCategory == null;

    if (isAdsMode) {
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
                      _PaddedSearchBar(initialValue: state.searchQuery),
                      const SizedBox(height: 10),
                      _FiltersBar(
                        categoryActive: filterIncludedLeafIds.isNotEmpty || filterExcludedLeafIds.isNotEmpty,
                        showCategoryFilter: !isLeafLevel,
                        locationActive: filterDistanceKm != null,
                        priceActive: priceActive,
                        statusActive: filterStatus != null,
                        sortBy: sortBy,
                        onTapCategory: onTapCategoryFilter,
                        onTapLocation: onTapLocationFilter,
                        onTapPrice: onTapPriceFilter,
                        onTapStatus: onTapStatusFilter,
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
                      if (hasTopBreadcrumbs && canViewBranchServices)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: onViewBranchServices,
                              icon: const Icon(Icons.list_alt_rounded),
                              label: Text(AppLocalizations.of(context)!.commonViewAllInSection),
                            ),
                          ),
                        ),
                      if (hasTopBreadcrumbs && canViewBranchServices)
                        const SizedBox(height: 6),
                      if (!showBranchServices)
                        isCategoryLevelLoading
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            : _CategorySection(
                                categories: visibleCategories,
                                isLeafLevel: isLeafLevel,
                                onSelectCategory: onSelectCategory,
                              ),
                      if (isLeafLevel || showBranchServices)
                        _ServicesListSection(
                          scrollController: scrollController,
                          services: state.services,
                          isLoading: state.isLoading,
                          filterIncludedLeafIds: filterIncludedLeafIds,
                          filterExcludedLeafIds: filterExcludedLeafIds,
                          filterDistanceKm: filterDistanceKm,
                          filterStatus: filterStatus,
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

    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: SingleChildScrollView(
            key: ValueKey<String>(selectedCategory?.id ?? 'root'),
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
                  _ServicesHeader(
                    title: AppLocalizations.of(context)!.servicesHeaderTitle,
                    subtitle: AppLocalizations.of(context)!.servicesHeaderSubtitle,
                  ),
                  const SizedBox(height: 12),
                  if (!isRootScreen)
                    _PaddedSearchBar(initialValue: state.searchQuery),
                  if (hasTopBreadcrumbs && canViewBranchServices)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: onViewBranchServices,
                          icon: const Icon(Icons.list_alt_rounded),
                          label: Text(AppLocalizations.of(context)!.commonViewAllInSection),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (!showBranchServices)
                    isCategoryLevelLoading
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : _CategorySection(
                            categories: visibleCategories,
                            isLeafLevel: isLeafLevel,
                            onSelectCategory: onSelectCategory,
                          ),
                  if (isLeafLevel || showBranchServices)
                    _ServicesListSection(
                      services: state.services,
                      isLoading: state.isLoading,
                      filterIncludedLeafIds: filterIncludedLeafIds,
                      filterExcludedLeafIds: filterExcludedLeafIds,
                      filterDistanceKm: filterDistanceKm,
                      filterStatus: filterStatus,
                      sortBy: sortBy,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PaddedSearchBar extends StatefulWidget {
  final String initialValue;

  const _PaddedSearchBar({required this.initialValue});

  @override
  State<_PaddedSearchBar> createState() => _PaddedSearchBarState();
}

class _PaddedSearchBarState extends State<_PaddedSearchBar> {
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
  void didUpdateWidget(covariant _PaddedSearchBar oldWidget) {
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
          hintText: AppLocalizations.of(context)!.servicesSearchHint,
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
                    context.read<ServicesListBloc>().add(
                      SearchServicesQueryChanged(''),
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
            borderSide: const BorderSide(
              color: Color(0xFFD8E2ED),
              width: 1.0,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: Color(0xFF2E6DA4),
              width: 1.5,
            ),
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
            context.read<ServicesListBloc>().add(
              SearchServicesQueryChanged(value),
            );
          });
        },
      ),
    );
  }
}

class _ServicesHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _ServicesHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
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

class _BreadcrumbsRow extends StatefulWidget {
  final List<ServiceCategory> breadcrumb;
  final VoidCallback onResetSelection;
  final ValueChanged<int> onSelectBreadcrumb;

  const _BreadcrumbsRow({
    required this.breadcrumb,
    required this.onResetSelection,
    required this.onSelectBreadcrumb,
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
        label: AppLocalizations.of(context)!.servicesBreadcrumbRoot,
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
  final List<ServiceCategory> categories;
  final bool isLeafLevel;
  final Function(ServiceCategory) onSelectCategory;

  const _CategorySection({
    required this.categories,
    required this.isLeafLevel,
    required this.onSelectCategory,
  });

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      if (isLeafLevel) {
        return const SizedBox.shrink();
      }

      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(AppLocalizations.of(context)!.servicesNoCategories),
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
            return ServiceCategoryChip(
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
                child: ServiceCategoryCard(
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

class _MyServicesSection extends StatelessWidget {
  final List<Service> services;
  final bool isLoading;
  final String searchQuery;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final bool priceActive;
  final String? filterStatus;
  final String sortBy;
  final VoidCallback onTapCategoryFilter;
  final VoidCallback onTapLocationFilter;
  final VoidCallback onTapPriceFilter;
  final VoidCallback onTapStatusFilter;
  final VoidCallback onTapSort;
  final VoidCallback onTapResetFilters;

  const _MyServicesSection({
    required this.services,
    required this.isLoading,
    required this.searchQuery,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.priceActive,
    required this.filterStatus,
    required this.sortBy,
    required this.onTapCategoryFilter,
    required this.onTapLocationFilter,
    required this.onTapPriceFilter,
    required this.onTapStatusFilter,
    required this.onTapSort,
    required this.onTapResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        _PaddedSearchBar(initialValue: searchQuery),
        const SizedBox(height: 10),
        _FiltersBar(
          categoryActive: filterIncludedLeafIds.isNotEmpty || filterExcludedLeafIds.isNotEmpty,
          showCategoryFilter: false,
          locationActive: filterDistanceKm != null,
          priceActive: priceActive,
          statusActive: filterStatus != null,
          sortBy: sortBy,
          onTapCategory: onTapCategoryFilter,
          onTapLocation: onTapLocationFilter,
          onTapPrice: onTapPriceFilter,
          onTapStatus: onTapStatusFilter,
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
                builder: (scrollController) => _ServicesListSection(
                  scrollController: scrollController,
                  services: services,
                  isLoading: isLoading,
                  filterIncludedLeafIds: filterIncludedLeafIds,
                  filterExcludedLeafIds: filterExcludedLeafIds,
                  filterDistanceKm: filterDistanceKm,
                  filterStatus: filterStatus,
                  sortBy: sortBy,
                  emptyMessage: AppLocalizations.of(context)!.servicesNoServicesYet,
                  showWorkIconWhenEmpty: true,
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

class _ServicesListSection extends StatefulWidget {
  final List<Service> services;
  final bool isLoading;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final String? filterStatus;
  final String sortBy;
  final String emptyMessage;
  final bool showWorkIconWhenEmpty;
  final ScrollController? scrollController;

  const _ServicesListSection({
    required this.services,
    required this.isLoading,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.filterStatus,
    required this.sortBy,
    this.emptyMessage = '',
    this.showWorkIconWhenEmpty = false,
    this.scrollController,
  });

  @override
  State<_ServicesListSection> createState() => _ServicesListSectionState();
}

class _ServicesListSectionState extends State<_ServicesListSection> {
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
  void didUpdateWidget(_ServicesListSection old) {
    super.didUpdateWidget(old);
    if (old.filterIncludedLeafIds != widget.filterIncludedLeafIds ||
        old.filterExcludedLeafIds != widget.filterExcludedLeafIds ||
        old.filterDistanceKm != widget.filterDistanceKm ||
        old.filterStatus != widget.filterStatus ||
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
    if (widget.scrollController == null || !widget.scrollController!.hasClients) return;
    final pos = widget.scrollController!.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      if (_visibleCount < _totalCount) {
        _isLoadingMore = true;
        setState(() => _visibleCount += _pageSize);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _isLoadingMore = false;
        });
      } else {
        final bloc = context.read<ServicesListBloc>();
        if (bloc.state.hasMore && !bloc.state.isLoadingMore) {
          bloc.add(const LoadMoreServices());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading && widget.services.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: LoadingIndicator(message: AppLocalizations.of(context)!.servicesLoadingLabel),
      );
    }

    final userLocation = context.read<MapBloc>().state.currentLocation;
    final allVisible = _applyServiceFiltersAndSort(
      services: widget.services,
      filterIncludedLeafIds: widget.filterIncludedLeafIds,
      filterExcludedLeafIds: widget.filterExcludedLeafIds,
      filterDistanceKm: widget.filterDistanceKm,
      userLocation: userLocation,
      filterStatus: widget.filterStatus,
      sortBy: widget.sortBy,
    );

    if (allVisible.isEmpty && !widget.isLoading) {
      final l10n = AppLocalizations.of(context)!;
      final message = widget.emptyMessage.isEmpty ? l10n.servicesNoServicesFound : widget.emptyMessage;
      if (widget.showWorkIconWhenEmpty) {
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
                _ServicesStatusText(message),
              ],
            ),
          ),
        );
      }

      return _ServicesStatusText(message);
    }

    _totalCount = allVisible.length;
    final displayed = widget.scrollController != null
        ? allVisible.take(_visibleCount).toList()
        : allVisible;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: displayed.map((service) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ServiceCard(
                  service: service,
                  onTap: () => context.push('/services/${service.id}'),
                  onRespondTap: () => context.push('/services/${service.id}'),
                  onEditTap: () => context.push('/services/post?serviceId=${service.id}'),
                  onRequestLiveTap: () => handleListingRequestLive(
                    context: context,
                    type: 'service',
                    id: service.id.toString(),
                    onDone: () {
                      context.read<ServicesListBloc>().add(const LoadServices());
                    },
                  ),
                  onStartLiveTrackingTap: () => handleListingStartApprovedLive(
                    context: context,
                    type: 'service',
                    id: service.id.toString(),
                    onDone: () {
                      context.read<ServicesListBloc>().add(const LoadServices());
                    },
                  ),
                  onStopLiveTrackingTap: () => handleListingStopLive(
                    context: context,
                    type: 'service',
                    id: service.id.toString(),
                    onDone: () {
                      context.read<ServicesListBloc>().add(const LoadServices());
                    },
                  ),
                  onToggleActiveTap: () => handleListingToggleActive(
                    context: context,
                    type: 'service',
                    id: service.id.toString(),
                    currentlyActive: service.status.toUpperCase() == 'ACTIVE',
                    onDone: () {
                      context.read<ServicesListBloc>().add(const LoadServices());
                    },
                  ),
                  onDeleteTap: () => handleListingDelete(
                    context: context,
                    type: 'service',
                    id: service.id.toString(),
                    onDone: () {
                      context.read<ServicesListBloc>().add(const LoadServices());
                    },
                  ),
                  onMapTap: () {
                    final serviceLat = service.latitude;
                    final serviceLon = service.longitude;
                    if (serviceLat != null && serviceLon != null) {
                      context.go(
                        '/map?lat=${serviceLat.toStringAsFixed(6)}&lon=${serviceLon.toStringAsFixed(6)}',
                      );
                      return;
                    }

                    context.go('/map');
                  },
                ),
              );
            }).toList(),
          ),
        ),
        if (widget.scrollController != null && _visibleCount < allVisible.length)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
        BlocBuilder<ServicesListBloc, ServicesListState>(
          buildWhen: (prev, cur) => prev.isLoadingMore != cur.isLoadingMore,
          builder: (context, bstate) => bstate.isLoadingMore
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _ServicesStatusText extends StatelessWidget {
  final String text;

  const _ServicesStatusText(this.text);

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

class _FiltersBar extends StatelessWidget {
  final bool categoryActive;
  final bool showCategoryFilter;
  final bool locationActive;
  final bool priceActive;
  final bool statusActive;
  final String sortBy;
  final VoidCallback onTapCategory;
  final VoidCallback onTapLocation;
  final VoidCallback onTapPrice;
  final VoidCallback onTapStatus;
  final VoidCallback onTapReset;

  const _FiltersBar({
    required this.categoryActive,
    this.showCategoryFilter = true,
    required this.locationActive,
    required this.priceActive,
    required this.statusActive,
    required this.sortBy,
    required this.onTapCategory,
    required this.onTapLocation,
    required this.onTapPrice,
    required this.onTapStatus,
    required this.onTapReset,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (showCategoryFilter)
                  _FilterPill(
                    label: AppLocalizations.of(context)!.commonCategory.toUpperCase(),
                    isActive: categoryActive,
                    onTap: onTapCategory,
                  ),
                _FilterPill(
                  label: AppLocalizations.of(context)!.commonDistance.toUpperCase(),
                  isActive: locationActive,
                  onTap: onTapLocation,
                ),
                _FilterPill(
                  label: AppLocalizations.of(context)!.commonPrice.toUpperCase(),
                  isActive: priceActive,
                  onTap: onTapPrice,
                ),
                _FilterPill(
                  label: AppLocalizations.of(context)!.servicesFilterStatus.toUpperCase(),
                  isActive: statusActive,
                  onTap: onTapStatus,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _FilterIconButton(
            icon: Icons.refresh,
            isActive:
                categoryActive ||
                locationActive ||
                priceActive ||
                statusActive ||
                sortBy != 'Newest',
            onTap: onTapReset,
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
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF2E6DA4)
                          : const Color(0xFF1E3552),
                    ),
                  ),
                ),
                if (isSelected)
                  const Icon(Icons.check_rounded,
                      size: 20, color: Color(0xFF2E6DA4)),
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

List<Service> _applyServiceFiltersAndSort({
  required List<Service> services,
  required Set<String> filterIncludedLeafIds,
  required Set<String> filterExcludedLeafIds,
  required double? filterDistanceKm,
  required Location? userLocation,
  required String? filterStatus,
  required String sortBy,
}) {
  var filtered = List<Service>.from(services);

  if (filterIncludedLeafIds.isNotEmpty) {
    filtered = filtered
        .where((service) => filterIncludedLeafIds.contains(service.categoryId))
        .toList();
  }

  if (filterExcludedLeafIds.isNotEmpty) {
    filtered = filtered
        .where((service) => !filterExcludedLeafIds.contains(service.categoryId))
        .toList();
  }

  if (filterDistanceKm != null && userLocation != null) {
    filtered = filtered.where((service) {
      final lat = service.latitude;
      final lon = service.longitude;
      if (lat == null || lon == null) return false;
      final dist = userLocation.distanceTo(Location(latitude: lat, longitude: lon));
      return dist <= filterDistanceKm;
    }).toList();
  }

  if (filterStatus != null && filterStatus.isNotEmpty) {
    filtered = filtered
        .where(
          (service) => _normalizeServiceStatus(service.status) == filterStatus,
        )
        .toList();
  }

  return filtered;
}

int _sortNumericId(String id) {
  return int.tryParse(id) ?? 0;
}

int _statusRank(String status) {
  switch (_normalizeServiceStatus(status)) {
    case 'Active':
      return 3;
    case 'Paused':
      return 2;
    case 'Draft':
      return 1;
    default:
      return 0;
  }
}

String _normalizeServiceStatus(String status) {
  switch (status.trim().toLowerCase()) {
    case 'active':
      return 'Active';
    case 'paused':
      return 'Paused';
    case 'draft':
      return 'Draft';
    default:
      return 'Active';
  }
}

String _buildScheduleSummary(List<ServiceScheduleEntry> schedule) {
  if (schedule.isEmpty) {
    return '';
  }

  final sorted = <ServiceScheduleEntry>[];
  const order = <String>[
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  for (final day in order) {
    final dayEntry = schedule.where((item) => item.day == day);
    sorted.addAll(dayEntry);
  }

  if (sorted.isEmpty) {
    return '';
  }

  return sorted
      .map((item) => '${_shortRuDay(item.day)} ${item.from}-${item.to}')
      .join(' В· ');
}

Future<void> _showServiceQuickPreview(
  BuildContext context,
  Service service,
) async {
  final byDay = <String, ServiceScheduleEntry>{
    for (final item in service.schedule) item.day: item,
  };

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFF1F5FA),
    builder: (sheetContext) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(sheetContext).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD3D7DE),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    service.title,
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2E3F55),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${service.price.toStringAsFixed(0)} ${service.currency}',
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF3473B1),
                    ),
                  ),
                  if (service.location.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 15,
                          color: Color(0xFF5F6F83),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            service.location,
                            style: GoogleFonts.balsamiqSans(
                              fontSize: 13,
                              color: const Color(0xFF5F6F83),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Р“СЂР°С„РёРє СЂР°Р±РѕС‚С‹',
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2E3F55),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._orderedRuWeekdays.map((day) {
                    final entry = byDay[day.code];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              day.label,
                              style: GoogleFonts.balsamiqSans(
                                fontSize: 13,
                                color: const Color(0xFF2E3F55),
                              ),
                            ),
                          ),
                          Text(
                            entry == null
                                ? 'Р’С‹С…РѕРґРЅРѕР№'
                                : '${entry.from} - ${entry.to}',
                            style: GoogleFonts.balsamiqSans(
                              fontSize: 12,
                              color: entry == null
                                  ? const Color(0xFF95A4B8)
                                  : const Color(0xFF3473B1),
                              fontWeight: entry == null
                                  ? FontWeight.w400
                                  : FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (service.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      service.description,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.balsamiqSans(
                        fontSize: 13,
                        color: const Color(0xFF4A5568),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/services/${service.id}');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3473B1),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('РћС‚РєСЂС‹С‚СЊ РґРµС‚Р°Р»Рё'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

const List<_RuWeekday> _orderedRuWeekdays = <_RuWeekday>[
  _RuWeekday(code: 'monday', label: 'РџРѕРЅРµРґРµР»СЊРЅРёРє'),
  _RuWeekday(code: 'tuesday', label: 'Р’С‚РѕСЂРЅРёРє'),
  _RuWeekday(code: 'wednesday', label: 'РЎСЂРµРґР°'),
  _RuWeekday(code: 'thursday', label: 'Р§РµС‚РІРµСЂРі'),
  _RuWeekday(code: 'friday', label: 'РџСЏС‚РЅРёС†Р°'),
  _RuWeekday(code: 'saturday', label: 'РЎСѓР±Р±РѕС‚Р°'),
  _RuWeekday(code: 'sunday', label: 'Р’РѕСЃРєСЂРµСЃРµРЅСЊРµ'),
];

class _RuWeekday {
  final String code;
  final String label;

  const _RuWeekday({required this.code, required this.label});
}

String _shortRuDay(String day) {
  switch (day) {
    case 'monday':
      return 'РџРЅ';
    case 'tuesday':
      return 'Р’С‚';
    case 'wednesday':
      return 'РЎСЂ';
    case 'thursday':
      return 'Р§С‚';
    case 'friday':
      return 'РџС‚';
    case 'saturday':
      return 'РЎР±';
    case 'sunday':
      return 'Р’СЃ';
    default:
      return day;
  }
}

class ServiceCategoryCard extends StatelessWidget {
  final ServiceCategory category;
  final int colorIndex;
  final VoidCallback onTap;

  const ServiceCategoryCard({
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

class ServiceCategoryChip extends StatelessWidget {
  final ServiceCategory category;
  final int colorIndex;
  final VoidCallback onTap;

  const ServiceCategoryChip({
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

// ─── Services filter bottom sheet ────────────────────────────────────────────

class _ServicesFilterSheet extends StatefulWidget {
  const _ServicesFilterSheet({
    required this.l10n,
    required this.priceFrom,
    required this.priceTo,
    required this.onApply,
    required this.onReset,
  });

  final AppLocalizations l10n;
  final double? priceFrom;
  final double? priceTo;
  final void Function(double? priceFrom, double? priceTo) onApply;
  final VoidCallback onReset;

  @override
  State<_ServicesFilterSheet> createState() => _ServicesFilterSheetState();
}

class _ServicesFilterSheetState extends State<_ServicesFilterSheet> {
  late final TextEditingController _priceFromCtrl;
  late final TextEditingController _priceToCtrl;

  @override
  void initState() {
    super.initState();
    _priceFromCtrl = TextEditingController(
        text: _formatPrice(widget.priceFrom?.toStringAsFixed(0) ?? ''));
    _priceToCtrl = TextEditingController(
        text: _formatPrice(widget.priceTo?.toStringAsFixed(0) ?? ''));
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
      _priceFromCtrl.text.trim().isNotEmpty ||
      _priceToCtrl.text.trim().isNotEmpty;

  void _apply() {
    final rawFrom = _priceFromCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final rawTo = _priceToCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    widget.onApply(
      rawFrom.isEmpty ? null : double.tryParse(rawFrom),
      rawTo.isEmpty ? null : double.tryParse(rawTo),
    );
  }

  Widget _priceField({required TextEditingController ctrl, required String hint}) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        _ServicesPriceFormatter(),
      ],
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4)),
        suffixText: 'UZS',
        suffixStyle: AdaptiveFonts.soraLike(
            fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF7A8EA4)),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.mapFilterPriceRange,
                    style: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3552)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _priceField(
                              ctrl: _priceFromCtrl, hint: l10n.mapFilterPriceFrom)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _priceField(
                              ctrl: _priceToCtrl, hint: l10n.mapFilterPriceTo)),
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                l10n.mapFilterApply,
                style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600),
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
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  l10n.mapFilterReset,
                  style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600),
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

class _ServicesPriceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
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
          16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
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
            _ServicesSectionShell(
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
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E6DA4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.mapFilterDistanceKm(
                              _draftDistance.round().toString()),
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
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 8),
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
                  _ServicesRadiusMiniMap(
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

class _ServicesSectionShell extends StatelessWidget {
  const _ServicesSectionShell({required this.child});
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

class _ServicesRadiusMiniMap extends StatefulWidget {
  const _ServicesRadiusMiniMap({
    required this.radiusKm,
    required this.currentLocation,
  });

  final double radiusKm;
  final Location? currentLocation;

  @override
  State<_ServicesRadiusMiniMap> createState() => _ServicesRadiusMiniMapState();
}

class _ServicesRadiusMiniMapState extends State<_ServicesRadiusMiniMap> {
  GoogleMapController? _ctrl;
  bool _mapReady = false;
  bool _mapCreated = false;
  Animation<double>? _routeAnimation;
  AnimationStatusListener? _animListener;

  LatLng get _center => widget.currentLocation != null
      ? LatLng(widget.currentLocation!.latitude,
          widget.currentLocation!.longitude)
      : const LatLng(41.2995, 69.2401);

  double get _zoom {
    const mapHeightPx = 160.0;
    const fillFraction = 0.88;
    const metersPerPxZoom0 = 156543.03392;
    final latRad = _center.latitude * math.pi / 180;
    final cosLat = math.cos(latRad).clamp(0.0001, 1.0);
    final targetDiamPx = mapHeightPx * fillFraction;
    final radiusM = widget.radiusKm.clamp(1.0, 500.0) * 1000.0;
    final z = math.log(
            targetDiamPx * metersPerPxZoom0 * cosLat / (2.0 * radiusM)) /
        math.log(2);
    return z.clamp(3.0, 16.0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null ||
          animation.status == AnimationStatus.completed) {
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
  void didUpdateWidget(_ServicesRadiusMiniMap old) {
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
                initialCameraPosition:
                    CameraPosition(target: _center, zoom: _zoom),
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

class _CategoryFilterSheet extends StatefulWidget {
  final List<ServiceCategory> categories;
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

  void _toggle(String id) {
    setState(() {
      if (_excluded.contains(id)) {
        _excluded.remove(id);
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
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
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
                      const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFEDF1F7)),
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
  final ServiceCategory category;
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
                    fontWeight: isIncluded || isExcluded ? FontWeight.w700 : FontWeight.w500,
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
