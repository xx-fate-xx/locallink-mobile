import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Uzbekistan flag widget ───────────────────────────────────────────────────
//
// Draws a proportionally accurate UZ flag at a small scale:
// Blue (turquoise) / red / white / red / green with crescent + dot stars.

// ─── Combined prefix: flag + code + vertical divider ────────────────────────
//
// Use as prefixIcon with prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0)
// and contentPadding: EdgeInsets.only(left: 12, right: 16, top: 16, bottom: 16)

class UzPhonePrefixIcon extends StatelessWidget {
  const UzPhonePrefixIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.20),
                  blurRadius: 4,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: CustomPaint(size: const Size(27, 18), painter: _UzFlagPainter()),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            '+998',
            style: AdaptiveFonts.soraLike(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E3552),
            ),
          ),

        ],
      ),
    );
  }
}

// ─── Standalone flag widget (kept for other potential uses) ───────────────────

class UzFlagWidget extends StatelessWidget {
  const UzFlagWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      child: Center(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 4,
                offset: const Offset(0, 1.5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: CustomPaint(
              size: const Size(36, 24),
              painter: _UzFlagPainter(),
            ),
          ),
        ),
      ),
    );
  }
}

class _UzFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Stripe heights: three main bands + two thin red separators
    final redH  = h * 0.055;
    final mainH = (h - 2 * redH) / 3;

    final blue  = Paint()..color = const Color(0xFF1BBFCE); // sky turquoise
    final red   = Paint()..color = const Color(0xFFCE1126);
    final white = Paint()..color = Colors.white;
    final green = Paint()..color = const Color(0xFF1EB53A);

    double y = 0;
    canvas.drawRect(Rect.fromLTWH(0, y, w, mainH), blue);
    y += mainH;
    canvas.drawRect(Rect.fromLTWH(0, y, w, redH), red);
    y += redH;
    canvas.drawRect(Rect.fromLTWH(0, y, w, mainH), white);
    y += mainH;
    canvas.drawRect(Rect.fromLTWH(0, y, w, redH), red);
    y += redH;
    canvas.drawRect(Rect.fromLTWH(0, y, w, mainH), green);

    // ── Crescent moon (white circle minus blue circle offset right) ──────────
    final moonR  = mainH * 0.36;
    final moonCx = w * 0.16;
    final moonCy = mainH * 0.50;
    final moonPaint = Paint()..color = Colors.white..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(moonCx, moonCy), moonR, moonPaint);
    canvas.drawCircle(Offset(moonCx + moonR * 0.40, moonCy), moonR * 0.80, blue);

    // ── Stars (12 small dots, single row near top of blue stripe) ───────────
    final dotR     = mainH * 0.065;
    final dotY     = mainH * 0.25;
    final dotStart = moonCx + moonR * 1.55;
    final dotEnd   = w - w * 0.04;
    final spacing  = (dotEnd - dotStart) / 11;
    final dotPaint = Paint()..color = Colors.white..style = PaintingStyle.fill;
    for (int i = 0; i < 12; i++) {
      canvas.drawCircle(Offset(dotStart + i * spacing, dotY), dotR, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_UzFlagPainter old) => false;
}

// ─── Phone mask formatter ─────────────────────────────────────────────────────
//
// Formats user input as: XX XXX-XX-XX  (9 digits total, after +998 prefix)
// Untyped positions show as '_' placeholders.
// Usage: initialize controller with empty string; put `+998 ` as prefix widget.

class UzPhoneInputFormatter extends TextInputFormatter {
  // Positions in the 11-char template "XX XXX-XX-XX" occupied by digits
  static const List<int> _digitPos = [0, 1, 3, 4, 5, 7, 8, 10, 11];

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue old, TextEditingValue next) {
    final rawDigits = next.text.replaceAll(RegExp(r'[^\d]'), '');
    final d = rawDigits.length > 9 ? rawDigits.substring(0, 9) : rawDigits;

    if (d.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Template: indices 0-11
    // 0,1 = digits; 2 = ' '; 3,4,5 = digits; 6 = '-'; 7,8 = digits; 9 = '-'; 10,11 = digits
    final tpl = <String>['_', '_', ' ', '_', '_', '_', '-', '_', '_', '-', '_', '_'];
    int di = 0;
    for (int i = 0; i < tpl.length && di < d.length; i++) {
      if (tpl[i] == '_') tpl[i] = d[di++];
    }

    final text   = tpl.join();
    final cursor = _digitPos[d.length - 1] + 1;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

/// Returns the full normalized phone: +998 + all digits extracted from [formatted].
/// [formatted] is like "90 123-45-67" (9 digits with separators).
String uzPhoneNormalize(String formatted) =>
    '+998${formatted.replaceAll(RegExp(r'[^\d]'), '')}';

/// Formats a 9-char raw digit string as "XX XXX-XX-XX" (mask with underscores).
String uzPhoneFormatDigits(String digits) {
  if (digits.length > 9) digits = digits.substring(0, 9);
  if (digits.isEmpty) return '';
  final tpl = <String>['_', '_', ' ', '_', '_', '_', '-', '_', '_', '-', '_', '_'];
  int idx = 0;
  for (int i = 0; i < tpl.length && idx < digits.length; i++) {
    if (tpl[i] == '_') tpl[i] = digits[idx++];
  }
  return tpl.join();
}

/// Converts a normalized phone like "+99890123456" to display-formatted digits
/// suitable for pre-filling the masked controller, e.g. "90 123-45-67".
String uzPhoneFromNormalized(String normalized) {
  if (!normalized.startsWith('+998')) return '';
  return uzPhoneFormatDigits(normalized.substring(4));
}

/// Pretty-prints a normalized phone: "+99890123456" → "+998 90 123-45-67".
String uzPhoneToDisplay(String normalized) {
  if (!normalized.startsWith('+998')) return normalized;
  final d = normalized.substring(4);
  if (d.length < 9) return normalized;
  return '+998 ${d.substring(0, 2)} ${d.substring(2, 5)}-${d.substring(5, 7)}-${d.substring(7, 9)}';
}

// ─── Full phone field: 25% flag/code | 75% input ─────────────────────────────
//
// Replaces the raw TextField+prefixIcon combo.
// Passes labelText from l10n; all formatting/normalization is internal.

class UzPhoneField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final String labelText;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;

  const UzPhoneField({
    super.key,
    required this.controller,
    this.focusNode,
    this.autofocus = false,
    required this.labelText,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onChanged,
  });

  @override
  State<UzPhoneField> createState() => _UzPhoneFieldState();
}

class _UzPhoneFieldState extends State<UzPhoneField> {
  late final FocusNode _focus;
  bool _ownsFocus = false;
  bool _focused   = false;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode != null) {
      _focus = widget.focusNode!;
    } else {
      _focus = FocusNode();
      _ownsFocus = true;
    }
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() => setState(() => _focused = _focus.hasFocus);

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    if (_ownsFocus) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    // Flag scales: 7.5% of screen width, maintaining 3:2 aspect ratio
    final flagW   = (screenW * 0.075).clamp(20.0, 32.0);
    final flagH   = flagW * (2 / 3);
    // Code font: 3.5% of screen width
    final codeFontSize = (screenW * 0.035).clamp(12.0, 16.0);
    // Gap between flag and "+998": 2% of screen width
    final flagCodeGap  = (screenW * 0.02).clamp(4.0, 10.0);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => _focus.requestFocus(),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: widget.labelText,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          labelStyle: AdaptiveFonts.soraLike(
            fontSize: 12,
            color: _focused ? const Color(0xFF2E6DA4) : const Color(0xFF7A8EA4),
          ),
          filled: true,
          fillColor: const Color(0xFFF7F9FC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
          ),
          contentPadding: const EdgeInsets.only(top: 8, bottom: 0),
        ),
        isFocused: _focused,
        isEmpty: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ── 25%: flag + code ──────────────────────────────────────────
            Expanded(
              flex: 1,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.18),
                            blurRadius: 4,
                            offset: const Offset(0, 1.5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: CustomPaint(
                          size: Size(flagW, flagH),
                          painter: _UzFlagPainter(),
                        ),
                      ),
                    ),
                    SizedBox(width: flagCodeGap),
                    Text(
                      '+998',
                      style: AdaptiveFonts.soraLike(
                        fontSize: codeFontSize,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // ── 75%: text input ───────────────────────────────────────────
            Expanded(
              flex: 3,
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                keyboardType: TextInputType.phone,
                textInputAction: widget.textInputAction,
                autocorrect: false,
                enableSuggestions: false,
                style: AdaptiveFonts.soraLike(
                  fontSize: (screenW * 0.038).clamp(13.0, 16.0),
                  color: const Color(0xFF1E3552),
                ),
                inputFormatters: [UzPhoneInputFormatter()],
                onChanged: (v) {
                  setState(() {}); // refresh isEmpty for floating label
                  widget.onChanged?.call(v);
                },
                onSubmitted:
                    widget.onSubmitted != null ? (_) => widget.onSubmitted!() : null,
                decoration: InputDecoration(
                  hintText: '__ ___-__-__',
                  hintStyle: AdaptiveFonts.soraLike(fontSize: 15, color: const Color(0xFFD8E2ED)),
                  filled: false,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.only(top: 16, bottom: 16, right: 14),
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}
