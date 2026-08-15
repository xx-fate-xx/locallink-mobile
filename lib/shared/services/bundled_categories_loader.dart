import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'picker_hierarchy_cache_service.dart';

/// Loads bundled category JSON assets that ship with the app.
///
/// Assets are stored at assets/data/categories_{scope}_{locale}.json
/// and contain { "version": "...", "tree": [...] }.
///
/// Use this as a first-launch fallback: if SharedPreferences has no cached
/// tree yet, seed it from the bundled file so the user never sees a blank
/// category picker even when the device is offline.
class BundledCategoriesLoader {
  const BundledCategoriesLoader();

  static const List<String> _knownLocales = ['ru', 'uz', 'en'];

  /// Returns the asset path for the given [scope] + [locale] bundle.
  static String assetPath(PickerHierarchyScope scope, String locale) {
    final normalizedLocale = _knownLocales.contains(locale) ? locale : 'ru';
    final scopeName = _scopeName(scope);
    return 'assets/data/categories_${scopeName}_$normalizedLocale.json';
  }

  static String _scopeName(PickerHierarchyScope scope) {
    switch (scope) {
      case PickerHierarchyScope.jobs:
        return 'jobs';
      case PickerHierarchyScope.market:
        return 'market';
      case PickerHierarchyScope.services:
        return 'services';
    }
  }

  /// Reads the bundled JSON asset for [scope] and [locale].
  ///
  /// Returns `null` if the asset is missing or malformed.
  Future<PickerHierarchyCacheEntry?> load(
    PickerHierarchyScope scope, {
    required String locale,
  }) async {
    try {
      final path = assetPath(scope, locale);
      final raw = await rootBundle.loadString(path);
      if (raw.trim().isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;

      final map = Map<String, dynamic>.from(decoded);
      final version = map['version']?.toString().trim() ?? '';
      final rawTree = map['tree'];
      if (version.isEmpty || rawTree is! List) return null;

      final tree = rawTree
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);

      if (tree.isEmpty) return null;

      return PickerHierarchyCacheEntry(version: version, tree: tree);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('📦 BundledCategoriesLoader.load error [$scope/$locale]: $e');
      }
      return null;
    }
  }

  /// Seeds [cacheService] with bundled data for [scope] + [locale]
  /// **only if** the cache is currently empty.
  ///
  /// Returns `true` if the cache was seeded, `false` if skipped (already had data).
  Future<bool> seedIfEmpty(
    PickerHierarchyCacheService cacheService,
    PickerHierarchyScope scope, {
    required String locale,
  }) async {
    final existing = await cacheService.read(scope, locale: locale);
    if (existing != null) return false;

    final entry = await load(scope, locale: locale);
    if (entry == null) return false;

    await cacheService.write(
      scope: scope,
      locale: locale,
      version: entry.version,
      tree: entry.tree,
    );
    if (kDebugMode) {
      debugPrint(
        '📦 BundledCategoriesLoader: seeded [$scope/$locale] v=${entry.version}',
      );
    }
    return true;
  }
}
