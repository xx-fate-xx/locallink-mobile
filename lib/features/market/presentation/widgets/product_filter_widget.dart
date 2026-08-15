import 'package:flutter/material.dart';
import 'package:locallink/l10n/app_localizations.dart';

class ProductFilterWidget extends StatelessWidget {
	final ValueChanged<String>? onQueryChanged;

	const ProductFilterWidget({
		super.key,
		this.onQueryChanged,
	});

	@override
	Widget build(BuildContext context) {
		return TextField(
			onChanged: onQueryChanged,
			decoration: InputDecoration(
				hintText: AppLocalizations.of(context)!.marketSearchListings,
				prefixIcon: const Icon(Icons.search),
			),
		);
	}
}
