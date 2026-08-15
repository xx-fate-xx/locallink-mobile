import '../../../../shared/domain/category_action.dart';
import '../../domain/entities/service_category.dart';

class ServiceCategoryModel extends ServiceCategory {
  const ServiceCategoryModel({
    required super.id,
    required super.name,
    required super.description,
    required super.gradientStart,
    required super.gradientEnd,
    super.isLeaf,
    super.parentId,
    super.level,
    super.children,
    super.action,
  });

  factory ServiceCategoryModel.fromJson(Map<String, dynamic> json) {
    String asString(dynamic value, {String fallback = ''}) {
      if (value == null) return fallback;
      final text = value.toString().trim();
      return text.isEmpty ? fallback : text;
    }

    int asInt(dynamic value, {required int fallback}) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ?? fallback;
    }

    bool asBool(dynamic value, {required bool fallback}) {
      if (value is bool) return value;
      final normalized = value?.toString().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
      return fallback;
    }

    final childrenJson = (json['children'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);

    final id = asString(json['id']);
    final name = asString(json['name'], fallback: 'Unnamed category');
    final description = asString(json['description']);

    return ServiceCategoryModel(
      id: id,
      name: name,
      description: description,
      gradientStart: asInt(json['gradientStart'], fallback: 0xFF4A90E2),
      gradientEnd: asInt(json['gradientEnd'], fallback: 0xFF357ABD),
      isLeaf: asBool(json['isLeaf'], fallback: childrenJson.isEmpty),
      parentId: asString(json['parentId']).isEmpty
          ? null
          : asString(json['parentId']),
      level: asInt(json['level'], fallback: 1),
      action: CategoryAction.fromApiValue(json['action'] as String?),
      children: childrenJson
          .map((child) => ServiceCategoryModel.fromJson(child))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'gradientStart': gradientStart,
      'gradientEnd': gradientEnd,
      'isLeaf': isLeaf,
      'parentId': parentId,
      'level': level,
      'action': action.apiValue,
      'children': children
          .map(
            (child) => ServiceCategoryModel(
              id: child.id,
              name: child.name,
              description: child.description,
              gradientStart: child.gradientStart,
              gradientEnd: child.gradientEnd,
              isLeaf: child.isLeaf,
              parentId: child.parentId,
              level: child.level,
              action: child.action,
              children: child.children,
            ).toJson(),
          )
          .toList(),
    };
  }
}
