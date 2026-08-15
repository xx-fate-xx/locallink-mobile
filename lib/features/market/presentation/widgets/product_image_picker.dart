import 'package:flutter/material.dart';
import 'package:locallink/l10n/app_localizations.dart';

class ProductImagePicker extends StatelessWidget {
	final VoidCallback? onAddTap;

	const ProductImagePicker({
		super.key,
		this.onAddTap,
	});

	@override
	Widget build(BuildContext context) {
		return InkWell(
			onTap: onAddTap,
			borderRadius: BorderRadius.circular(12),
			child: Container(
				height: 120,
				decoration: BoxDecoration(
					borderRadius: BorderRadius.circular(12),
					color: Colors.grey.shade100,
					border: Border.all(color: Colors.grey.shade300),
				),
				child: Column(
					mainAxisAlignment: MainAxisAlignment.center,
					children: [
						const Icon(Icons.add_a_photo_outlined, size: 28),
						const SizedBox(height: 8),
					Text(
						AppLocalizations.of(context)!.marketAddPhotos,
						style: Theme.of(context).textTheme.bodySmall,
					),
					],
				),
			),
		);
	}
}
