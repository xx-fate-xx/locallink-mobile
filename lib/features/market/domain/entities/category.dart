import 'package:equatable/equatable.dart';
import '../../../../shared/domain/category_action.dart';
import 'listing_type.dart';

class Category extends Equatable {
	final String id;
	final String slug;
	final String name;
	final String description;
	final ListingType listingType;
	final CategoryAction action;
	final String? parentId;
	final bool isLeafNode;
	final int level;
	final int gradientStart;
	final int gradientEnd;
	final List<Category> children;

	const Category({
		required this.id,
		this.slug = '',
		required this.name,
		required this.description,
		required this.listingType,
		this.action = CategoryAction.browse,
		required this.parentId,
		this.isLeafNode = false,
		required this.level,
		required this.gradientStart,
		required this.gradientEnd,
		required this.children,
	});

	bool get isLeaf => isLeafNode;

	Category copyWith({
		String? id,
		String? slug,
		String? name,
		String? description,
		ListingType? listingType,
		CategoryAction? action,
		String? parentId,
		bool? isLeafNode,
		int? level,
		int? gradientStart,
		int? gradientEnd,
		List<Category>? children,
	}) {
		return Category(
			id: id ?? this.id,
			slug: slug ?? this.slug,
			name: name ?? this.name,
			description: description ?? this.description,
			listingType: listingType ?? this.listingType,
			action: action ?? this.action,
			parentId: parentId ?? this.parentId,
			isLeafNode: isLeafNode ?? this.isLeafNode,
			level: level ?? this.level,
			gradientStart: gradientStart ?? this.gradientStart,
			gradientEnd: gradientEnd ?? this.gradientEnd,
			children: children ?? this.children,
		);
	}

	@override
	List<Object?> get props => [
				id,
				slug,
				name,
				description,
				listingType,
				action,
				parentId,
				level,
				gradientStart,
				gradientEnd,
				children,
			];

	Map<String, dynamic> toJson() {
		return {
			'id': id,
			'slug': slug,
			'name': name,
			'description': description,
			'listingType': listingType.apiValue,
			'action': action.apiValue,
			'parentId': parentId,
			'isLeaf': isLeafNode,
			'level': level,
			'gradientStart': gradientStart,
			'gradientEnd': gradientEnd,
			'children': children.map((c) => c.toJson()).toList(),
		};
	}
}

