import 'package:equatable/equatable.dart';
import '../../../../shared/domain/category_action.dart';

class JobCategory extends Equatable {
  final String id;
  final String slug;
  final String name;
  final String description;
  final int gradientStart;
  final int gradientEnd;
  final String? parentId;
  final int level;
  final List<JobCategory> children;
  final bool isLeafNode;
  final CategoryAction action;

  const JobCategory({
    required this.id,
    this.slug = '',
    required this.name,
    required this.description,
    required this.gradientStart,
    required this.gradientEnd,
    this.parentId,
    this.level = 1,
    this.children = const [],
    this.isLeafNode = false,
    this.action = CategoryAction.browse,
  });

  bool get isLeaf => isLeafNode;

  JobCategory copyWith({
    String? id,
    String? slug,
    String? name,
    String? description,
    int? gradientStart,
    int? gradientEnd,
    String? parentId,
    int? level,
    List<JobCategory>? children,
    bool? isLeafNode,
    CategoryAction? action,
  }) {
    return JobCategory(
      id: id ?? this.id,
      slug: slug ?? this.slug,
      name: name ?? this.name,
      description: description ?? this.description,
      gradientStart: gradientStart ?? this.gradientStart,
      gradientEnd: gradientEnd ?? this.gradientEnd,
      parentId: parentId ?? this.parentId,
      level: level ?? this.level,
      children: children ?? this.children,
      isLeafNode: isLeafNode ?? this.isLeafNode,
      action: action ?? this.action,
    );
  }

  @override
  List<Object?> get props => [
    id,
    slug,
    name,
    description,
    gradientStart,
    gradientEnd,
    parentId,
    level,
    children,
    isLeafNode,
    action,
  ];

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
      'children': children.map((c) => c.toJson()).toList(),
    };
  }
}
