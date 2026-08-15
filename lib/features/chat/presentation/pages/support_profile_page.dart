import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/app/theme/app_colors.dart';
import 'package:locallink/core/constants/asset_constants.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

/// Official support team profile page.
///
/// Shown when the user taps the Support header in the chat.
class SupportProfilePage extends StatelessWidget {
  const SupportProfilePage({super.key});

  static const String _telegramUsername = 'locallink_uz';
  static const String _instagramUsername = 'locallink.uz';
  static const String _telegramChannel   = 'locallink_channel';

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.chatCannotOpen(url))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n  = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Single background colour used everywhere — no separate card colour.
    final bg           = isDark ? AppColors.backgroundDark : const Color(0xFFF1F5FA);
    final dividerColor = isDark ? Colors.white12 : Colors.black12;
    final textPrimary  = isDark ? Colors.white : const Color(0xFF1E3552);
    final textSecondary = isDark ? const Color(0xFF8FA8C0) : const Color(0xFF5E748C);
    // A slightly more visible surface for rows/items (subtle, not white).
    final rowBg = isDark ? const Color(0xFF1F2536) : const Color(0xFFE8EFF7);

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        slivers: [
          // ── App bar ────────────────────────────────────────────────────
          SliverAppBar(
            pinned: true,
            expandedHeight: 0,
            backgroundColor: bg,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              onPressed: () => context.pop(),
              icon: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2A3142) : const Color(0xFFDDE6EF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: isDark ? Colors.white : const Color(0xFF1E3552),
                ),
              ),
            ),
            title: Text(
              l10n.profileSectionSupport,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            centerTitle: false,
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Avatar + name ───────────────────────────────────────
                _buildHeader(context, l10n, textPrimary, textSecondary),
                const SizedBox(height: 32),

                // ── About ───────────────────────────────────────────────
                _buildSectionLabel(l10n.supportProfileAboutTitle, textSecondary),
                const SizedBox(height: 8),
                Text(
                  l10n.supportProfileAboutText,
                  style: AdaptiveFonts.inderLike(
                    fontSize: 14,
                    color: textPrimary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 28),

                // ── App channel ─────────────────────────────────────────
                _buildSectionLabel(l10n.supportProfileChannelTitle, textSecondary),
                const SizedBox(height: 8),
                _RowTile(
                  rowBg: rowBg,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF229ED9).withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SvgPicture.asset(
                      AssetConstants.socialTelegram,
                      width: 22,
                      height: 22,
                      fit: BoxFit.scaleDown,
                    ),
                  ),
                  title: '@$_telegramChannel',
                  subtitle: l10n.supportProfileChannelSubtitle,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openUrl(
                    context,
                    'https://t.me/$_telegramChannel',
                  ),
                ),
                const SizedBox(height: 28),

                // ── Socials ──────────────────────────────────────────────
                _buildSectionLabel(l10n.supportProfileSocialsTitle, textSecondary),
                const SizedBox(height: 8),
                _RowTile(
                  rowBg: rowBg,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF229ED9).withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SvgPicture.asset(
                      AssetConstants.socialTelegram,
                      width: 22,
                      height: 22,
                      fit: BoxFit.scaleDown,
                    ),
                  ),
                  title: 'Telegram',
                  subtitle: '@$_telegramUsername',
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openUrl(
                    context,
                    'https://t.me/$_telegramUsername',
                  ),
                ),
                const SizedBox(height: 10),
                _RowTile(
                  rowBg: rowBg,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.pink.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SvgPicture.asset(
                      AssetConstants.socialInstagram,
                      width: 22,
                      height: 22,
                      fit: BoxFit.scaleDown,
                    ),
                  ),
                  title: 'Instagram',
                  subtitle: '@$_instagramUsername',
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openUrl(
                    context,
                    'https://instagram.com/$_instagramUsername',
                  ),
                ),
                const SizedBox(height: 36),

                // ── Write CTA ────────────────────────────────────────────
                _buildCta(context, l10n, isDark),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: Color(0xFFDCEBF7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                size: 44,
                color: Color(0xFF2E6DA4),
              ),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.backgroundDark
                      : const Color(0xFFF1F5FA),
                  width: 2.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              l10n.profileSectionSupport,
              style: AdaptiveFonts.soraLike(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.verified_rounded, size: 20, color: Color(0xFF2E6DA4)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.supportProfileSubtitle,
          style: AdaptiveFonts.inderLike(fontSize: 13, color: textSecondary),
        ),
      ],
    );
  }

  Widget _buildSectionLabel(String text, Color color) {
    return Text(
      text.toUpperCase(),
      style: AdaptiveFonts.soraLike(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _buildCta(BuildContext context, AppLocalizations l10n, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563AE), Color(0xFF1A4F8F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563AE).withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.pop(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.chat_bubble_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.supportProfileWriteButton,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Generic row tile (no card background) ────────────────────────────────────

class _RowTile extends StatelessWidget {
  final Color rowBg;
  final Widget leading;
  final String title;
  final String subtitle;
  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback onTap;

  const _RowTile({
    required this.rowBg,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.textPrimary,
    required this.textSecondary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: rowBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AdaptiveFonts.inderLike(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AdaptiveFonts.inderLike(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
