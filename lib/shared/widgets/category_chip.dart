import 'package:flutter/material.dart';

class CategoryChip extends StatelessWidget {
	final String label;
	final Color color;
	final VoidCallback? onTap;

	const CategoryChip({
		super.key,
		required this.label,
		required this.color,
		this.onTap,
	});

	@override
	Widget build(BuildContext context) {
		return InkWell(
			onTap: onTap,
			borderRadius: BorderRadius.circular(20),
			child: Container(
				padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
				decoration: BoxDecoration(
					color: color,
					borderRadius: BorderRadius.circular(20),
				),
				child: Text(
					label,
					style: Theme.of(context).textTheme.labelMedium?.copyWith(
								color: Colors.white,
								fontWeight: FontWeight.w600,
							),
				),
			),
		);
	}
}

