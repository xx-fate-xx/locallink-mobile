import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter/scheduler.dart';
import '../../../../shared/utils/adaptive_fonts.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../shared/utils/listing_owner_action_handler.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/services/picker_hierarchy_cache_service.dart';
import '../../../../shared/domain/category_action.dart';
import '../../../../shared/theme/picker_palette.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../data/models/category_model.dart';
import '../../domain/entities/category.dart';
import '../../domain/usecases/get_market_categories_version_usecase.dart';
import '../../domain/usecases/get_market_category_tree_usecase.dart';
import '../../domain/usecases/get_market_category_children_usecase.dart';
import '../../domain/usecases/get_market_leaf_categories_usecase.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/listing_type.dart';
import '../../domain/entities/product.dart';
import '../bloc/products_list_bloc.dart';
import '../bloc/products_list_event.dart' as market_event;
import '../bloc/products_list_state.dart';
import '../widgets/category_picker.dart';
import '../widgets/product_card.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/bloc/map_bloc.dart';

class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<ProductsListBloc>(),
      child: const _ProductsView(),
    );
  }
}

class _ProductsView extends StatefulWidget {
  const _ProductsView();

  @override
  State<_ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<_ProductsView>
    with WidgetsBindingObserver {
  static const String _rootCategoryCacheKey = '__root__';

  market_event.MarketTab _activeTab = market_event.MarketTab.market;
  Timer? _autoRefreshTimer;
  Duration? _autoRefreshInterval;
  bool _wasTickerEnabled = false;
  bool _hasRequestedInitialMarket = false;
  bool _hasLoadedInitialCategories = false;
  String? _lastLoadedLocale;

  bool _hasActivatedOnce = false;
  Future<void>? _categoriesTreeLoadInFlight;

  Category? _selectedCategory;
  List<Category> _breadcrumb = [];
  final Map<String, List<Category>> _childrenByParent =
      <String, List<Category>>{};
  final Map<String, List<Category>> _leafDescendantsByCategory =
      <String, List<Category>>{};
  bool _showBranchProducts = false;
  bool _isCategoriesLoading = true;
  String? _categoriesError;

  Set<String> _filterIncludedCategoryIds = {};
  Set<String> _filterExcludedCategoryIds = {};
  double? _filterDistanceKm;
  double? _priceFrom;
  double? _priceTo;
  Set<String> _listingTypes = {};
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

    if (canInitialize && !_hasRequestedInitialMarket) {
      _hasRequestedInitialMarket = true;
      final current = context.read<ProductsListBloc>().state;
      if (!current.hasLoadedOnce && !current.isLoading) {
        context.read<ProductsListBloc>().add(const market_event.LoadMarket());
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
      if (_hasActivatedOnce && _shouldAutoRefreshMarket()) {
        _queueMarketRefresh();
      }
      _hasActivatedOnce = true;
    }
    _wasTickerEnabled = isTickerEnabled;
    _restartAutoRefreshIfNeeded();
  }

  void _applyRouteRootReset() {
    final shouldUpdateState =
        _activeTab != market_event.MarketTab.market ||
        _selectedCategory != null ||
        _breadcrumb.isNotEmpty ||
        _showBranchProducts ||
        _filterIncludedCategoryIds.isNotEmpty || _filterExcludedCategoryIds.isNotEmpty ||
        _filterDistanceKm != null ||
        _priceFrom != null ||
        _priceTo != null ||
        _listingTypes.isNotEmpty ||
        _sortBy != 'Newest';

    if (shouldUpdateState && mounted) {
      setState(() {
        _activeTab = market_event.MarketTab.market;
        _selectedCategory = null;
        _breadcrumb = [];
        _showBranchProducts = false;
        _filterIncludedCategoryIds = {};
        _filterExcludedCategoryIds = {};
        _filterDistanceKm = null;
        _priceFrom = null;
        _priceTo = null;
        _listingTypes = {};
        _sortBy = 'Newest';
      });
      context.read<ProductsListBloc>().add(const market_event.ChangeMarketSortBy('Newest'));
    }

    context.read<ProductsListBloc>().add(
      const market_event.SelectMarketCategory(null),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _shouldAutoRefreshMarket()) {
      _queueMarketRefresh();
    }
    if (mounted) {
      _restartAutoRefreshIfNeeded();
    }
  }

  void _queueMarketRefresh() {
    if (!mounted) return;

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProductsListBloc>().add(const market_event.RefreshMarket());
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
    final cachedEntry = await cacheService.read(PickerHierarchyScope.market, locale: locale);
    List<Category>? cachedTree;

    if (cachedEntry != null) {
      cachedTree = _tryParseCachedMarketTree(cachedEntry.tree);
      if (cachedTree == null || cachedTree.isEmpty) {
        await cacheService.clear(PickerHierarchyScope.market, locale: locale);
        if (kDebugMode) debugPrint('📦 market cache: invalid, cleared');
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
            '📦 market cache: hit, roots=${cachedTree.length}, version=${cachedEntry.version}',
          );
        }
      }
    } else {
      if (kDebugMode) debugPrint('📦 market cache: miss');
    }

    // --- Step 2: Always validate version against server in background ---
    try {
      String remoteVersion = '';
      try {
        final result = await getIt<GetMarketCategoriesVersionUseCase>()(const NoParams());
        remoteVersion = result.fold((_) => '', (v) => v);
      } catch (e) {
        if (kDebugMode) debugPrint('📦 market version check failed: $e');
      }

      final versionMatch = cachedEntry != null &&
          remoteVersion.isNotEmpty &&
          cachedEntry.version == remoteVersion;

      if (versionMatch) {
        if (kDebugMode) {
          debugPrint('📦 market cache: version match=$remoteVersion, skip fetch');
        }
        // Cache is up to date; ensure loading is cleared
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

      final treeResult = await getIt<GetMarketCategoryTreeUseCase>()(const NoParams());
      final tree = treeResult.fold<List<Category>>((_) => const [], (v) => v);
      if (tree.isEmpty) throw StateError('Market categories tree is empty');

      if (kDebugMode) {
        debugPrint(
          '📦 market fetch: roots=${tree.length}, version=${remoteVersion.isEmpty ? 'none' : remoteVersion}',
        );
      }

      _hydrateCachesFromTree(tree);

      final effectiveVersion = remoteVersion.isNotEmpty
          ? remoteVersion
          : 'fallback_${tree.length}';

      await cacheService.write(
        scope: PickerHierarchyScope.market,
        locale: locale,
        version: effectiveVersion,
        tree: tree.map((item) => item.toJson()).toList(growable: false).cast<Map<String, dynamic>>(),
      );

      if (!mounted) return;
      setState(() {
        _isCategoriesLoading = false;
        _categoriesError = null;
      });
    } catch (e) {
      if (kDebugMode) debugPrint('📦 market load error: $e');
      if (!mounted) return;
      if (cachedTree != null && cachedTree.isNotEmpty) {
        // Already showing cache, just clear loading
        setState(() => _isCategoriesLoading = false);
      } else {
        setState(() {
          _isCategoriesLoading = false;
          _categoriesError = AppLocalizations.of(context)!.marketCantLoadCategories;
        });
      }
    }
  }

  List<Category>? _tryParseCachedMarketTree(List<Map<String, dynamic>> tree) {
    try {
      final parsed = tree
          .map(CategoryModel.fromJson)
          .where((item) => item.id.trim().isNotEmpty)
          .toList(growable: false);
      return parsed.isEmpty ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  void _hydrateCachesFromTree(List<Category> roots) {
    final childrenByParent = <String, List<Category>>{};
    final leavesByCategory = <String, List<Category>>{};

    void addNode(Category node, {required String? parentId}) {
      final key = _categoryCacheKey(parentId);
      childrenByParent.putIfAbsent(key, () => <Category>[]).add(node);

      for (final child in node.children) {
        addNode(child, parentId: node.id);
      }
    }

    List<Category> collectLeaves(Category node) {
      if (node.children.isEmpty) {
        final leaves = <Category>[node];
        leavesByCategory[node.id] = leaves;
        return leaves;
      }

      final leaves = <Category>[];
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

  void _startAutoRefresh() {
    if (!_shouldAutoRefreshMarket()) {
      _autoRefreshTimer?.cancel();
      _autoRefreshTimer = null;
      _autoRefreshInterval = null;
      return;
    }

    _autoRefreshInterval = _resolveAutoRefreshInterval();
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(_autoRefreshInterval!, (_) {
      if (!mounted) return;
      if (!_shouldAutoRefreshMarket()) return;
      _queueMarketRefresh();
    });
  }

  bool _shouldAutoRefreshMarket() {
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
    if (!mounted) return;

    if (!_shouldAutoRefreshMarket()) {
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
    if (_autoRefreshInterval == next) return;
    _startAutoRefresh();
  }

  List<Category> get _visibleCategories {
    final key = _categoryCacheKey(_selectedCategory?.id);
    return _childrenByParent[key] ?? const <Category>[];
  }

  bool get _isLeafLevel {
    return _selectedCategory != null && _selectedCategory!.isLeaf;
  }

  bool get _isPostFlow {
    return _breadcrumb.any((c) => c.action == CategoryAction.post);
  }

  bool get _isAdsMode {
    return (_isLeafLevel && !_isPostFlow) || _showBranchProducts;
  }

  bool get _canViewBranchProducts {
    final category = _selectedCategory;
    if (category == null || category.isLeaf) {
      return false;
    }

    if (_isPostFlow || _showBranchProducts) {
      return false;
    }

    return true;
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

  void _resetFilters() {
    setState(() {
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
      _filterDistanceKm = null;
      _priceFrom = null;
      _priceTo = null;
      _listingTypes = {};
      _sortBy = 'Newest';
    });
    context.read<ProductsListBloc>().add(const market_event.ChangeMarketSortBy('Newest'));
    context.read<ProductsListBloc>().add(const market_event.MarketFiltersChanged());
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

  void _showMarketFilterSheet() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _MarketFilterSheet(
        l10n: l10n,
        priceFrom: _priceFrom,
        priceTo: _priceTo,
        listingTypes: _listingTypes,
        onApply: (priceFrom, priceTo, listingTypes) {
          setState(() {
            _priceFrom = priceFrom;
            _priceTo = priceTo;
            _listingTypes = listingTypes;
          });
          context.read<ProductsListBloc>().add(market_event.MarketFiltersChanged(
            priceFrom: priceFrom,
            priceTo: priceTo,
            listingTypes: listingTypes.toList(),
          ));
          Navigator.of(ctx).pop();
        },
        onReset: () {
          setState(() {
            _priceFrom = null;
            _priceTo = null;
            _listingTypes = {};
          });
          context.read<ProductsListBloc>().add(const market_event.MarketFiltersChanged());
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  void _handleSelectCategory(Category category) {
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

  Future<void> _handleSelectCategoryAsync(Category category) async {
    final nextBreadcrumb = [..._breadcrumb, category];
    final isLeaf = category.isLeaf;

    if (_isImmediatePostPath(nextBreadcrumb)) {
      if (!_ensureAuthenticatedForPosting()) {
        return;
      }
      final listingType = _resolveScenarioListingType(nextBreadcrumb);
      final isRequest = _isRequestMode(nextBreadcrumb);
      context.push(
        '/market/post?listingType=${Uri.encodeComponent(_listingTypeToApi(listingType))}&isRequest=${isRequest ? 'true' : 'false'}',
      );
      return;
    }

    if (_isImmediatePostedRequestsPath(nextBreadcrumb)) {
      final leaves = await _ensureLeafDescendantsLoaded(category.id);
      if (!mounted) {
        return;
      }

      final ids = <String>{category.id};
      ids.addAll(leaves.map((item) => item.id));

      setState(() {
        _selectedCategory = category;
        _breadcrumb = nextBreadcrumb;
        _showBranchProducts = true;
        _filterIncludedCategoryIds = {};
        _filterExcludedCategoryIds = {};
      });

      if (ids.length == 1 && ids.contains(category.id)) {
        context.read<ProductsListBloc>().add(
          market_event.SelectMarketCategory(category.id),
        );
        return;
      }

      context.read<ProductsListBloc>().add(
        market_event.SelectMarketCategories(ids.toList(growable: false)),
      );
      return;
    }

    setState(() {
      _selectedCategory = category;
      _breadcrumb = nextBreadcrumb;
      _showBranchProducts = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    if (!isLeaf) {
      await _loadChildrenForSelection(category.id);
      return;
    }

    if (_isPostFlowPath(nextBreadcrumb)) {
      if (!_ensureAuthenticatedForPosting()) {
        return;
      }
      final listingType = _resolveFormListingType(nextBreadcrumb);
      final isRequest = _isRequestMode(nextBreadcrumb);
      context.push(
        '/market/post?categoryId=${Uri.encodeComponent(category.id)}&categoryName=${Uri.encodeComponent(category.name)}&listingType=${Uri.encodeComponent(_listingTypeToApi(listingType))}&isRequest=${isRequest ? 'true' : 'false'}',
      );
      return;
    }

    final categoryIds = _resolveEquivalentLeafCategoryIds(nextBreadcrumb);
    if (categoryIds.length <= 1) {
      context.read<ProductsListBloc>().add(
        market_event.SelectMarketCategory(category.id),
      );
      return;
    }

    context.read<ProductsListBloc>().add(
      market_event.SelectMarketCategories(categoryIds),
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
    final isLeaf = targetCategory.isLeaf;
    final isPostFlow = _isPostFlowPath(nextBreadcrumb);

    setState(() {
      _selectedCategory = targetCategory;
      _breadcrumb = nextBreadcrumb;
      _showBranchProducts = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    if (!isLeaf) {
      await _loadChildrenForSelection(targetCategory.id);
      if (!mounted) {
        return;
      }
    }

    if (!isPostFlow && isLeaf) {
      final categoryIds = _resolveEquivalentLeafCategoryIds(nextBreadcrumb);
      if (categoryIds.length <= 1) {
        context.read<ProductsListBloc>().add(
          market_event.SelectMarketCategory(targetCategory.id),
        );
      } else {
        context.read<ProductsListBloc>().add(
          market_event.SelectMarketCategories(categoryIds),
        );
      }
    } else {
      context.read<ProductsListBloc>().add(
        const market_event.SelectMarketCategory(null),
      );
    }
  }

  void _handleViewBranchProducts() {
    unawaited(_handleViewBranchProductsAsync());
  }

  Future<void> _handleViewBranchProductsAsync() async {
    final category = _selectedCategory;
    if (category == null) {
      return;
    }

    var ids = _resolveEquivalentBranchLeafCategoryIds(_breadcrumb);
    if (ids.isEmpty) {
      ids = await _resolveViewAllTargetCategoryIdsAsync(category);
    }
    if (!mounted) {
      return;
    }

    if (ids.isEmpty) {
      if (kDebugMode) {
        debugPrint(
          'ViewAll[market] empty scope category=${category.id} breadcrumb=${_breadcrumb.map((c) => c.name).join(' > ')}',
        );
      }
      return;
    }

    if (!category.isLeaf && ids.length == 1 && ids.contains(category.id)) {
      setState(() {
        _showBranchProducts = true;
        _filterIncludedCategoryIds = {};
        _filterExcludedCategoryIds = {};
      });
      context.read<ProductsListBloc>().add(
        const market_event.SelectMarketCategory(null),
      );
      return;
    }

    setState(() {
      _showBranchProducts = true;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    context.read<ProductsListBloc>().add(
      market_event.SelectMarketCategories(ids),
    );

    if (kDebugMode) {
      debugPrint(
        'ViewAll[market] category=${category.id} scopedIds=${ids.length} breadcrumb=${_breadcrumb.map((c) => c.name).join(' > ')}',
      );
    }
  }

  Future<List<String>> _resolveViewAllTargetCategoryIdsAsync(
    Category category,
  ) async {
    if (category.parentId != null) {
      final leaves = await _ensureLeafDescendantsLoaded(category.id);
      final ids = <String>{category.id};
      ids.addAll(leaves.map((item) => item.id));

      if (!category.isLeaf && ids.length == 1 && ids.contains(category.id)) {
        final parentId = category.parentId;
        if (parentId != null) {
          await _loadChildrenForSelection(parentId);
          final siblings =
              _childrenByParent[_categoryCacheKey(parentId)] ?? const <Category>[];

          final fallbackIds = <String>{};
          for (final sibling in siblings) {
            if (sibling.isLeaf) {
              fallbackIds.add(sibling.id);
              continue;
            }

            final siblingLeaves = await _ensureLeafDescendantsLoaded(sibling.id);
            fallbackIds.addAll(siblingLeaves.map((item) => item.id));
          }

          if (fallbackIds.isNotEmpty) {
            return fallbackIds.toList(growable: false);
          }
        }
      }

      return ids.toList(growable: false);
    }

    await _loadChildrenForSelection(category.id);
    final children =
        _childrenByParent[_categoryCacheKey(category.id)] ?? const <Category>[];

    final ids = <String>{category.id};
    for (final child in children) {
      final childPath = <Category>[category, child];
      if (_isPostFlowPath(childPath)) {
        continue;
      }

      ids.add(child.id);
      final leaves = await _ensureLeafDescendantsLoaded(child.id);
      ids.addAll(leaves.map((item) => item.id));
    }

    return ids.toList(growable: false);
  }

  List<String> _resolveEquivalentBranchLeafCategoryIds(List<Category> breadcrumb) {
    if (breadcrumb.isEmpty) {
      return const <String>[];
    }

    final branchKey = _categoryPathKey(breadcrumb);
    final matchAllLeaves = branchKey.isEmpty;

    final ids = <String>{};
    final roots =
        _childrenByParent[_rootCategoryCacheKey] ?? const <Category>[];
    for (final root in roots) {
      _collectLeafIdsByPathPrefix(
        node: root,
        path: <Category>[root],
        branchKey: branchKey,
        matchAllLeaves: matchAllLeaves,
        output: ids,
      );
    }

    // Fallback for look/post split trees: match same leaf slugs under the same root.
    if (breadcrumb.length >= 2 && ids.isNotEmpty) {
      final rootSlug = breadcrumb.first.slug;
      final sourceLeafIds = Set<String>.from(ids);
      ids.addAll(
        _resolveEquivalentLeafIdsByRootAndLeafSlugs(
          rootSlug: rootSlug,
          sourceLeafIds: sourceLeafIds,
        ),
      );
    }

    return ids.toList(growable: false);
  }

  void _handleResetSelection() {
    setState(() {
      _selectedCategory = null;
      _breadcrumb = [];
      _showBranchProducts = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
    });

    context.read<ProductsListBloc>().add(
      const market_event.SelectMarketCategory(null),
    );
  }

  bool _isPostFlowPath(List<Category> breadcrumb) {
    return breadcrumb.any((c) => c.action == CategoryAction.post);
  }

  bool _isImmediatePostPath(List<Category> breadcrumb) {
    return breadcrumb.isNotEmpty &&
        breadcrumb.last.action == CategoryAction.post;
  }

  bool _isRequestMode(List<Category> breadcrumb) {
    if (breadcrumb.length < 2) return false;

    final branchSlug = breadcrumb[1].slug;
    return branchSlug == 'buy-request-specific-goods' ||
        branchSlug == 'free-request-stuff';
  }

  bool _isImmediatePostedRequestsPath(List<Category> breadcrumb) {
    if (breadcrumb.length < 2) {
      return false;
    }

    final branchSlug = breadcrumb[1].slug;
    return branchSlug == 'buy-posted-requests' || branchSlug == 'free-posted-requests';
  }

  ListingType _resolveScenarioListingType(List<Category> breadcrumb) {
    return breadcrumb.first.listingType;
  }

  ListingType _resolveFormListingType(List<Category> breadcrumb) {
    return breadcrumb.first.listingType;
  }

  String _listingTypeToApi(ListingType type) {
    switch (type) {
      case ListingType.buy:
        return 'buy';
      case ListingType.free:
        return 'free';
      case ListingType.sell:
        return 'sell';
    }
  }

  List<String> _resolveEquivalentLeafCategoryIds(List<Category> breadcrumb) {
    if (breadcrumb.isEmpty) {
      return const <String>[];
    }

    final leaf = breadcrumb.last;
    if (leaf.children.isNotEmpty) {
      return const <String>[];
    }

    final targetKey = _categoryPathKey(breadcrumb);
    if (targetKey.isEmpty) {
      return <String>[leaf.id];
    }

    final ids = <String>{};
    final roots =
        _childrenByParent[_rootCategoryCacheKey] ?? const <Category>[];
    for (final root in roots) {
      _collectLeafIdsByPathKey(
        node: root,
        path: <Category>[root],
        targetKey: targetKey,
        output: ids,
      );
    }

    if (ids.isEmpty) {
      return <String>[leaf.id];
    }

    if (breadcrumb.length >= 3) {
      ids.addAll(
        _resolveEquivalentLeafIdsByRootAndLeafSlugs(
          rootSlug: breadcrumb.first.slug,
          sourceLeafIds: <String>{leaf.id},
        ),
      );
    }

    return ids.toList(growable: false);
  }

  List<String> _resolveEquivalentLeafIdsByRootAndLeafSlugs({
    required String rootSlug,
    required Set<String> sourceLeafIds,
  }) {
    if (sourceLeafIds.isEmpty) {
      return const <String>[];
    }

    final rootNode = _findRootBySlug(rootSlug);
    if (rootNode == null) {
      return const <String>[];
    }

    final targetLeafSlugs = <String>{};
    for (final leafId in sourceLeafIds) {
      final leaf = _findLeafById(rootNode, leafId);
      if (leaf == null || leaf.slug.isEmpty) {
        continue;
      }
      targetLeafSlugs.add(leaf.slug);
    }

    if (targetLeafSlugs.isEmpty) {
      return const <String>[];
    }

    final matched = <String>{};
    _collectLeafIdsBySlugs(
      node: rootNode,
      slugs: targetLeafSlugs,
      output: matched,
    );

    return matched.toList(growable: false);
  }

  Category? _findRootBySlug(String rootSlug) {
    final roots = _childrenByParent[_rootCategoryCacheKey] ?? const <Category>[];
    for (final root in roots) {
      if (root.slug == rootSlug) {
        return root;
      }
    }
    return null;
  }

  Category? _findLeafById(Category node, String leafId) {
    if (node.id == leafId && node.children.isEmpty) {
      return node;
    }

    for (final child in node.children) {
      final found = _findLeafById(child, leafId);
      if (found != null) {
        return found;
      }
    }

    return null;
  }

  void _collectLeafIdsBySlugs({
    required Category node,
    required Set<String> slugs,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (node.slug.isNotEmpty && slugs.contains(node.slug)) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectLeafIdsBySlugs(
        node: child,
        slugs: slugs,
        output: output,
      );
    }
  }

  void _collectLeafIdsByPathKey({
    required Category node,
    required List<Category> path,
    required String targetKey,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (_categoryPathKey(path) == targetKey) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectLeafIdsByPathKey(
        node: child,
        path: <Category>[...path, child],
        targetKey: targetKey,
        output: output,
      );
    }
  }

  void _collectLeafIdsByPathPrefix({
    required Category node,
    required List<Category> path,
    required String branchKey,
    required bool matchAllLeaves,
    required Set<String> output,
  }) {
    if (node.children.isEmpty) {
      if (matchAllLeaves) {
        output.add(node.id);
        return;
      }

      final key = _categoryPathKey(path);
      if (key == branchKey || key.startsWith('$branchKey > ')) {
        output.add(node.id);
      }
      return;
    }

    for (final child in node.children) {
      _collectLeafIdsByPathPrefix(
        node: child,
        path: <Category>[...path, child],
        branchKey: branchKey,
        matchAllLeaves: matchAllLeaves,
        output: output,
      );
    }
  }

  String _categoryPathKey(List<Category> path) {
    if (path.isEmpty) {
      return '';
    }

    return path
        .skip(1)
        .map((item) => item.slug)
        .where((slug) => slug.isNotEmpty)
        .join(' > ');
  }

  String _categoryCacheKey(String? parentId) {
    return parentId ?? _rootCategoryCacheKey;
  }

  Future<List<Category>> _ensureChildrenLoaded({
    required String? parentId,
    bool force = false,
  }) async {
    final key = _categoryCacheKey(parentId);
    if (!force && _childrenByParent.containsKey(key)) {
      return _childrenByParent[key] ?? const <Category>[];
    }

    final childrenResult = await getIt<GetMarketCategoryChildrenUseCase>()(
      GetMarketCategoryChildrenParams(parentId: parentId),
    );
    final categories = childrenResult.fold<List<Category>>((_) => [], (v) => v);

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

  Future<List<Category>> _ensureLeafDescendantsLoaded(String categoryId) async {
    if (_leafDescendantsByCategory.containsKey(categoryId)) {
      return _leafDescendantsByCategory[categoryId] ?? const <Category>[];
    }

    final leavesResult = await getIt<GetMarketLeafCategoriesUseCase>()(categoryId);
    final leaves = leavesResult.fold<List<Category>>((_) => [], (v) => v);

    if (mounted) {
      setState(() {
        _leafDescendantsByCategory[categoryId] = leaves;
      });
    } else {
      _leafDescendantsByCategory[categoryId] = leaves;
    }

    return leaves;
  }

  void _showCategoryPicker() {
    if (_isLeafLevel) return;
    final options = _visibleCategories.where((c) => c.action != CategoryAction.post).toList();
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

  void _onTabChanged(market_event.MarketTab tab) {
    if (_activeTab == tab) {
      return;
    }

    // Require auth before switching to "My Market"
    if (tab == market_event.MarketTab.myMarket) {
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
      _showBranchProducts = false;
      _filterIncludedCategoryIds = {};
      _filterExcludedCategoryIds = {};
      _filterDistanceKm = null;
      _priceFrom = null;
      _priceTo = null;
      _listingTypes = {};
      _sortBy = 'Newest';
    });

    context.read<ProductsListBloc>().add(market_event.ChangeMarketTab(tab));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF2E6DA4),
        body: SafeArea(
        child: BlocBuilder<ProductsListBloc, ProductsListState>(
            buildWhen: (previous, current) =>
                previous.searchQuery != current.searchQuery,
            builder: (context, state) {
            Widget buildMarketContent() {
              return Container(
                color: const Color(0xFFF1F5FA),
                child: _MarketSection(
                  visibleCategories: _visibleCategories,
                  selectedCategory: _selectedCategory,
                  breadcrumb: _breadcrumb,
                  isLeafLevel: _isLeafLevel,
                  isPostFlow: _isPostFlow,
                  isCategoriesLoading: _isCategoriesLoading,
                  categoriesError: _categoriesError,
                  onRetryCategories: _loadCategoriesTree,
                  hasTopBreadcrumbs: _breadcrumb.isNotEmpty,
                  canViewBranchProducts: _canViewBranchProducts,
                  showBranchProducts: _showBranchProducts,
                  isAdsMode: _isAdsMode,
                  searchQuery: state.searchQuery,
                  onSelectCategory: _handleSelectCategory,
                  onViewBranchProducts: _handleViewBranchProducts,
                  filterIncludedLeafIds: _filterIncludedLeafIds,
                  filterExcludedLeafIds: _filterExcludedLeafIds,
                  filterDistanceKm: _filterDistanceKm,
                  priceActive: _priceFrom != null || _priceTo != null || _listingTypes.isNotEmpty,
                  sortBy: _sortBy,
                  onTapCategoryFilter: _showCategoryPicker,
                  onTapLocationFilter: _showDistanceFilterSheet,
                  onTapPriceFilter: _showMarketFilterSheet,
                  onTapSort: () => _showStringPicker(
                    title: l10n.commonSortBy,
                    options: const [
                      'Newest',
                      'Oldest',
                      'Price: low to high',
                      'Price: high to low',
                    ],
                    displayOptions: [
                      l10n.commonSortNewest,
                      l10n.commonSortOldest,
                      l10n.commonSortPriceLow,
                      l10n.commonSortPriceHigh,
                    ],
                    selected: _sortBy,
                    onSelected: (value) {
                      final sort = value ?? 'Newest';
                      setState(() => _sortBy = sort);
                      context.read<ProductsListBloc>().add(market_event.ChangeMarketSortBy(sort));
                    },
                    anyLabel: l10n.commonSortNewest,
                  ),
                  onTapResetFilters: _resetFilters,
                  onSelectBreadcrumb: _handleSelectBreadcrumb,
                  onResetSelection: _handleResetSelection,
                ),
              );
            }

            Widget buildMyMarketContent() {
              return Container(
                color: const Color(0xFFF1F5FA),
                child: _MyMarketSection(
                  searchQuery: state.searchQuery,
                  filterIncludedLeafIds: _filterIncludedLeafIds,
                  filterExcludedLeafIds: _filterExcludedLeafIds,
                  filterDistanceKm: _filterDistanceKm,
                  priceActive: _priceFrom != null || _priceTo != null || _listingTypes.isNotEmpty,
                  sortBy: _sortBy,
                  onTapCategoryFilter: _showCategoryPicker,
                  onTapLocationFilter: _showDistanceFilterSheet,
                  onTapPriceFilter: _showMarketFilterSheet,
                  onTapSort: () => _showStringPicker(
                    title: l10n.commonSortBy,
                    options: const [
                      'Newest',
                      'Oldest',
                      'Price: low to high',
                      'Price: high to low',
                    ],
                    displayOptions: [
                      l10n.commonSortNewest,
                      l10n.commonSortOldest,
                      l10n.commonSortPriceLow,
                      l10n.commonSortPriceHigh,
                    ],
                    selected: _sortBy,
                    onSelected: (value) {
                      final sort = value ?? 'Newest';
                      setState(() => _sortBy = sort);
                      context.read<ProductsListBloc>().add(market_event.ChangeMarketSortBy(sort));
                    },
                    anyLabel: l10n.commonSortNewest,
                  ),
                  onTapResetFilters: _resetFilters,
                ),
              );
            }

            return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MarketTabs(
                activeTab: _activeTab,
                onChanged: _onTabChanged,
              ),
              Expanded(
                child: _activeTab == market_event.MarketTab.myMarket
                  ? buildMyMarketContent()
                  : buildMarketContent(),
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

class _MarketTabs extends StatelessWidget {
  final market_event.MarketTab activeTab;
  final ValueChanged<market_event.MarketTab> onChanged;

  const _MarketTabs({required this.activeTab, required this.onChanged});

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
                label: AppLocalizations.of(context)!.marketTabMarket,
                isActive: activeTab == market_event.MarketTab.market,
                onTap: () => onChanged(market_event.MarketTab.market),
              ),
            ),
            Expanded(
              child: _TabButton(
                label: AppLocalizations.of(context)!.marketTabMyMarket,
                isActive: activeTab == market_event.MarketTab.myMarket,
                onTap: () => onChanged(market_event.MarketTab.myMarket),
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

class _MarketSection extends StatelessWidget {
  final List<Category> visibleCategories;
  final Category? selectedCategory;
  final List<Category> breadcrumb;
  final bool isLeafLevel;
  final bool isPostFlow;
  final bool isCategoriesLoading;
  final String? categoriesError;
  final Future<void> Function() onRetryCategories;
  final ValueChanged<Category> onSelectCategory;
  final VoidCallback onViewBranchProducts;
  final String searchQuery;
  final bool hasTopBreadcrumbs;
  final bool canViewBranchProducts;
  final bool showBranchProducts;
  final bool isAdsMode;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final bool priceActive;
  final String sortBy;
  final VoidCallback onTapCategoryFilter;
  final VoidCallback onTapLocationFilter;
  final VoidCallback onTapPriceFilter;
  final VoidCallback onTapSort;
  final VoidCallback onTapResetFilters;
  final ValueChanged<int> onSelectBreadcrumb;
  final VoidCallback onResetSelection;

  const _MarketSection({
    required this.visibleCategories,
    required this.selectedCategory,
    required this.breadcrumb,
    required this.isLeafLevel,
    required this.isPostFlow,
    required this.isCategoriesLoading,
    required this.categoriesError,
    required this.onRetryCategories,
    required this.onSelectCategory,
    required this.onViewBranchProducts,
    required this.searchQuery,
    required this.hasTopBreadcrumbs,
    required this.canViewBranchProducts,
    required this.showBranchProducts,
    required this.isAdsMode,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.priceActive,
    required this.sortBy,
    required this.onTapCategoryFilter,
    required this.onTapLocationFilter,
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
      return _StatusText(categoriesError!);
    }

    if (!isAdsMode) {
      final isRootScreen = selectedCategory == null && !showBranchProducts;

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
                  _Header(
                    title: isPostFlow
                        ? AppLocalizations.of(context)!.marketCreateListingTitle
                        : AppLocalizations.of(context)!.jobsBrowseModeTitle,
                    subtitle: isPostFlow
                        ? AppLocalizations.of(context)!.marketSelectCategoryPosting
                        : AppLocalizations.of(context)!.jobsBrowseCategorySubtitle,
                  ),
                  const SizedBox(height: 12),
                  if (!isRootScreen)
                    _PaddedSearchBar(initialValue: searchQuery),
                  if (hasTopBreadcrumbs && canViewBranchProducts)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: onViewBranchProducts,
                          icon: const Icon(Icons.list_alt_rounded),
                          label: Text(AppLocalizations.of(context)!.commonViewAllInSection),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (!showBranchProducts)
                    _CategorySection(
                      categories: visibleCategories,
                      isLeafLevel: isLeafLevel,
                      onSelectCategory: onSelectCategory,
                    ),
                  if ((isLeafLevel && !isPostFlow) || showBranchProducts)
                    _ProductsFeed(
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
                    _PaddedSearchBar(initialValue: searchQuery),
                    const SizedBox(height: 10),
                    _FiltersBar(
                      categoryActive: filterIncludedLeafIds.isNotEmpty || filterExcludedLeafIds.isNotEmpty,
                      showCategoryFilter: !isLeafLevel,
                      locationActive: filterDistanceKm != null,
                      priceActive: priceActive,
                      sortBy: sortBy,
                      onTapCategory: onTapCategoryFilter,
                      onTapLocation: onTapLocationFilter,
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
                    if (hasTopBreadcrumbs && canViewBranchProducts)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: onViewBranchProducts,
                            icon: const Icon(Icons.list_alt_rounded),
                            label: Text(AppLocalizations.of(context)!.commonViewAllInSection),
                          ),
                        ),
                      ),
                    if (hasTopBreadcrumbs && canViewBranchProducts)
                      const SizedBox(height: 6),
                    if (!showBranchProducts)
                      _CategorySection(
                        categories: visibleCategories,
                        isLeafLevel: isLeafLevel,
                        onSelectCategory: onSelectCategory,
                      ),
                    if ((isLeafLevel && !isPostFlow) || showBranchProducts)
                      _ProductsFeed(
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

class _MyMarketSection extends StatelessWidget {
  final String searchQuery;
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final bool priceActive;
  final String sortBy;
  final VoidCallback onTapCategoryFilter;
  final VoidCallback onTapLocationFilter;
  final VoidCallback onTapPriceFilter;
  final VoidCallback onTapSort;
  final VoidCallback onTapResetFilters;

  const _MyMarketSection({
    required this.searchQuery,
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    required this.filterDistanceKm,
    required this.priceActive,
    required this.sortBy,
    required this.onTapCategoryFilter,
    required this.onTapLocationFilter,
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
        _PaddedSearchBar(initialValue: searchQuery),
        const SizedBox(height: 10),
        _FiltersBar(
          categoryActive: filterIncludedLeafIds.isNotEmpty || filterExcludedLeafIds.isNotEmpty,
          showCategoryFilter: false,
          locationActive: filterDistanceKm != null,
          priceActive: priceActive,
          sortBy: sortBy,
          onTapCategory: onTapCategoryFilter,
          onTapLocation: onTapLocationFilter,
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
                builder: (scrollController) => _MyProductsFeed(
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

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;

  const _Header({required this.title, required this.subtitle});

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
          hintText: AppLocalizations.of(context)!.marketSearchHint,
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
                    context.read<ProductsListBloc>().add(
                      market_event.SearchQueryChanged(''),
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
            context.read<ProductsListBloc>().add(
              market_event.SearchQueryChanged(value),
            );
          });
        },
      ),
    );
  }
}

class _BreadcrumbsRow extends StatefulWidget {
  final List<Category> breadcrumb;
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
      if (!_scrollController.hasClients) return;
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
        label: AppLocalizations.of(context)!.marketTabMarket.toUpperCase(),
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
  final List<Category> categories;
  final bool isLeafLevel;
  final ValueChanged<Category> onSelectCategory;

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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: categories
            .asMap()
            .entries
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MarketCategoryCard(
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

class _FiltersBar extends StatelessWidget {
  final bool categoryActive;
  final bool showCategoryFilter;
  final bool locationActive;
  final bool priceActive;
  final String sortBy;
  final VoidCallback onTapCategory;
  final VoidCallback onTapLocation;
  final VoidCallback onTapPrice;
  final VoidCallback onTapReset;

  const _FiltersBar({
    required this.categoryActive,
    this.showCategoryFilter = true,
    required this.locationActive,
    required this.priceActive,
    required this.sortBy,
    required this.onTapCategory,
    required this.onTapLocation,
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
                        locationActive ||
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

class _ProductsFeed extends StatefulWidget {
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final String sortBy;
  final ScrollController? scrollController;

  const _ProductsFeed({
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    this.filterDistanceKm,
    required this.sortBy,
    this.scrollController,
  });

  @override
  State<_ProductsFeed> createState() => _ProductsFeedState();
}

class _ProductsFeedState extends State<_ProductsFeed> {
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
  void didUpdateWidget(_ProductsFeed old) {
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
        final bloc = context.read<ProductsListBloc>();
        if (bloc.state.hasMore && !bloc.state.isLoadingMore) {
          bloc.add(const market_event.LoadMoreProducts());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductsListBloc, ProductsListState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.isLoadingMore != current.isLoadingMore ||
          previous.errorMessage != current.errorMessage ||
          previous.products != current.products,
      builder: (context, state) {
        if (state.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
          return _StatusText(state.errorMessage!);
        }

        final userLocation = context.read<MapBloc>().state.currentLocation;
        final allVisible = _applyProductFiltersAndSort(
          products: state.products,
          filterIncludedLeafIds: widget.filterIncludedLeafIds,
          filterExcludedLeafIds: widget.filterExcludedLeafIds,
          filterDistanceKm: widget.filterDistanceKm,
          userLocation: userLocation,
          sortBy: widget.sortBy,
        );

        if (allVisible.isEmpty && !state.isLoadingMore) {
          return _StatusText(AppLocalizations.of(context)!.marketNoListings);
        }

        _totalCount = allVisible.length;
        final displayed = widget.scrollController != null
            ? allVisible.take(_visibleCount).toList()
            : allVisible;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ProductsList(products: displayed),
            if (widget.scrollController != null && _visibleCount < allVisible.length)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (state.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        );
      },
    );
  }
}

class _MyProductsFeed extends StatefulWidget {
  final Set<String> filterIncludedLeafIds;
  final Set<String> filterExcludedLeafIds;
  final double? filterDistanceKm;
  final String sortBy;
  final ScrollController? scrollController;

  const _MyProductsFeed({
    required this.filterIncludedLeafIds,
    required this.filterExcludedLeafIds,
    this.filterDistanceKm,
    required this.sortBy,
    this.scrollController,
  });

  @override
  State<_MyProductsFeed> createState() => _MyProductsFeedState();
}

class _MyProductsFeedState extends State<_MyProductsFeed> {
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
  void didUpdateWidget(_MyProductsFeed old) {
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
        final bloc = context.read<ProductsListBloc>();
        if (bloc.state.hasMore && !bloc.state.isLoadingMore) {
          bloc.add(const market_event.LoadMoreProducts());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductsListBloc, ProductsListState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.isLoadingMore != current.isLoadingMore ||
          previous.errorMessage != current.errorMessage ||
          previous.products != current.products,
      builder: (context, state) {
        if (state.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
          return _StatusText(state.errorMessage!);
        }

        final userLocation = context.read<MapBloc>().state.currentLocation;
        final allVisible = _applyProductFiltersAndSort(
          products: state.products,
          filterIncludedLeafIds: widget.filterIncludedLeafIds,
          filterExcludedLeafIds: widget.filterExcludedLeafIds,
          filterDistanceKm: widget.filterDistanceKm,
          userLocation: userLocation,
          sortBy: widget.sortBy,
        );

        if (allVisible.isEmpty && !state.isLoadingMore) {
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.55,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.work_outline, size: 48, color: Color(0xFF7B8BA0)),
                  const SizedBox(height: 12),
                  _StatusText(AppLocalizations.of(context)!.marketNoListingsYet),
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
            _ProductsList(products: displayed),
            if (widget.scrollController != null && _visibleCount < allVisible.length)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (state.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        );
      },
    );
  }
}

List<Product> _applyProductFiltersAndSort({
  required List<Product> products,
  required Set<String> filterIncludedLeafIds,
  required Set<String> filterExcludedLeafIds,
  required double? filterDistanceKm,
  required Location? userLocation,
  required String sortBy,
}) {
  var filtered = List<Product>.from(products);

  if (filterIncludedLeafIds.isNotEmpty) {
    filtered = filtered
        .where((product) => filterIncludedLeafIds.contains(product.categoryId))
        .toList();
  }

  if (filterExcludedLeafIds.isNotEmpty) {
    filtered = filtered
        .where((product) => !filterExcludedLeafIds.contains(product.categoryId))
        .toList();
  }

  if (filterDistanceKm != null && userLocation != null) {
    filtered = filtered.where((product) {
      final lat = product.latitude;
      final lon = product.longitude;
      if (lat == null || lon == null) return false;
      final dist = userLocation.distanceTo(Location(latitude: lat, longitude: lon));
      return dist <= filterDistanceKm;
    }).toList();
  }

  return filtered;
}

int _sortNumericId(String id) {
  return int.tryParse(id) ?? 0;
}

DateTime _sortCreatedAt(Product product) {
  return product.createdAt ??
      DateTime.fromMillisecondsSinceEpoch(_sortNumericId(product.id));
}

class _ProductsList extends StatelessWidget {
  final List<Product> products;

  const _ProductsList({required this.products});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: products.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final product = products[index];
          void refresh() {
            context.read<ProductsListBloc>().add(const market_event.LoadMarket());
          }

          return ProductCard(
            product: product,
            onTap: () => _openProductDetails(context, product),
            onRequestTap: () => _openProductDetails(context, product),
            onEditTap: () =>
                context.push('/market/post?productId=${product.id}'),
            onRequestLiveTap: () => handleListingRequestLive(
              context: context,
              type: 'market',
              id: product.id.toString(),
              onDone: refresh,
            ),
            onStartLiveTrackingTap: () => handleListingStartApprovedLive(
              context: context,
              type: 'market',
              id: product.id.toString(),
              onDone: refresh,
            ),
            onStopLiveTrackingTap: () => handleListingStopLive(
              context: context,
              type: 'market',
              id: product.id.toString(),
              onDone: refresh,
            ),
            onToggleActiveTap: () => handleListingToggleActive(
              context: context,
              type: 'market',
              id: product.id.toString(),
              currentlyActive: product.status.toUpperCase() == 'ACTIVE',
              onDone: refresh,
            ),
            onDeleteTap: () => handleListingDelete(
              context: context,
              type: 'market',
              id: product.id.toString(),
              onDone: refresh,
            ),
            onMapTap: () {
              final coordinates = _extractCoordinates(product);
              if (coordinates != null) {
                context.go(
                  '/map?lat=${coordinates.lat.toStringAsFixed(6)}&lon=${coordinates.lon.toStringAsFixed(6)}',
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

  void _openProductDetails(BuildContext context, Product product) {
    final id = product.id.trim();
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.marketDetailsUnavailable)),
      );
      return;
    }

    try {
      context.pushNamed('product-details', pathParameters: {'id': id});
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.marketFailedOpenDetails)),
      );
    }
  }
}

({double lat, double lon})? _extractCoordinates(Product product) {
  final directLat = product.latitude;
  final directLon = product.longitude;
  if (directLat != null && directLon != null) {
    if (directLat >= -90 &&
        directLat <= 90 &&
        directLon >= -180 &&
        directLon <= 180) {
      return (lat: directLat, lon: directLon);
    }
  }

  final match = RegExp(
    r'(-?\d{1,2}\.\d+)\s*[,;]\s*(-?\d{1,3}\.\d+)',
  ).firstMatch(product.location);
  if (match == null) {
    return null;
  }

  final lat = double.tryParse(match.group(1)!);
  final lon = double.tryParse(match.group(2)!);
  if (lat == null || lon == null) {
    return null;
  }
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
    return null;
  }

  return (lat: lat, lon: lon);
}

bool _hasMapCoordinates(Product product) {
  return _extractCoordinates(product) != null;
}

class _StatusText extends StatelessWidget {
  final String text;

  const _StatusText(this.text);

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

// ─── Market filter bottom sheet ──────────────────────────────────────────────

class _MarketFilterSheet extends StatefulWidget {
  const _MarketFilterSheet({
    required this.l10n,
    required this.priceFrom,
    required this.priceTo,
    required this.listingTypes,
    required this.onApply,
    required this.onReset,
  });

  final AppLocalizations l10n;
  final double? priceFrom;
  final double? priceTo;
  final Set<String> listingTypes;
  final void Function(double? priceFrom, double? priceTo, Set<String> listingTypes) onApply;
  final VoidCallback onReset;

  @override
  State<_MarketFilterSheet> createState() => _MarketFilterSheetState();
}

class _MarketFilterSheetState extends State<_MarketFilterSheet> {
  late final TextEditingController _priceFromCtrl;
  late final TextEditingController _priceToCtrl;
  late Set<String> _draftTypes;

  @override
  void initState() {
    super.initState();
    _priceFromCtrl = TextEditingController(
        text: _formatPrice(widget.priceFrom?.toStringAsFixed(0) ?? ''));
    _priceToCtrl = TextEditingController(
        text: _formatPrice(widget.priceTo?.toStringAsFixed(0) ?? ''));
    _draftTypes = Set<String>.from(widget.listingTypes);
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
      _draftTypes.isNotEmpty ||
      _priceFromCtrl.text.trim().isNotEmpty ||
      _priceToCtrl.text.trim().isNotEmpty;

  void _toggleType(String key) {
    setState(() {
      if (_draftTypes.contains(key)) {
        _draftTypes.remove(key);
      } else {
        _draftTypes.add(key);
      }
    });
  }

  void _apply() {
    final rawFrom = _priceFromCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final rawTo = _priceToCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    widget.onApply(
      rawFrom.isEmpty ? null : double.tryParse(rawFrom),
      rawTo.isEmpty ? null : double.tryParse(rawTo),
      Set<String>.from(_draftTypes),
    );
  }

  Widget _chip(String key, String label) {
    final isOn = _draftTypes.contains(key);
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Material(
        color: isOn ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
              color: isOn ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED)),
        ),
        child: InkWell(
          onTap: () => _toggleType(key),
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

  Widget _priceField({required TextEditingController ctrl, required String hint}) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        _MarketPriceFormatter(),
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
    final listingTypeItems = <({String key, String label})>[
      (key: 'sell', label: l10n.mapFilterSell),
      (key: 'buy', label: l10n.mapFilterBuy),
      (key: 'free', label: l10n.mapFilterFree),
    ];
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
                    l10n.mapFilterListingType,
                    style: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3552)),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    children: listingTypeItems.map((e) => _chip(e.key, e.label)).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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

class _MarketPriceFormatter extends TextInputFormatter {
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
            _MarketSectionShell(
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
                  _MarketRadiusMiniMap(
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

class _MarketSectionShell extends StatelessWidget {
  const _MarketSectionShell({required this.child});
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

class _MarketRadiusMiniMap extends StatefulWidget {
  const _MarketRadiusMiniMap({
    required this.radiusKm,
    required this.currentLocation,
  });

  final double radiusKm;
  final Location? currentLocation;

  @override
  State<_MarketRadiusMiniMap> createState() => _MarketRadiusMiniMapState();
}

class _MarketRadiusMiniMapState extends State<_MarketRadiusMiniMap> {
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
  void didUpdateWidget(_MarketRadiusMiniMap old) {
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
  final List<Category> categories;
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
  final Category category;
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
