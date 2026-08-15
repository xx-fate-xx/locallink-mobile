import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

class JobFilterWidget extends StatelessWidget {
  final ValueChanged<String>? onQueryChanged;

  const JobFilterWidget({super.key, this.onQueryChanged});

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onQueryChanged,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context)!.jobsSearchHint,
        prefixIcon: Icon(Icons.search),
      ),
    );
  }
}
