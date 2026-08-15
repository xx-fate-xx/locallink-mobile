import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/utils/currency_extension.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../app/theme/app_colors.dart';

import '../../../../app/di/injection.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../domain/entities/service.dart';
import '../../../../shared/widgets/listing_text_section.dart';
import '../../../../shared/widgets/listing_owner_actions_button.dart';

const Color _kCardWhite = Color(0xFFFFFFFF);
const Color _kCardCharcoal = Color(0xFF3A414A);
const Color _kCardMuted = Color(0xFF7A838D);
const Color _kCardStroke = Color(0xFFE1E5EA);
const Color _kCardAccentBlue = AppColors.primary;
const Color _kCardAccentBlueSoft = Color(0xFFEAF2FA);
const Color _kCardNeutralBadge = Color(0xFFF1F3F6);
const Color _kCardPriceGreen = AppColors.primaryDark;

class ServiceCard extends StatefulWidget {
  final Service service;
  final VoidCallback? onTap;
  final VoidCallback? onRespondTap;
  final VoidCallback? onEditTap;
  final VoidCallback? onMapTap;
  final VoidCallback? onStopLiveTrackingTap;
  final VoidCallback? onStartLiveTrackingTap;
  final VoidCallback? onRequestLiveTap;
  final VoidCallback? onToggleActiveTap;
  final VoidCallback? onDeleteTap;

  const ServiceCard({
    super.key,
    required this.service,
    this.onTap,
    this.onRespondTap,
    this.onEditTap,
    this.onMapTap,
    this.onStopLiveTrackingTap,
    this.onStartLiveTrackingTap,
    this.onRequestLiveTap,
    this.onToggleActiveTap,
    this.onDeleteTap,
  });

  @override
  State<ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends State<ServiceCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final scheduleText = service.schedule
        .map((item) => '${item.day} ${item.from}-${item.to}')
        .join(' · ');
    final distanceLabel = _distanceLabel();
    final l10n = AppLocalizations.of(context)!;
    final compactLocation = _compactLocation(service.location, l10n.servicesLocationNotSet);
    final categoryBadge = _categoryBadge(service, l10n);
    final publishedBadge = _publishedTimeBadge(service, l10n);
    final publicationBadge = _publicationBadge(service, l10n);

    return AnimatedScale(
      scale: _isPressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      child: Material(
        color: _kCardWhite,
        borderRadius: BorderRadius.circular(20),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _isPressed = value),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: _kCardWhite,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 0),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _CardBadge(
                      label: categoryBadge.label,
                      color: categoryBadge.color,
                      textColor: categoryBadge.textColor,
                    ),
                    _CardBadge(
                      label: publishedBadge.label,
                      color: publishedBadge.color,
                      textColor: publishedBadge.textColor,
                    ),
                    if (publicationBadge != null)
                      _CardBadge(
                        label: publicationBadge.label,
                        color: publicationBadge.color,
                        textColor: publicationBadge.textColor,
                      ),
                    if (service.liveStartedAt != null)
                      _LiveBadge(
                        isPaused: service.liveIsPaused,
                        label: service.liveIsPaused
                            ? l10n.liveTrackingPaused
                            : l10n.liveTrackingBadge,
                      ),
                    if (service.isMine)
                      _ViewsBadge(label: '${service.reviewsCount}')
                    else if (distanceLabel != null)
                      _DistanceBadge(label: distanceLabel),
                  ],
                ),
                const SizedBox(height: 10),
                ListingTextSection(
                  title: service.title,
                  description: service.description.trim().isEmpty
                      ? l10n.servicesNoDescription
                      : service.description,
                  originalTitle: service.originalTitle,
                  originalDescription: service.originalDescription,
                  showOriginal: service.showOriginal,
                  titleStyle: AdaptiveFonts.coinyLike(
                    text: service.title,
                    fontSize: 20,
                    color: _kCardCharcoal,
                  ),
                  titleMaxLines: 2,
                  descriptionStyle: AdaptiveFonts.carmeLike(
                    text: service.description,
                    fontSize: 12,
                    height: 1.4,
                    color: _kCardMuted,
                  ),
                  descriptionMaxLines: 3,
                  spacingBetween: 10,
                ),
                if (scheduleText.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    scheduleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _kCardMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 15),
                LayoutBuilder(
                  builder: (context, constraints) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.62,
                          ),
                          child: IntrinsicWidth(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF8EF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                service.isNegotiable
                                    ? 'Договорная'
                                    : service.price.toCurrency(context, from: service.currency),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.balsamiqSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _kCardPriceGreen,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.location_on,
                                size: 16,
                                color: _kCardMuted,
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  compactLocation,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: GoogleFonts.balsamiqSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: _kCardMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                if (service.isMine)
                  ListingOwnerActionsButton(
                    isActive: service.status.toUpperCase() == 'ACTIVE',
                    liveRequestStatus: service.liveRequestStatus,
                    isLiveActive: service.liveStartedAt != null ||
                        service.locationType == 'live',
                    onChange: widget.onEditTap ?? widget.onTap ?? () {},
                    onRequestLive: widget.onRequestLiveTap ??
                        widget.onStartLiveTrackingTap ??
                        () {},
                    onStartApprovedLive: widget.onStartLiveTrackingTap,
                    onStopLive: widget.onStopLiveTrackingTap,
                    onToggleActive: widget.onToggleActiveTap ?? () {},
                    onDelete: widget.onDeleteTap ?? () {},
                  )
                else
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 15,
                            backgroundColor: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                            backgroundImage:
                                (service.ownerAvatarUrl != null &&
                                    service.ownerAvatarUrl!.isNotEmpty)
                                ? CachedNetworkImageProvider(ApiConstants.resolveMediaUrl(service.ownerAvatarUrl!))
                                : null,
                            child:
                                (service.ownerAvatarUrl == null ||
                                    service.ownerAvatarUrl!.isEmpty)
                                ? const Icon(
                                    Icons.person,
                                    size: 16,
                                    color: _kCardMuted,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              service.ownerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AdaptiveFonts.carmeLike(
                                text: service.ownerName,
                                fontSize: 13,
                                color: _kCardMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        onPressed: service.isMine
                            ? (widget.onEditTap ?? widget.onTap)
                            : widget.onTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kCardAccentBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: Text(
                          service.isMine ? l10n.commonEdit : l10n.commonView,
                          style: AdaptiveFonts.almaraiLike(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _distanceLabel() {
    final latitude = widget.service.latitude;
    final longitude = widget.service.longitude;
    if (latitude == null || longitude == null) {
      return null;
    }

    Location? userLocation;
    try {
      userLocation = getIt<LocationService>().currentLocation;
    } catch (_) {
      userLocation = LocationService.instance.currentLocation;
    }

    if (userLocation == null) {
      return null;
    }

    final target = Location(latitude: latitude, longitude: longitude);
    final distanceKm = userLocation.distanceTo(target);

    if (distanceKm < 1) {
      return '${(distanceKm * 1000).round()} м';
    }
    if (distanceKm < 10) {
      return '${distanceKm.toStringAsFixed(1)} км';
    }
    return '${distanceKm.round()} км';
  }



  static String _compactLocation(String location, String fallback) {
    final normalized = location.trim();
    if (normalized.isEmpty) {
      return fallback;
    }
    final withoutCountry = normalized.split(',').take(2).join(',').trim();
    return withoutCountry.isEmpty ? normalized : withoutCountry;
  }
}

class _CardBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const _CardBadge({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AdaptiveFonts.inderLike(
          fontSize: 12,
          color: textColor,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}

class _DistanceBadge extends StatelessWidget {
  final String label;

  const _DistanceBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _kCardAccentBlueSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kCardStroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.near_me_rounded, size: 13, color: _kCardAccentBlue),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.balsamiqSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _kCardAccentBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewsBadge extends StatelessWidget {
  final String label;

  const _ViewsBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _kCardAccentBlueSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kCardStroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.visibility, size: 13, color: _kCardAccentBlue),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.balsamiqSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _kCardAccentBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardBadgeData {
  final String label;
  final Color color;
  final Color textColor;

  const _CardBadgeData(this.label, this.color, this.textColor);
}

class _LiveBadge extends StatelessWidget {
  final bool isPaused;
  final String label;

  const _LiveBadge({required this.isPaused, required this.label});

  @override
  Widget build(BuildContext context) {
    const liveColor = Color(0xFFE53935);
    const pausedColor = Color(0xFFFF8F00);
    final color = isPaused ? pausedColor : liveColor;
    final bgColor = color.withValues(alpha: 0.12);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.balsamiqSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTrackingControls extends StatefulWidget {
  final bool liveIsPaused;
  final DateTime? liveStartedAt;
  final VoidCallback? onStop;
  final VoidCallback? onEdit;
  final dynamic l10n;

  const _LiveTrackingControls({
    required this.liveIsPaused,
    required this.liveStartedAt,
    required this.onStop,
    required this.onEdit,
    required this.l10n,
  });

  @override
  State<_LiveTrackingControls> createState() => _LiveTrackingControlsState();
}

class _LiveTrackingControlsState extends State<_LiveTrackingControls> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  static const _maxDuration = Duration(hours: 8);

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_updateRemaining);
    });
  }

  @override
  void didUpdateWidget(_LiveTrackingControls old) {
    super.didUpdateWidget(old);
    if (old.liveStartedAt != widget.liveStartedAt) _updateRemaining();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateRemaining() {
    final started = widget.liveStartedAt;
    if (started == null) { _remaining = _maxDuration; return; }
    final elapsed = DateTime.now().difference(started);
    _remaining = elapsed >= _maxDuration ? Duration.zero : _maxDuration - elapsed;
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '\$h:\$m:\$s' : '\$m:\$s';
  }

  bool get _isNearExpiry => _remaining.inMinutes < 60;

  @override
  Widget build(BuildContext context) {
    final timerColor = _isNearExpiry ? const Color(0xFFE53935) : const Color(0xFF2E7D32);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.timer_outlined, size: 14, color: timerColor),
            const SizedBox(width: 4),
            Text(
              widget.l10n.liveTrackingExpiresIn(_formatDuration(_remaining)) as String,
              style: GoogleFonts.balsamiqSans(fontSize: 12, fontWeight: FontWeight.w700, color: timerColor),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: widget.onStop,
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: Text(widget.l10n.liveTrackingStopButton as String,
                      style: AdaptiveFonts.almaraiLike(fontSize: 13, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE53935),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: widget.onEdit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kCardAccentBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: Text(widget.l10n.commonEdit as String,
                    style: AdaptiveFonts.almaraiLike(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LiveTrackingStartButton extends StatelessWidget {
  final VoidCallback? onStart;
  final VoidCallback? onEdit;
  final dynamic l10n;

  const _LiveTrackingStartButton({
    required this.onStart,
    required this.onEdit,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 42,
            child: ElevatedButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.play_circle_outline, size: 18),
              label: Text(l10n.liveTrackingStartButton as String,
                  style: AdaptiveFonts.almaraiLike(fontSize: 13, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 42,
          child: ElevatedButton(
            onPressed: onEdit,
            style: ElevatedButton.styleFrom(
              backgroundColor: _kCardAccentBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: Text(l10n.commonEdit as String,
                style: AdaptiveFonts.almaraiLike(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }
}

_CardBadgeData _categoryBadge(Service service, AppLocalizations l10n) {
  final aiLabel = _shortCategoryLabel(service.aiBadge);
  if (aiLabel != null) {
    return _CardBadgeData(aiLabel, _kCardNeutralBadge, _kCardCharcoal);
  }

  final categoryNameLabel = _shortCategoryLabel(service.categoryName);
  if (categoryNameLabel != null) {
    return _CardBadgeData(
      categoryNameLabel,
      _kCardNeutralBadge,
      _kCardCharcoal,
    );
  }

  final categoryIdLabel = _shortCategoryLabel(service.categoryId);
  if (categoryIdLabel != null) {
    return _CardBadgeData(categoryIdLabel, _kCardNeutralBadge, _kCardCharcoal);
  }

  return _CardBadgeData(l10n.commonService, _kCardNeutralBadge, _kCardCharcoal);
}

String? _shortCategoryLabel(String? raw) {
  final normalized = (raw ?? '')
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (normalized.isEmpty) {
    return null;
  }

  final chunks = normalized
      .split(RegExp(r'\s*(?:>|&|/|\||•|,)\s*'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);

  String candidate = chunks.isNotEmpty ? chunks.first : normalized;
  candidate = _normalizeBadgeForDisplay(candidate);

  const maxLength = 12;
  if (candidate.length <= maxLength) {
    return candidate;
  }

  return '${candidate.substring(0, maxLength - 1).trimRight()}…';
}

String _normalizeBadgeForDisplay(String value) {
  final compact = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (compact.isEmpty) {
    return '';
  }

  final key = compact.toLowerCase();
  const map = {
    'plumber': 'Plumbing',
    'plumbing': 'Plumbing',
    'electrician': 'Electrical',
    'electrical': 'Electrical',
    'cleaning': 'Cleaning',
    'beauty': 'Beauty',
    'repair': 'Repair',
    'delivery': 'Delivery',
    'tutoring': 'Tutoring',
    'it support': 'IT',
  };

  return map[key] ??
      compact
          .split(' ')
          .where((part) => part.isNotEmpty)
          .map(
            (part) =>
                '${part[0].toUpperCase()}${part.length > 1 ? part.substring(1).toLowerCase() : ''}',
          )
          .join(' ');
}

_CardBadgeData _publishedTimeBadge(Service service, AppLocalizations l10n) {
  final createdAt = service.createdAt;
  if (createdAt == null) {
    return _CardBadgeData(l10n.timeJustNow, _kCardAccentBlueSoft, _kCardAccentBlue);
  }

  final now = DateTime.now();
  var diff = now.difference(createdAt.toLocal());
  if (diff.isNegative) {
    diff = Duration.zero;
  }

  String label;
  if (diff.inMinutes < 1) {
    label = l10n.timeJustNow;
  } else if (diff.inHours < 1) {
    label = l10n.timeMinutesAgo(diff.inMinutes);
  } else if (diff.inHours < 24) {
    label = l10n.timeHoursAgo(diff.inHours);
  } else if (diff.inDays == 1) {
    label = l10n.timeYesterday;
  } else {
    label = l10n.timeDaysAgo(diff.inDays);
  }

  return _CardBadgeData(label, _kCardAccentBlueSoft, _kCardAccentBlue);
}

_CardBadgeData? _publicationBadge(Service service, AppLocalizations l10n) {
  if (!service.isMine) {
    return null;
  }

  final status = service.status.trim().toUpperCase();
  if (status == 'PENDING') {
    return _CardBadgeData(l10n.commonStatusPublishing, const Color(0xFFFFF4CF), const Color(0xFF7A5A00));
  }

  if (status == 'PENDING_REVIEW') {
    return _CardBadgeData(l10n.commonStatusNeedsReview, const Color(0xFFFFE3DB), const Color(0xFF8A2F1C));
  }

  return null;
}
