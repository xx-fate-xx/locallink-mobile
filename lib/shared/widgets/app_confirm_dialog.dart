import 'package:flutter/material.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

enum _DialogVariant { neutral, destructive, success }

/// Unified confirmation dialog used across the app.
///
/// Use the static helpers:
///   - [AppConfirmDialog.show]        — neutral (blue confirm button)
///   - [AppConfirmDialog.showDelete]  — destructive (red confirm button)
///   - [AppConfirmDialog.showSuccess] — positive (green confirm button)
class AppConfirmDialog extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String body;
  final String cancelLabel;
  final String confirmLabel;
  final _DialogVariant variant;

  const AppConfirmDialog._({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.body,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.variant,
  });

  // ── neutral (blue) ───────────────────────────────────────────────────────
  static Future<bool> show({
    required BuildContext context,
    required String title,
    required String body,
    String? cancelLabel,
    String? confirmLabel,
    IconData icon = Icons.help_outline_rounded,
  }) =>
      _push(
        context,
        AppConfirmDialog._(
          icon: icon,
          iconColor: const Color(0xFF2E6DA4),
          iconBg: const Color(0xFFDCEAF7),
          title: title,
          body: body,
          cancelLabel: cancelLabel ?? _cancel(context),
          confirmLabel: confirmLabel ?? _confirm(context),
          variant: _DialogVariant.neutral,
        ),
      );

  // ── destructive (red) ────────────────────────────────────────────────────
  static Future<bool> showDelete({
    required BuildContext context,
    required String title,
    required String body,
    String? cancelLabel,
    String? confirmLabel,
    IconData icon = Icons.delete_outline_rounded,
  }) =>
      _push(
        context,
        AppConfirmDialog._(
          icon: icon,
          iconColor: const Color(0xFFB6453A),
          iconBg: const Color(0xFFFBE9E7),
          title: title,
          body: body,
          cancelLabel: cancelLabel ?? _cancel(context),
          confirmLabel: confirmLabel ?? _confirm(context),
          variant: _DialogVariant.destructive,
        ),
      );

  // ── success (green) ──────────────────────────────────────────────────────
  static Future<bool> showSuccess({
    required BuildContext context,
    required String title,
    required String body,
    String? cancelLabel,
    String? confirmLabel,
    IconData icon = Icons.check_circle_outline_rounded,
  }) =>
      _push(
        context,
        AppConfirmDialog._(
          icon: icon,
          iconColor: const Color(0xFF2E7D54),
          iconBg: const Color(0xFFDCF2E7),
          title: title,
          body: body,
          cancelLabel: cancelLabel ?? _cancel(context),
          confirmLabel: confirmLabel ?? _confirm(context),
          variant: _DialogVariant.success,
        ),
      );

  static Future<bool> _push(BuildContext context, AppConfirmDialog dialog) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => dialog,
    );
    return result ?? false;
  }

  static String _cancel(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return switch (locale) {
      'ru' => 'Отмена',
      'uz' => 'Bekor qilish',
      _ => 'Cancel',
    };
  }

  static String _confirm(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return switch (locale) {
      'ru' => 'Подтвердить',
      'uz' => 'Tasdiqlash',
      _ => 'Confirm',
    };
  }

  // ── build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final confirmColor = switch (variant) {
      _DialogVariant.destructive => const Color(0xFFB6453A),
      _DialogVariant.success     => const Color(0xFF2E7D54),
      _DialogVariant.neutral     => const Color(0xFF2E6DA4),
    };

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── icon badge ────────────────────────────────────────────────
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: iconColor),
            ),
            const SizedBox(height: 16),

            // ── title ─────────────────────────────────────────────────────
            Text(
              title,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
            const SizedBox(height: 8),

            // ── body ──────────────────────────────────────────────────────
            Text(
              body,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF60778F),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),

            // ── actions ───────────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _OutlineBtn(
                    label: cancelLabel,
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FilledBtn(
                    label: confirmLabel,
                    color: confirmColor,
                    onTap: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── helpers ──────────────────────────────────────────────────────────────────

class _OutlineBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _OutlineBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD8E2ED)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AdaptiveFonts.soraLike(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF60778F),
          ),
        ),
      ),
    );
  }
}

class _FilledBtn extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _FilledBtn({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AdaptiveFonts.soraLike(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
