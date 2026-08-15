import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import '../../domain/entities/listing_type.dart';

class ListingTypeSelector extends StatelessWidget {
	final ListingType value;
	final ValueChanged<ListingType> onChanged;

	const ListingTypeSelector({
		super.key,
		required this.value,
		required this.onChanged,
	});

	@override
	Widget build(BuildContext context) {
		final l10n = AppLocalizations.of(context)!;
		return Row(
			children: [
				Expanded(
					child: Center(
						child: _TabButton(
							label: l10n.marketTypeSell,
							isActive: value == ListingType.sell,
							onTap: () => onChanged(ListingType.sell),
						),
					),
				),
				Expanded(
					child: Center(
						child: _TabButton(
							label: l10n.marketTypeBuy,
							isActive: value == ListingType.buy,
							onTap: () => onChanged(ListingType.buy),
						),
					),
				),
				Expanded(
					child: Center(
						child: _TabButton(
							label: l10n.marketTypeFree,
							isActive: value == ListingType.free,
							onTap: () => onChanged(ListingType.free),
						),
					),
				),
			],
		);
	}
}

class _TabButton extends StatelessWidget {
	final String label;
	final bool isActive;
	final VoidCallback onTap;

	const _TabButton({
		required this.label,
		required this.isActive,
		required this.onTap,
	});

	@override
	Widget build(BuildContext context) {
		return InkWell(
			onTap: onTap,
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.center,
				mainAxisAlignment: MainAxisAlignment.center,
				children: [
					Text(
						label,
						style: AdaptiveFonts.icebergLike(
							fontSize: 21,
							color: isActive ? const Color(0xFF3473B1) : Colors.grey,
							fontWeight: FontWeight.bold,
						),
					),
					const SizedBox(height: 6),
					AnimatedContainer(
						duration: const Duration(milliseconds: 200),
						height: 2,
						width: isActive ? 70 : 0,
						color: isActive ? const Color(0xFF3473B1) : null,
					),
				],
			),
		);
	}
}

