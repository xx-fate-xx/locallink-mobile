import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/logger.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import 'user_listings_page.dart';

/// Publicly visible profile of any user by their ID.
/// Accessed via /profile/:id route.
class PublicUserProfilePage extends StatefulWidget {
  final String userId;

  const PublicUserProfilePage({super.key, required this.userId});

  @override
  State<PublicUserProfilePage> createState() => _PublicUserProfilePageState();
}

class _PublicUserProfilePageState extends State<PublicUserProfilePage> {
  Map<String, dynamic>? _profile;
  bool _loading = true;
  String? _error;
  bool _reporting = false;
  bool _isBlocked = false;

  static const _bg = Color(0xFFEEF3F8);
  static const _cardBg = Colors.white;
  static const _txtPrimary = Color(0xFF1E3552);
  static const _txtSecondary = Color(0xFF7A8EA4);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dio = getIt<DioClient>().dio;
      final url = ApiConstants.publicUserProfile.replaceFirst('{id}', widget.userId);
      final resp = await dio.get(url);
      if (mounted) {
        setState(() {
          _profile = resp.data is Map<String, dynamic>
              ? resp.data as Map<String, dynamic>
              : null;
          _loading = false;
        });
      }
    } catch (e, stack) {
      AppLogger.e('PublicUserProfilePage: load failed', e, stack);
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  // ─── actions ────────────────────────────────────────────────────────────────

  void _showActionsSheet(String name) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ActionsSheet(
        userName: name,
        isBlocked: _isBlocked,
        onReport: () {
          Navigator.pop(context);
          _openReportSheet();
        },
        onBlock: () {
          Navigator.pop(context);
          _confirmBlock(name);
        },
        onUnblock: () {
          Navigator.pop(context);
          _doUnblock();
        },
      ),
    );
  }

  Future<void> _openReportSheet() async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ReportSheet(),
    );
    if (result == null || !mounted) return;

    setState(() => _reporting = true);
    try {
      final dio = getIt<DioClient>().dio;
      await dio.post(
        ApiConstants.reportUser.replaceFirst('{id}', widget.userId),
        data: {
          'reason': result['reason'],
          if ((result['description'] ?? '').isNotEmpty)
            'description': result['description'],
        },
      );
      if (mounted) _showSnack('Жалоба отправлена', Icons.check_circle_outline, Colors.green);
    } catch (_) {
      if (mounted) _showSnack('Не удалось отправить жалобу', Icons.error_outline, AppColors.error);
    } finally {
      if (mounted) setState(() => _reporting = false);
    }
  }

  Future<void> _confirmBlock(String name) async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _BlockConfirmSheet(userName: name),
    );
    if (confirm != true || !mounted) return;

    try {
      final dio = getIt<DioClient>().dio;
      await dio.post(ApiConstants.blockUser.replaceFirst('{id}', widget.userId));
      if (mounted) {
        setState(() => _isBlocked = true);
        _showSnack('Пользователь заблокирован', Icons.block, AppColors.error);
      }
    } catch (_) {
      if (mounted) _showSnack('Не удалось заблокировать', Icons.error_outline, AppColors.error);
    }
  }

  Future<void> _doUnblock() async {
    try {
      final dio = getIt<DioClient>().dio;
      await dio.delete(ApiConstants.unblockUser.replaceFirst('{id}', widget.userId));
      if (mounted) {
        setState(() => _isBlocked = false);
        _showSnack('Пользователь разблокирован', Icons.check_circle_outline, Colors.green);
      }
    } catch (_) {
      if (mounted) _showSnack('Не удалось разблокировать', Icons.error_outline, AppColors.error);
    }
  }

  void _showSnack(String message, IconData icon, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: _txtPrimary,
        content: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: AdaptiveFonts.soraLike(fontSize: 13, color: Colors.white),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ─── helpers ────────────────────────────────────────────────────────────────

  String _memberSince() {
    final l10n = AppLocalizations.of(context)!;
    final raw = _profile?['member_since'] as String? ?? _profile?['created_at'] as String?;
    if (raw == null) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inDays < 1) {
      return l10n.profileWithUsLessHour;
    }
    if (diff.inDays < 30) {
      return l10n.profileWithUsDays(diff.inDays);
    }
    if (diff.inDays < 365) {
      return l10n.profileWithUsMonths((diff.inDays / 30).floor());
    }
    return l10n.profileWithUsYears((diff.inDays / 365).floor());
  }

  Map<String, dynamic> _stats(String key) {
    final stats = _profile?['review_stats'];
    if (stats is Map) {
      final cat = stats[key];
      if (cat is Map) return Map<String, dynamic>.from(cat);
    }
    return {'avg_rating': null, 'count': 0};
  }

  bool get _hasSocials {
    for (final k in ['telegram', 'whatsapp', 'instagram', 'facebook']) {
      final v = _profile?[k] as String?;
      if (v != null && v.isNotEmpty) return true;
    }
    return false;
  }

  // ─── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _profile == null
                  ? _buildNotFound()
                  : _buildContent(),
    );
  }

  Widget _buildContent() {
    final isPrivate = _profile?['private_profile'] == true;
    final name = _profile?['name'] as String? ?? '—';
    final avatarUrl = _profile?['avatar_url'] as String?;
    final about = _profile?['about'] as String?;
    final isAgent = _profile?['is_agent'] == true;
    final memberSince = _memberSince();

    return CustomScrollView(
      slivers: [
        // ── App bar ──────────────────────────────────────────────
        SliverAppBar(
          backgroundColor: _bg,
          elevation: 0,
          pinned: true,
          actions: [
            if (!isPrivate)
              IconButton(
                icon: const Icon(Icons.more_vert, color: _txtPrimary),
                onPressed: () => _showActionsSheet(name),
              ),
          ],
        ),

        SliverToBoxAdapter(
          child: isPrivate
              ? _buildPrivateProfile(name, avatarUrl)
              : _buildPublicBody(name, avatarUrl, about, isAgent, memberSince),
        ),
      ],
    );
  }

  Widget _buildPrivateProfile(String name, String? avatarUrl) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        children: [
          _Avatar(url: avatarUrl, name: name, radius: 52),
          const SizedBox(height: 16),
          Text(name,
              style: AdaptiveFonts.soraLike(
                  fontSize: 20, fontWeight: FontWeight.w700, color: _txtPrimary)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_outline, color: _txtSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Этот профиль закрыт',
                    style: AdaptiveFonts.soraLike(fontSize: 14, color: _txtSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPublicBody(
    String name,
    String? avatarUrl,
    String? about,
    bool isAgent,
    String memberSince,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      child: Column(
        children: [
          // ── Hero header ──────────────────────────────────────
          _Avatar(url: avatarUrl, name: name, radius: 52),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                name,
                style: AdaptiveFonts.soraLike(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: _txtPrimary,
                ),
              ),
              if (isAgent) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Агент',
                    style: AdaptiveFonts.soraLike(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (memberSince.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF2E6DA4).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFD8E2ED)),
              ),
              child: Text(
                memberSince,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2E6DA4),
                ),
              ),
            ),
          ],

          // ── About — same as own profile: no label, no card, centered ──
          if (about != null && about.isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                about,
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // ── Stats grid ────────────────────────────────────────
          _buildStatsGrid(),
          const SizedBox(height: 10),

          // ── Order history ─────────────────────────────────────
          _buildOrderHistoryRow(),
          const SizedBox(height: 10),
          _buildListingsRow(),

          // ── Socials ───────────────────────────────────────────
          if (_hasSocials) ...[
            const SizedBox(height: 10),
            _buildSocialsCard(),
          ],

          const SizedBox(height: 16),

          // ── Write button ──────────────────────────────────────
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _reporting
                  ? null
                  : () => context.push('/chat'),
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: const Text('Написать'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                textStyle: AdaptiveFonts.soraLike(
                    fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    final l10n = AppLocalizations.of(context)!;
    final categories = [
      _CategoryStat(
        label: l10n.profileStatsJobs,
        dotColor: const Color(0xFF3473B1),
        stats: _stats('job'),
        dealsLabel: l10n.profileCompletedDeals,
      ),
      _CategoryStat(
        label: l10n.profileStatsMarket,
        dotColor: const Color(0xFF27AE60),
        stats: _stats('market'),
        dealsLabel: l10n.profileCompletedDeals,
      ),
      _CategoryStat(
        label: l10n.profileStatsServices,
        dotColor: const Color(0xFFE67E22),
        stats: _stats('service'),
        dealsLabel: l10n.profileCompletedDeals,
      ),
      _CategoryStat(
        label: l10n.profileStatsCommunity,
        dotColor: const Color(0xFFE74C3C),
        stats: _stats('community'),
        dealsLabel: l10n.profileJoinedEvents,
      ),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.35,
      children: categories.map(_buildStatCard).toList(),
    );
  }

  Widget _buildStatCard(_CategoryStat cat) {
    final avgRating = cat.stats['avg_rating'];
    final count = cat.stats['count'] as int? ?? 0;
    final ratingStr = avgRating != null
        ? (avgRating as num).toStringAsFixed(1)
        : '—';

    return _SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: cat.dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                cat.label,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _txtPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.star_rounded, size: 14, color: _txtSecondary),
              const SizedBox(width: 4),
              Text(
                ratingStr,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: avgRating != null ? _txtPrimary : _txtSecondary,
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            height: 2,
            decoration: BoxDecoration(
              color: const Color(0xFFE5EBF3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$count ${cat.dealsLabel}',
            style: AdaptiveFonts.soraLike(
              fontSize: 11,
              color: _txtSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderHistoryRow() {
    return _SectionCard(
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF3F8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.history_rounded, size: 20, color: _txtSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.profileOrderHistory,
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _txtPrimary,
              ),
            ),
          ),
          Text(
            AppLocalizations.of(context)!.commonEmpty,
            style: AdaptiveFonts.soraLike(fontSize: 13, color: _txtSecondary),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 18, color: _txtSecondary),
        ],
      ),
    );
  }

  Widget _buildListingsRow() {
    final l10n = AppLocalizations.of(context)!;
    return _SectionCard(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => UserListingsPage(
              userId: widget.userId,
              isOwner: false,
            ),
          ),
        );
      },
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF3F8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.storefront_outlined, size: 20, color: _txtSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.profileListings,
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _txtPrimary,
              ),
            ),
          ),
          const Icon(Icons.chevron_right, size: 18, color: _txtSecondary),
        ],
      ),
    );
  }

  Widget _buildSocialsCard() {
    final items = <_SocialItem>[];

    void add(String key, String label, IconData icon, Color color) {
      final v = _profile?[key] as String?;
      if (v != null && v.isNotEmpty) items.add(_SocialItem(label: label, value: v, icon: icon, color: color));
    }

    add('telegram', 'Telegram', Icons.telegram, const Color(0xFF2CA5E0));
    add('whatsapp', 'WhatsApp', Icons.phone, const Color(0xFF25D366));
    add('instagram', 'Instagram', Icons.camera_alt_outlined, const Color(0xFFE1306C));
    add('facebook', 'Facebook', Icons.facebook, const Color(0xFF1877F2));

    if (items.isEmpty) return const SizedBox.shrink();

    return _SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: items.map((item) => _buildSocialRow(item)).toList(),
      ),
    );
  }

  Widget _buildSocialRow(_SocialItem item) {
    return InkWell(
      onTap: () => _openSocial(item.label, item.value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: item.color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.icon, size: 18, color: item.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 11,
                      color: _txtSecondary,
                    ),
                  ),
                  Text(
                    item.value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _txtPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_outward_rounded, size: 16, color: _txtSecondary),
          ],
        ),
      ),
    );
  }

  Future<void> _openSocial(String platform, String value) async {
    Uri? uri;
    switch (platform) {
      case 'Telegram':
        final handle = value.startsWith('@') ? value.substring(1) : value;
        uri = Uri.parse('https://t.me/$handle');
      case 'WhatsApp':
        final digits = value.replaceAll(RegExp(r'\D'), '');
        uri = Uri.parse('https://wa.me/$digits');
      case 'Instagram':
        final handle = value.startsWith('@') ? value.substring(1) : value;
        uri = Uri.parse('https://instagram.com/$handle');
      case 'Facebook':
        uri = Uri.tryParse(value.startsWith('http') ? value : 'https://facebook.com/$value');
    }
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              'Не удалось загрузить профиль',
              style: AdaptiveFonts.soraLike(fontSize: 16, color: _txtPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton(onPressed: _loadProfile, child: const Text('Повторить')),
          ],
        ),
      ),
    );
  }

  Widget _buildNotFound() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_outlined, size: 48, color: _txtSecondary),
            const SizedBox(height: 16),
            Text(
              'Профиль не найден',
              style: AdaptiveFonts.soraLike(fontSize: 16, color: _txtPrimary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reusable sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;

  const _Avatar({required this.url, required this.name, required this.radius});

  @override
  Widget build(BuildContext context) {
    final resolved = url != null && url!.isNotEmpty
        ? ApiConstants.resolveMediaUrl(url!)
        : null;

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primary.withOpacity(0.15),
      child: resolved != null
          ? ClipOval(
              child: CachedNetworkImage(
                imageUrl: resolved,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _initials(),
              ),
            )
          : _initials(),
    );
  }

  Widget _initials() {
    return Icon(Icons.person_rounded, size: radius * 0.9, color: AppColors.primary);
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;

  const _SectionCard({required this.child, this.padding, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: padding ?? const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}

class _CategoryStat {
  final String label;
  final Color dotColor;
  final Map<String, dynamic> stats;
  final String dealsLabel;

  const _CategoryStat({
    required this.label,
    required this.dotColor,
    required this.stats,
    required this.dealsLabel,
  });
}

class _SocialItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SocialItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
//  Actions bottom sheet
// ─────────────────────────────────────────────────────────────────────────────

class _ActionsSheet extends StatelessWidget {
  final String userName;
  final bool isBlocked;
  final VoidCallback onReport;
  final VoidCallback onBlock;
  final VoidCallback onUnblock;

  const _ActionsSheet({
    required this.userName,
    required this.isBlocked,
    required this.onReport,
    required this.onBlock,
    required this.onUnblock,
  });

  static const _txtPrimary = Color(0xFF1E3552);
  static const _txtSecondary = Color(0xFF7A8EA4);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // drag handle
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFD8E2ED),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(
            userName,
            style: AdaptiveFonts.soraLike(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _txtSecondary,
            ),
          ),
          const SizedBox(height: 16),
          _ActionTile(
            icon: Icons.flag_outlined,
            iconColor: const Color(0xFFF59E0B),
            iconBg: const Color(0xFFFEF3C7),
            label: 'Пожаловаться',
            sublabel: 'Сообщить о нарушении',
            onTap: onReport,
          ),
          const SizedBox(height: 8),
          _ActionTile(
            icon: isBlocked ? Icons.lock_open_outlined : Icons.block_outlined,
            iconColor: isBlocked ? Colors.green : AppColors.error,
            iconBg: isBlocked
                ? Colors.green.withOpacity(0.1)
                : AppColors.error.withOpacity(0.1),
            label: isBlocked ? 'Разблокировать' : 'Заблокировать',
            sublabel: isBlocked
                ? 'Снять блокировку пользователя'
                : 'Скрыть пользователя и его сообщения',
            onTap: isBlocked ? onUnblock : onBlock,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                foregroundColor: _txtSecondary,
              ),
              child: Text(
                'Отмена',
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: _txtSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final String sublabel;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.sublabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sublabel,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        color: const Color(0xFF7A8EA4),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: Color(0xFF7A8EA4)),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Block confirm bottom sheet
// ─────────────────────────────────────────────────────────────────────────────

class _BlockConfirmSheet extends StatelessWidget {
  final String userName;

  const _BlockConfirmSheet({required this.userName});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: const Color(0xFFD8E2ED),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.block_outlined, size: 32, color: AppColors.error),
          ),
          const SizedBox(height: 16),
          Text(
            'Заблокировать пользователя?',
            style: AdaptiveFonts.soraLike(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E3552),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '$userName больше не сможет написать вам сообщение и видеть ваш профиль.',
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                color: const Color(0xFF7A8EA4),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                'Заблокировать',
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                'Отмена',
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Report bottom sheet
// ─────────────────────────────────────────────────────────────────────────────

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String _reason = 'spam';
  final _descController = TextEditingController();
  bool _showComment = false;

  static const _reasons = [
    ('spam', 'Спам', Icons.mark_email_unread_outlined),
    ('fraud', 'Мошенничество', Icons.warning_amber_outlined),
    ('inappropriate', 'Неуместный контент', Icons.visibility_off_outlined),
    ('harassment', 'Оскорбления', Icons.sentiment_very_dissatisfied_outlined),
    ('fake', 'Фейковый аккаунт', Icons.person_off_outlined),
    ('other', 'Другое', Icons.more_horiz),
  ];

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFD8E2ED),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 52,
                height: 52,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.flag_outlined,
                    size: 26, color: Color(0xFFF59E0B)),
              ),
            ),
            Center(
              child: Text(
                'Пожаловаться',
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 20),
                child: Text(
                  'Выберите причину жалобы',
                  style: AdaptiveFonts.soraLike(
                      fontSize: 13, color: const Color(0xFF7A8EA4)),
                ),
              ),
            ),
            // Reason chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _reasons.map((r) {
                final selected = _reason == r.$1;
                return GestureDetector(
                  onTap: () => setState(() => _reason = r.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF2E6DA4).withOpacity(0.10)
                          : const Color(0xFFF1F5FA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF2E6DA4)
                            : const Color(0xFFD8E2ED),
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          r.$3,
                          size: 16,
                          color: selected
                              ? const Color(0xFF2E6DA4)
                              : const Color(0xFF7A8EA4),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          r.$2,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: selected
                                ? const Color(0xFF2E6DA4)
                                : const Color(0xFF1E3552),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            // Optional comment toggle
            GestureDetector(
              onTap: () => setState(() => _showComment = !_showComment),
              child: Row(
                children: [
                  Icon(
                    _showComment
                        ? Icons.expand_less
                        : Icons.add_comment_outlined,
                    size: 16,
                    color: const Color(0xFF7A8EA4),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _showComment ? 'Скрыть комментарий' : 'Добавить комментарий',
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      color: const Color(0xFF7A8EA4),
                    ),
                  ),
                ],
              ),
            ),
            if (_showComment) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _descController,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                style: AdaptiveFonts.soraLike(
                    fontSize: 14, color: const Color(0xFF1E3552)),
                decoration: InputDecoration(
                  hintText: 'Опишите ситуацию подробнее...',
                  hintStyle: AdaptiveFonts.soraLike(
                      fontSize: 14, color: const Color(0xFF7A8EA4)),
                  filled: true,
                  fillColor: const Color(0xFFF1F5FA),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: Color(0xFF2E6DA4), width: 1.5),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                  counterStyle: AdaptiveFonts.soraLike(
                      fontSize: 11, color: const Color(0xFF7A8EA4)),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, {
                  'reason': _reason,
                  'description': _descController.text.trim(),
                }),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  'Отправить жалобу',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
