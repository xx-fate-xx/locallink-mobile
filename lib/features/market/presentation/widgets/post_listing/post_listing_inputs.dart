import 'package:flutter/material.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import '../../../../../l10n/app_localizations.dart';

class PostListingInputShell extends StatelessWidget {
  final Widget child;
  final double horizontalPadding;
  final double verticalPadding;

  const PostListingInputShell({
    super.key,
    required this.child,
    this.horizontalPadding = 14,
    this.verticalPadding = 10,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class PostListingTitleInput extends StatelessWidget {
  final TextEditingController controller;
  final bool isAnalyzing;

  const PostListingTitleInput({
    super.key,
    required this.controller,
    required this.isAnalyzing,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      readOnly: isAnalyzing,
      textInputAction: TextInputAction.next,
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: isAnalyzing ? const Color(0xFF8AAFC8) : const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: isAnalyzing
            ? AppLocalizations.of(context)!.commonAiAnalyzing
            : AppLocalizations.of(context)!.commonTitleHint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
          color: const Color(0xFF7A8EA4),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      validator: (value) {
        if ((value ?? '').trim().isEmpty) {
          return AppLocalizations.of(context)!.jobsErrorEnterTitle;
        }
        return null;
      },
    );
  }
}

class PostListingDescriptionInput extends StatelessWidget {
  final TextEditingController controller;
  final bool isAnalyzing;

  const PostListingDescriptionInput({
    super.key,
    required this.controller,
    required this.isAnalyzing,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      readOnly: isAnalyzing,
      textInputAction: TextInputAction.newline,
      minLines: 1,
      maxLines: null,
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        height: 1.5,
        color: isAnalyzing ? const Color(0xFF8AAFC8) : const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: isAnalyzing
            ? AppLocalizations.of(context)!.commonAiAnalyzing
            : AppLocalizations.of(context)!.commonDescriptionHint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
          color: const Color(0xFF7A8EA4),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      validator: (value) {
        if ((value ?? '').trim().isEmpty) {
          return AppLocalizations.of(context)!.jobsErrorEnterDescription;
        }
        return null;
      },
    );
  }
}
