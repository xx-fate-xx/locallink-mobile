import '../models/category_model.dart';
import '../models/product_model.dart';

class MarketLocalDataSource {
	List<CategoryModel> _cachedCategories = [];
	List<ProductModel> _cachedProducts = [];

	Future<void> cacheCategories(List<CategoryModel> categories) async {
		_cachedCategories = categories;
	}

	Future<List<CategoryModel>> getCachedCategories() async {
		return _cachedCategories;
	}

	Future<void> cacheProducts(List<ProductModel> products) async {
		_cachedProducts = products;
	}

	Future<List<ProductModel>> getCachedProducts() async {
		return _cachedProducts;
	}
}
