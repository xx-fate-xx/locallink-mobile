import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/legal_links.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import '../../../../app/theme/app_colors.dart';

/// Registration terms checkbox with tappable Privacy / Terms links.
class TermsAcceptanceRow extends StatelessWidget {
  final bool accepted;
  final ValueChanged<bool> onChanged;
  final AppLocalizations l10n;

  const TermsAcceptanceRow({
    super.key,
    required this.accepted,
    required this.onChanged,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final linkStyle = AdaptiveFonts.soraLike(
      fontSize: 13,
      color: AppColors.primary,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.primary,
    );
    final bodyStyle = AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF60778F));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: accepted,
            activeColor: AppColors.primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: (v) => onChanged(v ?? false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: bodyStyle,
              children: [
                TextSpan(text: l10n.regStep4TermsPrefix),
                TextSpan(
                  text: l10n.regStep4TermsLink,
                  style: linkStyle,
                  recognizer: TapGestureRecognizer()
                    ..onTap = LegalLinks.openTermsOfService,
                ),
                TextSpan(text: l10n.regStep4TermsAnd),
                TextSpan(
                  text: l10n.regStep4PrivacyLink,
                  style: linkStyle,
                  recognizer: TapGestureRecognizer()
                    ..onTap = LegalLinks.openPrivacyPolicy,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
