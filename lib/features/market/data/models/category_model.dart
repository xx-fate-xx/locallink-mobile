import '../../domain/entities/category.dart';
import '../../../../shared/domain/category_action.dart';
import 'listing_type_model.dart';

class CategoryModel extends Category {
	const CategoryModel({
		required super.id,
		super.slug = '',
		required super.name,
		required super.description,
		required super.listingType,
		super.action = CategoryAction.browse,
		required super.parentId,
		required super.level,
		required super.gradientStart,
		required super.gradientEnd,
		required super.isLeafNode,
		required super.children,
	});

	factory CategoryModel.fromJson(Map<String, dynamic> json) {
		final childrenJson = json['children'] as List<dynamic>? ?? [];
		return CategoryModel(
			id: json['id'] as String,
			slug: json['slug'] as String? ?? '',
			name: json['name'] as String,
			description: json['description'] as String? ?? '',
			listingType: ListingTypeModel.fromJson(json['listingType']),
			action: CategoryAction.fromApiValue(json['action'] as String?),
			parentId: json['parentId'] as String?,
			level: json['level'] as int? ?? 1,
			gradientStart: json['gradientStart'] as int? ?? 0xFF5FD89A,
			gradientEnd: json['gradientEnd'] as int? ?? 0xFF4BC87E,
			isLeafNode: json['isLeaf'] as bool? ?? childrenJson.isEmpty,
			children: childrenJson
					.map((child) => CategoryModel.fromJson(child as Map<String, dynamic>))
					.toList(),
		);
	}

	Map<String, dynamic> toJson() {
		return {
			'id': id,
			'slug': slug,
			'name': name,
			'description': description,
			'listingType': ListingTypeModel.toJson(listingType),
			'action': action.apiValue,
			'parentId': parentId,
			'level': level,
			'gradientStart': gradientStart,
			'gradientEnd': gradientEnd,
			'isLeaf': isLeafNode,
			'children': children
					.map((child) => CategoryModel(
							id: child.id,
							slug: child.slug,
							name: child.name,
							description: child.description,
							listingType: child.listingType,
							action: child.action,
							parentId: child.parentId,
							level: child.level,
							gradientStart: child.gradientStart,
							gradientEnd: child.gradientEnd,
							isLeafNode: child.isLeaf,
							children: child.children,
						).toJson())
					.toList(),
		};
	}
}
