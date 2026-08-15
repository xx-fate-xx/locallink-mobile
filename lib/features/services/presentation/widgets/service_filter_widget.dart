import 'package:flutter/material.dart';
import 'package:locallink/l10n/app_localizations.dart';

class ServiceFilterWidget extends StatelessWidget {
  final ValueChanged<String>? onQueryChanged;

  const ServiceFilterWidget({super.key, this.onQueryChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TextField(
      onChanged: onQueryChanged,
      decoration: InputDecoration(
        hintText: l10n.servicesSearchHint,
        prefixIcon: const Icon(Icons.search),
      ),
    );
  }
}
