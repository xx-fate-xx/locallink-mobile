import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/di/injection.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../domain/entities/job.dart';
import '../../../../shared/widgets/listing_text_section.dart';
import '../../../../shared/widgets/listing_owner_actions_button.dart';
import 'package:locallink/core/utils/currency_extension.dart';

const Color _kCardWhite = Color(0xFFFFFFFF);
const Color _kCardCharcoal = Color(0xFF3A414A);
const Color _kCardMuted = Color(0xFF7A838D);
const Color _kCardStroke = Color(0xFFE1E5EA);
const Color _kCardAccentBlue = AppColors.primary;
const Color _kCardAccentBlueSoft = Color(0xFFEAF2FA);
const Color _kCardNeutralBadge = Color(0xFFF1F3F6);
const Color _kCardPriceGreen = AppColors.primaryDark;

class JobCard extends StatefulWidget {
  final Job job;
  final VoidCallback? onTap;
  final VoidCallback? onRespondTap;
  final VoidCallback? onEditTap;
  final VoidCallback? onMapTap;
  final VoidCallback? onStopLiveTrackingTap;
  final VoidCallback? onStartLiveTrackingTap;
  final VoidCallback? onRequestLiveTap;
  final VoidCallback? onToggleActiveTap;
  final VoidCallback? onDeleteTap;

  const JobCard({
    super.key,
    required this.job,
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
  State<JobCard> createState() => _JobCardState();
}

class _JobCardState extends State<JobCard> {
  bool _isPressed = false;

  String? _distanceLabel() {
    final latitude = widget.job.latitude;
    final longitude = widget.job.longitude;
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

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final budgetAmount = _formatBudgetAmount(job.price);
    final paymentSuffix = _paymentSuffix(job.paymentType);
    final compactLocation = _compactLocation(job.location);
    final l10n = AppLocalizations.of(context)!;
    final publishedBadge = _publishedTimeBadge(job, l10n);
    final categoryBadge = _categoryBadge(job);
    final publicationBadge = _publicationBadge(job, l10n);
    final classificationNoticeBadge = _classificationNoticeBadge(job, l10n);
    final distanceLabel = _distanceLabel();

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
                    if (categoryBadge != null)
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
                    if (classificationNoticeBadge != null)
                      _CardBadge(
                        label: classificationNoticeBadge.label,
                        color: classificationNoticeBadge.color,
                        textColor: classificationNoticeBadge.textColor,
                      ),
                    if (job.liveStartedAt != null)
                      _LiveBadge(
                        isPaused: job.liveIsPaused,
                        label: job.liveIsPaused
                            ? l10n.liveTrackingPaused
                            : l10n.liveTrackingBadge,
                      ),
                    if (job.isMine)
                      _ViewsBadge(label: '${job.views}')
                    else if (distanceLabel != null)
                      _DistanceBadge(label: distanceLabel),
                  ],
                ),
                const SizedBox(height: 10),
                ListingTextSection(
                  title: job.title,
                  description: job.description,
                  originalTitle: job.originalTitle,
                  originalDescription: job.originalDescription,
                  showOriginal: job.showOriginal,
                  titleStyle: AdaptiveFonts.coinyLike(
                    text: job.title,
                    fontSize: 20,
                    color: _kCardCharcoal,
                  ),
                  titleMaxLines: 2,
                  descriptionStyle: AdaptiveFonts.carmeLike(
                    text: job.description,
                    fontSize: 12,
                    height: 1.4,
                    color: _kCardMuted,
                  ),
                  descriptionMaxLines: 3,
                  spacingBetween: 10,
                ),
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
                                (job.price == 0 || job.isNegotiable)
                                    ? 'Договорная'
                                    : (paymentSuffix.isNotEmpty
                                        ? '${job.price.toCurrency(context, from: job.currency)} $paymentSuffix'
                                        : job.price.toCurrency(context, from: job.currency)),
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
                // Bottom row: owner edit menu or author + view
                if (job.isMine)
                  ListingOwnerActionsButton(
                    isActive: job.status.toUpperCase() == 'ACTIVE',
                    liveRequestStatus: job.liveRequestStatus,
                    isLiveActive:
                        job.liveStartedAt != null || job.locationType == 'live',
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
                                (job.ownerAvatarUrl != null &&
                                    job.ownerAvatarUrl!.isNotEmpty)
                                ? CachedNetworkImageProvider(ApiConstants.resolveMediaUrl(job.ownerAvatarUrl!))
                                : null,
                            child:
                                (job.ownerAvatarUrl == null ||
                                    job.ownerAvatarUrl!.isEmpty)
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
                              job.ownerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AdaptiveFonts.carmeLike(
                                text: job.ownerName,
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
                        onPressed: job.isMine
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
                          job.isMine ? l10n.commonEdit : l10n.commonView,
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

  static String _formatBudgetAmount(double budget) {
    final normalized = budget.round();
    final raw = normalized.toString();
    final buffer = StringBuffer();
    for (var index = 0; index < raw.length; index++) {
      final reverseIndex = raw.length - index;
      buffer.write(raw[index]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  static String _paymentSuffix(String paymentType) {
    switch (paymentType.trim().toLowerCase()) {
      case 'hourly':
        return '/ h';
      case 'daily':
        return '/ d';
      case 'weekly':
        return '/ w';
      case 'monthly':
        return '/ m';
      default:
        return '';
    }
  }

  static String _priceLabel(String amount, String currency, String suffix) {
    final base = '$amount $currency';
    if (suffix.isEmpty) {
      return base;
    }
    return '$base $suffix';
  }

  static String _compactLocation(String rawLocation) {
    final parts = rawLocation
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .where((part) => !_isPlusCode(part))
        .map(_cleanLocationPart)
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return rawLocation;
    }

    String city = '';
    String area = '';

    for (final part in parts) {
      final lower = part.toLowerCase();

      if (_isCityToken(lower)) {
        city = _normalizeCity(part);
        continue;
      }

      if (_looksLikeDistrict(lower) && area.isEmpty) {
        area = _normalizeDistrict(part);
        continue;
      }

      if (city.isEmpty) {
        city = _normalizeCity(part);
      } else if (area.isEmpty) {
        area = _normalizeDistrict(part);
      }
    }

    if (city.isEmpty && parts.length >= 2) {
      if (_looksLikeDistrict(parts.first.toLowerCase()) &&
          _isCityToken(parts[1].toLowerCase())) {
        city = _normalizeCity(parts[1]);
        area = _normalizeDistrict(parts.first);
      }
    }

    if (city.isEmpty) {
      city = _normalizeCity(parts.first);
    }

    if (area.isEmpty || area.toLowerCase() == city.toLowerCase()) {
      return city;
    }

    return '$city, $area';
  }

  static String _cleanLocationPart(String value) {
    return value
        .replaceAll(
          RegExp(
            r'\b(mahalla|махалля|kvartal|квартал|block|дом|house|улица|street|st\.?|проспект)\b.*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[-–]+$'), '')
        .trim();
  }

  static bool _isCityToken(String lower) {
    return lower.contains('tashkent') ||
        lower.contains('toshkent') ||
        lower.contains('ташкент');
  }

  static bool _looksLikeDistrict(String lower) {
    return lower.contains('district') ||
        lower.contains('район') ||
        lower.contains('tumani') ||
        lower.contains('тумани');
  }

  static String _normalizeCity(String city) {
    final cleaned = city
        .replaceAll(
          RegExp(r'\b(city|city of|г\.?|город)\b', caseSensitive: false),
          '',
        )
        .trim();

    final lower = cleaned.toLowerCase();
    if (lower == 'tashkent' || lower == 'toshkent' || lower == 'ташкент') {
      return 'Tashkent';
    }

    return _capitalizeWords(_transliterateToLatin(cleaned));
  }

  static String _normalizeDistrict(String area) {
    final cleaned = area
        .replaceAll(
          RegExp(r'\b(district|район|tumani|тумани)\b', caseSensitive: false),
          '',
        )
        .trim();

    final lower = cleaned.toLowerCase();
    for (final entry in _districtAliases.entries) {
      if (lower.contains(entry.key)) {
        return entry.value;
      }
    }

    return _capitalizeWords(_transliterateToLatin(cleaned));
  }

  static const Map<String, String> _districtAliases = {
    'chilonzor': 'Chilonzor',
    'chilanzar': 'Chilonzor',
    'чилонзор': 'Chilonzor',
    'чиланзар': 'Chilonzor',
    'yunusabad': 'Yunusabad',
    'yunusobod': 'Yunusabad',
    'юнусабад': 'Yunusabad',
    'yakkasaroy': 'Yakkasaroy',
    'яккасарай': 'Yakkasaroy',
    'mirzo ulugbek': 'Mirzo Ulugbek',
    'мирзо улугбек': 'Mirzo Ulugbek',
    'shaykhantakhur': 'Shaykhantakhur',
    'shayxontohur': 'Shaykhantakhur',
    'шайхантахур': 'Shaykhantakhur',
    'olmazor': 'Olmazor',
    'алмазар': 'Olmazor',
    'uchtepa': 'Uchtepa',
    'учтепа': 'Uchtepa',
    'sergeli': 'Sergeli',
    'сергели': 'Sergeli',
    'bektemir': 'Bektemir',
    'бектемир': 'Bektemir',
    'yashnobod': 'Yashnobod',
    'яшнабад': 'Yashnobod',
  };

  static String _transliterateToLatin(String input) {
    const map = {
      'а': 'a',
      'б': 'b',
      'в': 'v',
      'г': 'g',
      'д': 'd',
      'е': 'e',
      'ё': 'yo',
      'ж': 'zh',
      'з': 'z',
      'и': 'i',
      'й': 'y',
      'к': 'k',
      'л': 'l',
      'м': 'm',
      'н': 'n',
      'о': 'o',
      'п': 'p',
      'р': 'r',
      'с': 's',
      'т': 't',
      'у': 'u',
      'ф': 'f',
      'х': 'kh',
      'ц': 'ts',
      'ч': 'ch',
      'ш': 'sh',
      'щ': 'sh',
      'ъ': '',
      'ы': 'y',
      'ь': '',
      'э': 'e',
      'ю': 'yu',
      'я': 'ya',
      'қ': 'q',
      'ғ': 'gʻ',
      'ў': 'oʻ',
      'ҳ': 'h',
    };

    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      final lower = char.toLowerCase();
      final mapped = map[lower];
      if (mapped == null) {
        buffer.write(char);
      } else if (char == lower) {
        buffer.write(mapped);
      } else {
        if (mapped.isEmpty) {
          continue;
        }
        buffer.write('${mapped[0].toUpperCase()}${mapped.substring(1)}');
      }
    }

    return buffer.toString();
  }

  static String _capitalizeWords(String value) {
    if (value.isEmpty) {
      return value;
    }

    return value
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map(
          (part) =>
              '${part[0].toUpperCase()}${part.length > 1 ? part.substring(1) : ''}',
        )
        .join(' ');
  }

  static bool _isPlusCode(String value) {
    final upper = value.toUpperCase();
    return RegExp(
          r'^[23456789CFGHJMPQRVWX]{2,}\+[23456789CFGHJMPQRVWX]{2,}$',
        ).hasMatch(upper) ||
        upper.contains('+');
  }

  static _CardBadgeData? _categoryBadge(Job job) {
    final rawName = job.aiBadgeLabel.trim();
    if (rawName.isEmpty) {
      return null;
    }

    final shortName = _shortCategoryLabel(rawName, maxLength: 18);
    if (shortName.isEmpty) {
      return null;
    }

    return _CardBadgeData(shortName, _kCardNeutralBadge, _kCardCharcoal);
  }

  static String _shortCategoryLabel(String value, {int maxLength = 18}) {
    final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) {
      return '';
    }

    final compact = _compactCompositeCategoryName(normalized);

    if (compact.length <= maxLength) {
      return compact;
    }

    final clipped = compact.substring(0, maxLength - 1).trimRight();
    return '$clipped…';
  }

  static String _compactCompositeCategoryName(String value) {
    final separators = RegExp(r'\s*(?:&|/|\||•)\s*');
    final parts = value
        .split(separators)
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);

    if (parts.length <= 1) {
      return value;
    }

    parts.sort((left, right) => left.length.compareTo(right.length));
    return parts.first;
  }

  static _CardBadgeData _publishedTimeBadge(Job job, AppLocalizations l10n) {
    final now = DateTime.now();
    final createdAt = job.createdAt.toLocal();
    var diff = now.difference(createdAt);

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

  static _CardBadgeData? _publicationBadge(Job job, AppLocalizations l10n) {
    if (!job.isMine) {
      return null;
    }

    final status = job.status.trim().toUpperCase();
    if (status == 'PENDING') {
      return _CardBadgeData(l10n.commonStatusPublishing, const Color(0xFFFFF4CF), const Color(0xFF7A5A00));
    }

    if (status == 'PENDING_REVIEW') {
      return _CardBadgeData(l10n.commonStatusNeedsReview, const Color(0xFFFFE3DB), const Color(0xFF8A2F1C));
    }

    return null;
  }

  static _CardBadgeData? _classificationNoticeBadge(Job job, AppLocalizations l10n) {
    final notice = job.classificationNotice?.trim() ?? '';
    if (notice.isEmpty) {
      return null;
    }

    return _CardBadgeData(l10n.commonStatusTypeAdjusted, const Color(0xFFE8F1FF), const Color(0xFF1E4D8F));
  }
}

class _CardBadgeData {
  final String label;
  final Color color;
  final Color textColor;

  const _CardBadgeData(this.label, this.color, this.textColor);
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

// ─── Live tracking badge ─────────────────────────────────────────────────────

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
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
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

// ─── Live tracking bottom controls (for owner's live listings) ───────────────

class _LiveTrackingControls extends StatefulWidget {
  final bool liveIsPaused;
  final DateTime? liveStartedAt;
  final VoidCallback? onStop;
  final VoidCallback? onEdit;
  final dynamic l10n; // AppLocalizations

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
    if (started == null) {
      _remaining = _maxDuration;
      return;
    }
    final elapsed = DateTime.now().difference(started);
    _remaining = elapsed >= _maxDuration ? Duration.zero : _maxDuration - elapsed;
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  bool get _isNearExpiry => _remaining.inMinutes < 60;

  @override
  Widget build(BuildContext context) {
    final timerColor = _isNearExpiry ? const Color(0xFFE53935) : const Color(0xFF2E7D32);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Countdown row
        Row(
          children: [
            Icon(Icons.timer_outlined, size: 14, color: timerColor),
            const SizedBox(width: 4),
            Text(
              widget.l10n.liveTrackingExpiresIn(_formatDuration(_remaining)) as String,
              style: GoogleFonts.balsamiqSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: timerColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Stop + Edit buttons
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: widget.onStop,
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: Text(
                    widget.l10n.liveTrackingStopButton as String,
                    style: AdaptiveFonts.almaraiLike(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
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
                child: Text(
                  widget.l10n.commonEdit as String,
                  style: AdaptiveFonts.almaraiLike(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─── Start / Resume live tracking button (shown when tracking is stopped) ────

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
              label: Text(
                l10n.liveTrackingStartButton as String,
                style: AdaptiveFonts.almaraiLike(fontSize: 13, fontWeight: FontWeight.w700),
              ),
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
            child: Text(
              l10n.commonEdit as String,
              style: AdaptiveFonts.almaraiLike(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
