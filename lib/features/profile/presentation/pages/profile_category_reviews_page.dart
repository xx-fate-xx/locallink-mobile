import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/adaptive_fonts.dart';

// ── Design tokens (mirrors profile_page.dart / DESIGN_SYSTEM.md) ─────────────
const Color _kBg      = Color(0xFFF1F5FA);
const Color _kBorder  = Color(0xFFD8E2ED);
const Color _kPrimary = Color(0xFF2E6DA4);
const Color _kTxtH    = Color(0xFF1E3552);
const Color _kTxtSub  = Color(0xFF60778F);
const Color _kTxtMeta = Color(0xFF7A8EA4);

// ─────────────────────────────────────────────────────────────────────────────

/// Shows all reviews received by the authenticated user for a specific category.
/// [category] is one of: job | market | service | community
class ProfileCategoryReviewsPage extends StatefulWidget {
  final String category;

  const ProfileCategoryReviewsPage({super.key, required this.category});

  @override
  State<ProfileCategoryReviewsPage> createState() =>
      _ProfileCategoryReviewsPageState();
}

class _ProfileCategoryReviewsPageState
    extends State<ProfileCategoryReviewsPage> {
  List<Map<String, dynamic>> _reviews = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resp = await getIt<DioClient>().dio.get(
        '${ApiConstants.userProfileReviewsByCategory}/${widget.category}',
      );
      final list = resp.data as List<dynamic>;
      if (mounted) {
        setState(() {
          _reviews = list.cast<Map<String, dynamic>>();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Color get _accentColor {
    switch (widget.category) {
      case 'job':       return const Color(0xFF2E6DA4);
      case 'market':    return const Color(0xFF2DB589);
      case 'service':   return const Color(0xFFE3A22E);
      case 'community': return const Color(0xFFE26B47);
      default:          return _kPrimary;
    }
  }

  String _categoryTitle(AppLocalizations l10n) {
    switch (widget.category) {
      case 'job':       return l10n.settingsJobNotifications;
      case 'market':    return l10n.settingsMarketNotifications;
      case 'service':   return l10n.settingsServicesNotifications;
      case 'community': return l10n.profileCommunitySection;
      default:          return widget.category;
    }
  }

  double _avgRating() {
    if (_reviews.isEmpty) return 0;
    final sum = _reviews.fold<double>(
      0,
      (acc, r) => acc + ((r['rating'] as num?)?.toDouble() ?? 0),
    );
    return sum / _reviews.length;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).pop(),
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: _kTxtH),
            ),
          ),
        ),
        title: Text(
          _categoryTitle(l10n),
          style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: _kTxtH),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _kPrimary))
            : _error != null
                ? _ErrorView(onRetry: _fetch)
                : _reviews.isEmpty
                    ? _EmptyView(accentColor: _accentColor)
                    : CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: _SummaryCard(
                              reviews: _reviews,
                              avgRating: _avgRating(),
                              accentColor: _accentColor,
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (ctx, i) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _ReviewCard(
                                      review: _reviews[i],
                                      accentColor: _accentColor),
                                ),
                                childCount: _reviews.length,
                              ),
                            ),
                          ),
                        ],
                      ),
      ),
    );
  }
}

// ── Summary card ──────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final List<Map<String, dynamic>> reviews;
  final double avgRating;
  final Color accentColor;

  const _SummaryCard(
      {required this.reviews,
      required this.avgRating,
      required this.accentColor});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final count = reviews.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kBorder),
        ),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Left: big number + stars + badge
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.profileCategoryReviewsAvgRating,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _kTxtMeta,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        avgRating.toStringAsFixed(1),
                        style: AdaptiveFonts.soraLike(
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                            color: _kTxtH,
                            height: 1),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, left: 4),
                        child: Text('/ 5',
                            style: AdaptiveFonts.soraLike(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: _kTxtMeta)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _StarRow(rating: avgRating, color: accentColor, size: 20),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color: accentColor.withValues(alpha: 0.20)),
                    ),
                    child: Text(
                      l10n.profileCategoryReviewsCount(count),
                      style: AdaptiveFonts.soraLike(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: accentColor),
                    ),
                  ),
                ],
              ),
            ),
            // Divider
            Container(
              width: 1,
              height: 100,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              color: _kBorder,
            ),
            // Right: per-star bars
            Expanded(
              flex: 4,
              child:
                  _StarBreakdown(reviews: reviews, accentColor: accentColor),
            ),
          ],
        ),
      ),
    );
  }

}

// ── Star row ──────────────────────────────────────────────────────────────────

class _StarRow extends StatelessWidget {
  final double rating;
  final Color color;
  final double size;

  const _StarRow(
      {required this.rating, required this.color, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < rating.floor();
        final half = !filled && i < rating;
        return Icon(
          filled
              ? Icons.star_rounded
              : half
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
          color: filled || half ? color : _kBorder,
          size: size,
        );
      }),
    );
  }
}

// ── Per-star breakdown ────────────────────────────────────────────────────────

class _StarBreakdown extends StatelessWidget {
  final List<Map<String, dynamic>> reviews;
  final Color accentColor;

  const _StarBreakdown(
      {required this.reviews, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    final counts = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    for (final r in reviews) {
      final rating = (r['rating'] as num?)?.toInt() ?? 0;
      if (rating >= 1 && rating <= 5) {
        counts[rating] = (counts[rating] ?? 0) + 1;
      }
    }
    final maxCount = counts.values.fold(0, (a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final star = 5 - i;
        final fill =
            maxCount == 0 ? 0.0 : (counts[star] ?? 0) / maxCount;
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            children: [
              Text(
                '$star',
                style: AdaptiveFonts.soraLike(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _kTxtMeta),
              ),
              const SizedBox(width: 3),
              Icon(Icons.star_rounded, size: 12, color: accentColor),
              const SizedBox(width: 5),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: fill.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: _kBorder,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(accentColor),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              SizedBox(
                width: 18,
                child: Text(
                  '${counts[star] ?? 0}',
                  style: AdaptiveFonts.soraLike(
                      fontSize: 11,
                      color: _kTxtMeta,
                      fontWeight: FontWeight.w500),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ── Review card ───────────────────────────────────────────────────────────────

class _ReviewCard extends StatelessWidget {
  final Map<String, dynamic> review;
  final Color accentColor;

  const _ReviewCard(
      {required this.review, required this.accentColor});

  String _formatDate(String? iso) {
    if (iso == null) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('d MMM yyyy').format(dt);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rating = (review['rating'] as num?)?.toInt() ?? 0;
    final author = review['authorName'] as String? ?? '—';
    final body = review['body'] as String? ?? '';
    final date = _formatDate(review['createdAt'] as String?);
    final comments = review['comments'] as List<dynamic>? ?? [];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author row
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar — matches _SettingsRow icon circle style
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _kPrimary.withValues(alpha: 0.10),
                ),
                alignment: Alignment.center,
                child: Text(
                  author.isNotEmpty ? author[0].toUpperCase() : '?',
                  style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _kPrimary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author,
                      style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _kTxtH),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        ...List.generate(
                          5,
                          (i) => Icon(
                            i < rating
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 13,
                            color: i < rating ? accentColor : _kBorder,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          date,
                          style: AdaptiveFonts.soraLike(
                              fontSize: 12, color: _kTxtMeta),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Rating badge — matches status pill in _OrderHistoryCard
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$rating.0',
                  style: AdaptiveFonts.soraLike(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accentColor),
                ),
              ),
            ],
          ),

          // Review body
          if (body.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: _kBorder),
            const SizedBox(height: 10),
            Text(
              body,
              style: AdaptiveFonts.soraLike(
                  fontSize: 14, color: _kTxtH, height: 1.55),
            ),
          ],

          // Author reply / comments
          if (comments.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: _kBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kBorder),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.reply_rounded,
                          size: 14, color: _kTxtSub),
                      const SizedBox(width: 4),
                      Text(
                        l10n.profileCategoryReviewsAuthorReply,
                        style: AdaptiveFonts.soraLike(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _kTxtSub,
                            letterSpacing: 0.4),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...comments.map<Widget>((c) {
                    final cm = c as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${cm['authorName']}: ',
                              style: AdaptiveFonts.soraLike(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _kTxtH),
                            ),
                            TextSpan(
                              text: cm['body'] as String? ?? '',
                              style: AdaptiveFonts.soraLike(
                                  fontSize: 13, color: _kTxtH),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyView extends StatelessWidget {
  final Color accentColor;

  const _EmptyView({required this.accentColor});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentColor.withValues(alpha: 0.10)),
              child: Icon(Icons.rate_review_outlined,
                  size: 34, color: accentColor),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.profileCategoryReviewsEmptyTitle,
              style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _kTxtH),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.profileCategoryReviewsEmptyBody,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(
                  fontSize: 13, color: _kTxtMeta, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Error state ───────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, color: _kBorder),
              child: const Icon(Icons.cloud_off_rounded,
                  size: 34, color: _kTxtMeta),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.profileCategoryReviewsErrorTitle,
              style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _kTxtH),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.profileCategoryReviewsErrorBody,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(
                  fontSize: 13, color: _kTxtMeta),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  l10n.commonRetry,
                  style: AdaptiveFonts.soraLike(
                      fontSize: 15, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
