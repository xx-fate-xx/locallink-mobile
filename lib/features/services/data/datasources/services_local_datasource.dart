import '../models/service_category_model.dart';
import '../models/service_model.dart';

class ServicesLocalDataSource {
  List<ServiceCategoryModel> _cachedCategories = [];
  List<ServiceModel> _cachedServices = [];

  Future<void> cacheCategories(List<ServiceCategoryModel> categories) async {
    _cachedCategories = categories;
  }

  Future<List<ServiceCategoryModel>> getCachedCategories() async {
    return _cachedCategories;
  }

  Future<void> cacheServices(List<ServiceModel> services) async {
    _cachedServices = services;
  }

  Future<List<ServiceModel>> getCachedServices() async {
    return _cachedServices;
  }
}
