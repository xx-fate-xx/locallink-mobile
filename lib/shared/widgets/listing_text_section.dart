import 'package:flutter/material.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/settings/app_settings_service.dart';
import 'package:locallink/l10n/app_localizations.dart';

/// Renders a listing's title + description with an optional "Show original"
/// toggle button.
///
/// [showOriginal] comes from the API: `true` means the text was translated and
/// the current locale differs from the original language, so the button should
/// appear. [originalTitle] / [originalDescription] are the pre-translation
/// strings returned by the backend.
class ListingTextSection extends StatefulWidget {
  const ListingTextSection({
    super.key,
    required this.title,
    required this.description,
    this.originalTitle,
    this.originalDescription,
    this.showOriginal = false,
    required this.titleStyle,
    required this.descriptionStyle,
    this.titleMaxLines,
    this.descriptionMaxLines,
    this.titleOverflow = TextOverflow.ellipsis,
    this.descriptionOverflow = TextOverflow.ellipsis,
    this.spacingBetween = 0.0,
  });

  final String title;
  final String description;
  final String? originalTitle;
  final String? originalDescription;

  /// True when the API says a translation is shown and original is available.
  final bool showOriginal;

  final TextStyle titleStyle;
  final TextStyle descriptionStyle;
  final int? titleMaxLines;
  final int? descriptionMaxLines;
  final TextOverflow titleOverflow;
  final TextOverflow descriptionOverflow;

  /// Vertical gap inserted between title and description (not the button row).
  final double spacingBetween;

  @override
  State<ListingTextSection> createState() => _ListingTextSectionState();
}

class _ListingTextSectionState extends State<ListingTextSection> {
  bool _showingOriginal = false;

  @override
  void initState() {
    super.initState();
    // When auto-translate is OFF, start showing the original text
    final autoTranslate = getIt<AppSettingsService>().autoTranslateListings;
    if (!autoTranslate) {
      _showingOriginal = true;
    }
  }

  bool get _canToggle =>
      widget.showOriginal &&
      (widget.originalTitle?.isNotEmpty == true ||
          widget.originalDescription?.isNotEmpty == true);

  String get _displayTitle =>
      _showingOriginal && widget.originalTitle != null
          ? widget.originalTitle!
          : widget.title;

  String get _displayDescription =>
      _showingOriginal && widget.originalDescription != null
          ? widget.originalDescription!
          : widget.description;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: Text(
            _displayTitle,
            maxLines: widget.titleMaxLines,
            overflow: widget.titleOverflow,
            style: widget.titleStyle,
          ),
        ),
        if (widget.spacingBetween > 0) SizedBox(height: widget.spacingBetween),
        SizedBox(
          width: double.infinity,
          child: Text(
            _displayDescription,
            maxLines: widget.descriptionMaxLines,
            overflow: widget.descriptionOverflow,
            style: widget.descriptionStyle,
          ),
        ),
        if (_canToggle) ...[
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () => setState(() => _showingOriginal = !_showingOriginal),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _showingOriginal
                      ? Icons.translate_rounded
                      : Icons.translate_rounded,
                  size: 13,
                  color: const Color(0xFF5B8DB8),
                ),
                const SizedBox(width: 4),
                Text(
                  _showingOriginal
                      ? l10n.hideOriginalButton
                      : l10n.showOriginalButton,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF5B8DB8),
                    decoration: TextDecoration.underline,
                    decorationColor: Color(0xFF5B8DB8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
