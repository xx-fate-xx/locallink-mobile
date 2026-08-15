import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

const _kBg      = Color(0xFFF1F5FA);
const _kCardBg  = Color(0xFFF7F9FC);
const _kBorder  = Color(0xFFD8E2ED);
const _kPrimary = Color(0xFF2E6DA4);
const _kTxtH    = Color(0xFF1E3552);
const _kTxtSub  = Color(0xFF60778F);
const _kTxtMeta = Color(0xFF7A8EA4);

/// Bottom sheet shown when [SocialAccountNotFound] is emitted.
///
/// Lets the user choose between creating a brand-new account (which will have
/// the social provider linked at the end of registration) or linking the social
/// identity to an existing platform account.
class SocialAccountChoiceSheet extends StatelessWidget {
  final String provider;
  final String? socialDisplayName;

  /// Called when the user picks "Create new account".
  final VoidCallback onCreateNew;

  /// Called when the user picks "Link to existing account".
  final VoidCallback onLinkExisting;

  const SocialAccountChoiceSheet({
    super.key,
    required this.provider,
    this.socialDisplayName,
    required this.onCreateNew,
    required this.onLinkExisting,
  });

  /// Convenience: show as a modal bottom sheet.
  static Future<void> show(
    BuildContext context, {
    required String provider,
    String? socialDisplayName,
    required VoidCallback onCreateNew,
    required VoidCallback onLinkExisting,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SocialAccountChoiceSheet(
        provider: provider,
        socialDisplayName: socialDisplayName,
        onCreateNew: onCreateNew,
        onLinkExisting: onLinkExisting,
      ),
    );
  }

  String get _providerLabel =>
      provider == 'apple' ? 'Apple' : 'Google';

  Widget _providerIcon() {
    if (provider == 'apple') {
      return SvgPicture.asset('assets/logos/apple.svg', width: 28, height: 28);
    }
    return Image.asset('assets/logos/GoogleG_FullColor_RGB.png', width: 28, height: 28);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Handle ────────────────────────────────────────────────
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: _kBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // ── Provider icon ─────────────────────────────────────────
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _kCardBg,
              shape: BoxShape.circle,
              border: Border.all(color: _kBorder),
            ),
            child: Center(child: _providerIcon()),
          ),
          const SizedBox(height: 16),

          // ── Title ─────────────────────────────────────────────────
          Text(
            'Аккаунт $_providerLabel не найден',
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _kTxtH,
            ),
          ),
          const SizedBox(height: 8),

          // ── Subtitle ──────────────────────────────────────────────
          Text(
            socialDisplayName != null
                ? 'Аккаунт $_providerLabel\n«$socialDisplayName»\nне привязан ни к одному профилю LocalLink.'
                : 'Этот $_providerLabel аккаунт не привязан\nни к одному профилю LocalLink.',
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(
              fontSize: 14,
              color: _kTxtSub,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),

          // ── Create new account ────────────────────────────────────
          _ChoiceCard(
            icon: Icons.person_add_outlined,
            title: 'Создать новый аккаунт',
            subtitle: 'Пройдите регистрацию — в конце $_providerLabel привяжется автоматически',
            onTap: () {
              Navigator.of(context).pop();
              onCreateNew();
            },
          ),
          const SizedBox(height: 12),

          // ── Link existing ─────────────────────────────────────────
          _ChoiceCard(
            icon: Icons.link_rounded,
            title: 'Привязать к существующему аккаунту',
            subtitle: 'Войдите в свой аккаунт — потом добавим $_providerLabel',
            onTap: () {
              Navigator.of(context).pop();
              onLinkExisting();
            },
          ),
          const SizedBox(height: 16),

          // ── Cancel ────────────────────────────────────────────────
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Отмена',
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                color: _kTxtMeta,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _kCardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _kBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFE3EDF7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: _kPrimary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _kTxtH,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 12,
                      color: _kTxtSub,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _kTxtMeta, size: 20),
          ],
        ),
      ),
    );
  }
}
