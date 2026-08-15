import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum PickerHierarchyScope { jobs, market, services }

class PickerHierarchyCacheEntry {
  final String version;
  final List<Map<String, dynamic>> tree;

  const PickerHierarchyCacheEntry({
    required this.version,
    required this.tree,
  });
}

class PickerHierarchyCacheService {
  final SharedPreferences _prefs;

  /// Expected JSON fields per scope — derived directly from each model's toJson.
  /// Cache is automatically invalidated when a node's fields no longer match.
  /// Update this set when you add or remove fields in the corresponding model.
  // Only fields guaranteed present in both the raw API response AND the
  // Flutter-cached toJson() output.  gradientStart/gradientEnd are omitted
  // for jobs because the backend does not return them (the model defaults
  // them client-side), so the bundled asset JSON would fail validation.
  static const Map<PickerHierarchyScope, Set<String>> _expectedFields = {
    PickerHierarchyScope.jobs: {
      'id', 'slug', 'name', 'description', 'parentId', 'level', 'isLeaf', 'action',
    },
    PickerHierarchyScope.market: {
      'id', 'slug', 'name', 'description', 'listingType', 'action',
      'parentId', 'level', 'isLeaf', 'gradientStart', 'gradientEnd',
    },
    PickerHierarchyScope.services: {
      'id', 'name', 'description', 'action',
      'parentId', 'level', 'isLeaf', 'gradientStart', 'gradientEnd',
    },
  };

  PickerHierarchyCacheService(this._prefs);

  /// Recursively finds the first leaf node (no children) in the tree.
  Map<String, dynamic>? _findFirstLeaf(List<Map<String, dynamic>> nodes) {
    for (final node in nodes) {
      final children = node['children'];
      if (children is List && children.isNotEmpty) {
        final leaf = _findFirstLeaf(
          children.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(),
        );
        if (leaf != null) return leaf;
      } else {
        return node;
      }
    }
    return null;
  }

  bool _schemaValid(PickerHierarchyScope scope, List<Map<String, dynamic>> tree) {
    final expected = _expectedFields[scope];
    if (expected == null) return true;
    final leaf = _findFirstLeaf(tree);
    if (leaf == null) return false;
    return leaf.keys.toSet().containsAll(expected);
  }

  /// Read the cached entry for [scope] using [locale] as the cache key.
  /// Locale is passed explicitly to avoid race conditions when multiple
  /// concurrent prewarm operations run for different locales.
  Future<PickerHierarchyCacheEntry?> read(
    PickerHierarchyScope scope, {
    required String locale,
  }) async {
    try {
      final key = _keyFor(scope, _normalizeLocale(locale));
      final raw = _prefs.getString(key);
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }

      final map = Map<String, dynamic>.from(decoded);
      final version = map['version']?.toString().trim() ?? '';
      final rawTree = map['tree'];
      if (version.isEmpty || rawTree is! List) {
        return null;
      }

      final tree = rawTree
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);

      if (tree.isEmpty) {
        return null;
      }

      if (!_schemaValid(scope, tree)) {
        // Cached data is missing fields expected by the current model — drop it.
        await _prefs.remove(key);
        return null;
      }

      return PickerHierarchyCacheEntry(version: version, tree: tree);
    } catch (_) {
      return null;
    }
  }

  /// Write [tree] for [scope] under [locale]-keyed cache entry.
  /// Locale is passed explicitly to prevent concurrent prewarms from
  /// writing data under the wrong locale key.
  Future<void> write({
    required PickerHierarchyScope scope,
    required String locale,
    required String version,
    required List<Map<String, dynamic>> tree,
  }) async {
    final normalizedVersion = version.trim();
    if (normalizedVersion.isEmpty || tree.isEmpty) {
      return;
    }

    final payload = jsonEncode({
      'version': normalizedVersion,
      'tree': tree,
    });

    await _prefs.setString(_keyFor(scope, _normalizeLocale(locale)), payload);
  }

  Future<void> clear(PickerHierarchyScope scope, {required String locale}) async {
    await _prefs.remove(_keyFor(scope, _normalizeLocale(locale)));
  }

  /// Clears caches for ALL known locales for [scope].
  Future<void> clearAllLocales(PickerHierarchyScope scope) async {
    for (final locale in _knownLocales) {
      await _prefs.remove(_keyFor(scope, locale));
    }
  }

  /// Clears ALL scopes for ALL known locales.
  Future<void> clearEverything() async {
    for (final scope in PickerHierarchyScope.values) {
      await clearAllLocales(scope);
    }
  }

  static const List<String> _knownLocales = ['ru', 'uz', 'en'];

  static String _normalizeLocale(String locale) {
    final l = locale.trim().toLowerCase();
    return l.isNotEmpty ? l : 'ru';
  }

  String _keyFor(PickerHierarchyScope scope, String locale) {
    switch (scope) {
      case PickerHierarchyScope.jobs:
        return 'phc_jobs_$locale';
      case PickerHierarchyScope.market:
        return 'phc_market_$locale';
      case PickerHierarchyScope.services:
        return 'phc_services_$locale';
    }
  }
}
