import '../../../../shared/domain/category_action.dart';
import '../../domain/entities/job_category.dart';

class JobCategoryModel extends JobCategory {
  const JobCategoryModel({
    required super.id,
    super.slug = '',
    required super.name,
    required super.description,
    required super.gradientStart,
    required super.gradientEnd,
    super.parentId,
    super.level,
    super.children,
    super.isLeafNode,
    super.action,
  });

  factory JobCategoryModel.fromJson(Map<String, dynamic> json) {
    final childrenJson = json['children'] as List<dynamic>? ?? [];
    return JobCategoryModel(
      id: json['id'] as String,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      gradientStart: json['gradientStart'] as int? ?? 0xFF5B7BFF,
      gradientEnd: json['gradientEnd'] as int? ?? 0xFF4A5FCE,
      parentId: json['parentId'] as String?,
      level: json['level'] as int? ?? 1,
      isLeafNode: json['isLeaf'] as bool? ?? childrenJson.isEmpty,
      action: CategoryAction.fromApiValue(json['action'] as String?),
      children: childrenJson
          .map(
            (child) => JobCategoryModel.fromJson(child as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'slug': slug,
      'name': name,
      'description': description,
      'gradientStart': gradientStart,
      'gradientEnd': gradientEnd,
      'parentId': parentId,
      'level': level,
      'isLeaf': isLeafNode,
      'action': action.apiValue,
      'children': children
          .map(
            (child) => JobCategoryModel(
              id: child.id,
              slug: child.slug,
              name: child.name,
              description: child.description,
              gradientStart: child.gradientStart,
              gradientEnd: child.gradientEnd,
              parentId: child.parentId,
              level: child.level,
              isLeafNode: child.isLeaf,
              action: child.action,
              children: child.children,
            ).toJson(),
          )
          .toList(),
    };
  }
}
