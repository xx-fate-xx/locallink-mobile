import 'package:equatable/equatable.dart';
import '../../../../shared/domain/category_action.dart';

class ServiceCategory extends Equatable {
  final String id;
  final String name;
  final String description;
  final int gradientStart;
  final int gradientEnd;
  final bool isLeaf;
  final String? parentId;
  final int level;
  final List<ServiceCategory> children;
  final CategoryAction action;

  const ServiceCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.gradientStart,
    required this.gradientEnd,
    this.isLeaf = true,
    this.parentId,
    this.level = 1,
    this.children = const [],
    this.action = CategoryAction.browse,
  });

  ServiceCategory copyWith({
    String? id,
    String? name,
    String? description,
    int? gradientStart,
    int? gradientEnd,
    bool? isLeaf,
    String? parentId,
    int? level,
    List<ServiceCategory>? children,
    CategoryAction? action,
  }) {
    return ServiceCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      gradientStart: gradientStart ?? this.gradientStart,
      gradientEnd: gradientEnd ?? this.gradientEnd,
      isLeaf: isLeaf ?? this.isLeaf,
      parentId: parentId ?? this.parentId,
      level: level ?? this.level,
      children: children ?? this.children,
      action: action ?? this.action,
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
      'children': children.map((c) => c.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    gradientStart,
    gradientEnd,
    isLeaf,
    parentId,
    level,
    children,
    action,
  ];
}
