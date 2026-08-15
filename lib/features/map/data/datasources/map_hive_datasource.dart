import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../models/map_marker_model.dart';

/// Локальный источник данных для карты на основе Hive
/// Хранит маркеры персистентно
class MapHiveDataSource {
  static const String _boxName = 'map_markers';
  static const String _markerKeyPrefix = 'marker_';

  // Singleton instance
  static final MapHiveDataSource _instance = MapHiveDataSource._internal();
  factory MapHiveDataSource() => _instance;
  MapHiveDataSource._internal();

  bool _isInitialized = false;

  /// Инициализация БД
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Открываем box
      final box = await Hive.openBox(_boxName);
      debugPrint(
        '📦 MapHiveDataSource: Box "$_boxName" opened. Count: ${box.length}',
      );

      // Если пусто — сидим данными
      if (box.isEmpty) {
        debugPrint('🌱 MapHiveDataSource: Box empty, seeding data...');
        await _seedInitialData(box);
      }

      _isInitialized = true;
    } catch (e) {
      debugPrint('❌ MapHiveDataSource Error: $e');
      rethrow;
    }
  }

  /// Получить box (helper)
  Box get _box {
    if (!Hive.isBoxOpen(_boxName)) {
      throw HiveError('Box "$_boxName" is not open. Call init() first.');
    }
    return Hive.box(_boxName);
  }

  String _storageKeyForId(int id) => '$_markerKeyPrefix$id';

  // ═══════════════════════════════════════════════════════════════
  //                         CRUD
  // ═══════════════════════════════════════════════════════════════

  /// Получить все маркеры
  List<MapMarkerModel> getAllMarkers() {
    return _box.values
        .map(
          (e) => MapMarkerModel.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  /// Получить маркеры по типу
  List<MapMarkerModel> getMarkersByType(MarkerType type) {
    // В Hive нет индексов, поэтому фильтруем в памяти (для small data ok)
    return getAllMarkers().where((m) => m.type == type).toList();
  }

  /// Получить маркеры поблизости
  List<MapMarkerModel> getMarkersNearby({
    required Location center,
    required double radiusKm,
    MarkerType? type,
  }) {
    final all = getAllMarkers();
    return all.where((marker) {
      if (type != null && marker.type != type) return false;
      final distance = center.distanceTo(marker.location);
      return distance <= radiusKm;
    }).toList();
  }

  /// Получить маркер по ID
  MapMarkerModel? getMarkerById(int id) {
    final data = _box.get(_storageKeyForId(id)) ?? _box.get(id);
    if (data == null) return null;
    return MapMarkerModel.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Добавить/Обновить маркер
  Future<void> saveMarker(MapMarkerModel marker) async {
    await _box.put(_storageKeyForId(marker.id), marker.toJson());
  }

  /// Добавить новый (генерирует ID)
  /// Добавить новый (генерирует ID)
  Future<MapMarkerModel> addMarker(MapMarkerModel marker) async {
    final id = DateTime.now().millisecondsSinceEpoch;
    final newEntity = marker.copyWith(id: id);
    final newModel = MapMarkerModel.fromEntity(newEntity);
    await _box.put(_storageKeyForId(id), newModel.toJson());
    return newModel;
  }

  /// Удалить маркер
  Future<void> deleteMarker(int id) async {
    await _box.delete(_storageKeyForId(id));
    await _box.delete(id);
  }

  /// Поиск маркеров
  List<MapMarkerModel> searchMarkers(String query) {
    final lowerQuery = query.toLowerCase();
    return getAllMarkers().where((m) {
      return m.title.toLowerCase().contains(lowerQuery) ||
          m.description.toLowerCase().contains(lowerQuery) ||
          (m.category?.toLowerCase().contains(lowerQuery) ?? false);
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════
  //                         SEED DATA
  // ═══════════════════════════════════════════════════════════════

  Future<void> _seedInitialData(Box box) async {
    // Собираем все тестовые маркеры
    final allMarkers = [
      ..._jobMarkers,
      ..._poputiMarkers,
      ..._eventsMarkers,
      _testMarker, // Добавлен программно
    ];

    final Map<String, Map<String, dynamic>> map = {};
    for (final m in allMarkers) {
      map[_storageKeyForId(m.id)] = m.toJson();
    }
    await box.putAll(map);
    debugPrint('✅ MapHiveDataSource: Seeded ${map.length} markers.');
  }

  // --- Mock Lists (copied from remote datasource for seeding) ---

  static final _testMarker = MapMarkerModel(
    id: 99999,
    type: MarkerType.events,
    title: 'Тестовый Маркер (Hive)',
    description: 'Этот маркер добавлен программно через Hive seed.',
    location: const Location(latitude: 41.3000, longitude: 69.2500),
    price: 999,
    category: 'Тест',
    authorName: 'System',
    createdAt: DateTime.now(),
  );

  static const List<MapMarkerModel> _jobMarkers = [
    MapMarkerModel(
      id: 1,
      type: MarkerType.job,
      title: 'Требуется курьер',
      description:
          'Доставка еды на велосипеде. График гибкий, оплата сдельная.',
      location: Location(latitude: 41.2995, longitude: 69.2401),
      price: 500000,
      category: 'Доставка',
      authorName: 'Иван Петров',
    ),
    MapMarkerModel(
      id: 2,
      type: MarkerType.job,
      title: 'Помощник на склад',
      description:
          'Работа на складе, разгрузка товара. Возможна ежедневная оплата.',
      location: Location(latitude: 41.2753, longitude: 69.2038),
      price: 400000,
      category: 'Склад',
      authorName: 'ООО Логистика',
    ),
    MapMarkerModel(
      id: 3,
      type: MarkerType.job,
      title: 'Официант в кафе',
      description: 'Требуется официант с опытом работы от 6 месяцев.',
      location: Location(latitude: 41.3435, longitude: 69.2892),
      price: 600000,
      category: 'Общепит',
      authorName: 'Кафе Восток',
    ),
    MapMarkerModel(
      id: 4,
      type: MarkerType.job,
      title: 'Водитель такси',
      description: 'Работа в такси, своё авто обязательно. График свободный.',
      location: Location(latitude: 41.3154, longitude: 69.3232),
      price: 800000,
      category: 'Транспорт',
      authorName: 'Такси Город',
    ),
    MapMarkerModel(
      id: 5,
      type: MarkerType.job,
      title: 'Уборщик территории',
      description: 'Уборка придомовой территории. Утренние часы.',
      location: Location(latitude: 41.2247, longitude: 69.2233),
      price: 350000,
      category: 'Уборка',
    ),
    MapMarkerModel(
      id: 6,
      type: MarkerType.job,
      title: 'Мастер по ремонту',
      description: 'Требуется мастер для ремонта квартир. Опыт от 2 лет.',
      location: Location(latitude: 41.3123, longitude: 69.2445),
      price: 700000,
      category: 'Ремонт',
    ),
    MapMarkerModel(
      id: 7,
      type: MarkerType.job,
      title: 'Продавец в магазин',
      description: 'Работа в продуктовом магазине. Сменный график.',
      location: Location(latitude: 41.2876, longitude: 69.2658),
      price: 450000,
      category: 'Торговля',
    ),
  ];

  static const List<MapMarkerModel> _poputiMarkers = [
    MapMarkerModel(
      id: 101,
      type: MarkerType.poputi,
      title: 'Ташкент → Самарканд',
      description: 'Еду завтра утром в 7:00, есть 2 свободных места.',
      location: Location(latitude: 41.2995, longitude: 69.2401),
      price: 150000,
      category: 'Междугород',
      authorName: 'Алексей',
    ),
    MapMarkerModel(
      id: 102,
      type: MarkerType.poputi,
      title: 'Чиланзар → Центр',
      description: 'Ежедневно в 8:00, могу подвезти по пути.',
      location: Location(latitude: 41.2753, longitude: 69.2038),
      price: 10000,
      category: 'Городская',
      authorName: 'Sardor',
    ),
    MapMarkerModel(
      id: 103,
      type: MarkerType.poputi,
      title: 'Юнусабад → Мирзо-Улугбек',
      description: 'По будням утром и вечером. Комфортный седан.',
      location: Location(latitude: 41.3435, longitude: 69.2892),
      price: 8000,
      category: 'Городская',
      authorName: 'Анвар',
    ),
    MapMarkerModel(
      id: 104,
      type: MarkerType.poputi,
      title: 'Ташкент → Бухара',
      description: 'В пятницу вечером, 3 места. Кондиционер есть.',
      location: Location(latitude: 41.3154, longitude: 69.3232),
      price: 200000,
      category: 'Междугород',
      authorName: 'Тимур',
    ),
  ];

  static const List<MapMarkerModel> _eventsMarkers = [
    MapMarkerModel(
      id: 201,
      type: MarkerType.events,
      title: 'Концерт в Magic City',
      description:
          'Живая музыка, лучшие исполнители города. 15 февраля в 19:00.',
      location: Location(latitude: 41.3123, longitude: 69.2795),
      price: 50000,
      category: 'Музыка',
      authorName: 'Magic City',
    ),
    MapMarkerModel(
      id: 202,
      type: MarkerType.events,
      title: 'Футбольный матч Пахтакор',
      description: 'Пахтакор vs Насаф. Суббота 17:00, стадион Миллий.',
      location: Location(latitude: 41.2854, longitude: 69.2134),
      price: 30000,
      category: 'Спорт',
      authorName: 'ФК Пахтакор',
    ),
    MapMarkerModel(
      id: 203,
      type: MarkerType.events,
      title: 'Выставка современного искусства',
      description: 'Работы молодых узбекских художников. Вход свободный.',
      location: Location(latitude: 41.3123, longitude: 69.2445),
      price: 0,
      category: 'Искусство',
      authorName: 'Галерея Арт',
    ),
    MapMarkerModel(
      id: 204,
      type: MarkerType.events,
      title: 'Мастер-класс по кулинарии',
      description: 'Готовим настоящий плов вместе! Воскресенье 11:00.',
      location: Location(latitude: 41.2876, longitude: 69.2658),
      price: 100000,
      category: 'Обучение',
      authorName: 'Школа Поваров',
    ),
    MapMarkerModel(
      id: 205,
      type: MarkerType.events,
      title: 'Йога в парке',
      description: 'Утренняя йога на свежем воздухе. Каждый день в 7:00.',
      location: Location(latitude: 41.3234, longitude: 69.2567),
      price: 0,
      category: 'Спорт',
      authorName: 'Yoga Club',
    ),
  ];
}
