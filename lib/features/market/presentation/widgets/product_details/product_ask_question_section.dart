import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:google_fonts/google_fonts.dart';

class ProductCommentComposerSection extends StatefulWidget {
  final Future<void> Function(String) onSend;

  const ProductCommentComposerSection({super.key, required this.onSend});

  @override
  State<ProductCommentComposerSection> createState() =>
      _ProductCommentComposerSectionState();
}

class _ProductCommentComposerSectionState extends State<ProductCommentComposerSection> {
  String _commentDraft = '';
  int _commentInputVersion = 0;
  bool _isSending = false;

  Future<void> _handleSend() async {
    final message = _commentDraft.trim();
    if (message.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    try {
      await widget.onSend(message);
      if (mounted) {
        setState(() {
          _commentDraft = '';
          _commentInputVersion++;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context)!.marketLeaveComment,
          style: AdaptiveFonts.inderLike(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: const Color(0xFF000000),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: 56,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFBED8FF),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: SvgPicture.asset(
                      'assets/icons/file_btn.svg',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Center(
                      child: TextField(
                        key: ValueKey('comment-input-$_commentInputVersion'),
                        maxLines: 1,
                        minLines: 1,
                        readOnly: _isSending,
                        onChanged: (value) => _commentDraft = value,
                        textAlignVertical: TextAlignVertical.center,
                        style: AdaptiveFonts.imFellDwPicaLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF4A4A4A),
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: AppLocalizations.of(context)!.marketYourComment,
                          hintStyle: AdaptiveFonts.imFellDwPicaLike(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF4A4A4A),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: _handleSend,
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 15,
                      height: 15,
                      child: _isSending
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : SvgPicture.asset(
                              'assets/icons/send_btn.svg',
                              fit: BoxFit.contain,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
