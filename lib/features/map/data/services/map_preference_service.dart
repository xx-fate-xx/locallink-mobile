import 'package:flutter/foundation.dart';
import '../datasources/map_local_datasource.dart';

/// Which provider renders schematic (normal/vector) maps.
/// Satellite and hybrid views always use Google Maps.
enum SchematicMapProvider { auto, yandex, google }

/// Сервис для управления выбранной картой и хранения предпочтений
/// 
/// Хранит выбранный пользователем регион карты в локальной БД
/// и управляет логикой переключения между Yandex и Google Maps
class MapPreferenceService extends ChangeNotifier {
  final MapLocalDataSource _localDataSource;
  
  static const String _postSovietValue = 'postSoviet';
  
  String? _selectedRegion;
  bool _isInitialized = false;
  
  MapPreferenceService({required MapLocalDataSource localDataSource})
    : _localDataSource = localDataSource;
  
  /// Получить выбранный регион ('postSoviet' или 'western')
  String? get selectedRegion => _selectedRegion;
  
  /// Получить выбранный регион в формате enum-подобного значения
  bool get isPostSovietSelected => _selectedRegion == _postSovietValue;

  /// Google Maps only — Yandex Maps removed
  SchematicMapProvider get schematicProvider => SchematicMapProvider.google;
  
  /// Инициализировать сервис из сохраненных настроек
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    _selectedRegion = _localDataSource.getSelectedMapRegion();
    _isInitialized = true;
    notifyListeners();
    
    debugPrint('🗺️ MapPreferenceService: Initialized with region: $_selectedRegion');
  }
  
  /// Установить выбранный регион (первый выбор)
  Future<void> setInitialRegion(String region) async {
    if (_selectedRegion != null) {
      debugPrint('⚠️ MapPreferenceService: Initial region already set to $_selectedRegion');
      return;
    }
    
    _selectedRegion = region;
    await _localDataSource.saveSelectedMapRegion(region);
    notifyListeners();
    
    debugPrint('🗺️ MapPreferenceService: Initial region set to: $region');
  }
  
  /// Изменить выбранный регион (на основе пользовательского выбора)
  Future<void> setRegion(String region) async {
    if (_selectedRegion == region) {
      return;
    }
    
    _selectedRegion = region;
    await _localDataSource.saveSelectedMapRegion(region);
    notifyListeners();
    
    debugPrint('🗺️ MapPreferenceService: Region changed to: $region');
  }

  Future<void> setSchematicProvider(SchematicMapProvider provider) async {
    final raw = switch (provider) {
      SchematicMapProvider.auto => 'auto',
      SchematicMapProvider.yandex => 'yandex',
      SchematicMapProvider.google => 'google',
    };
    await _localDataSource.saveCombinationSchematicProvider(raw);
    notifyListeners();
  }
  
  /// Проверить, нужно ли переключить карту (было ли такое предложение)
  /// Возвращает true если сохраненный регион отличается от текущего
  bool shouldPromptMapSwitch(String detectedRegion) {
    if (_selectedRegion == null) return false;
    return _selectedRegion != detectedRegion;
  }
  
  /// Получить сохраненный регион в формате удобном для использования
  /// Возвращает 'postSoviet' или 'western'
  String getSavedRegion() => _selectedRegion ?? _postSovietValue;
  
  /// Сбросить сохраненный выбор (для тестирования)
  Future<void> reset() async {
    _selectedRegion = null;
    _isInitialized = false;
    await _localDataSource.clearSelectedMapRegion();
    notifyListeners();
    
    debugPrint('🗺️ MapPreferenceService: Reset');
  }
}
