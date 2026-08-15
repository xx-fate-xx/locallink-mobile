import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/router/route_names.dart';
import 'package:locallink/app/settings/app_settings_service.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/widgets/full_screen_photo_viewer.dart';

import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';

class MarkerWidget extends StatefulWidget {
  final MapMarker marker;
  final Location? userLocation;
  final bool deferMediaLoad;
  final bool isFavorite;
  final VoidCallback onClose;
  final VoidCallback? onDetailsTap;
  final VoidCallback? onFavoriteTap;
  final VoidCallback? onJoinTap;
  final VoidCallback? onRouteTap;

  const MarkerWidget({
    super.key,
    required this.marker,
    this.userLocation,
    this.deferMediaLoad = false,
    this.isFavorite = false,
    required this.onClose,
    this.onDetailsTap,
    this.onFavoriteTap,
    this.onJoinTap,
    this.onRouteTap,
  });

  @override
  State<MarkerWidget> createState() => _MarkerWidgetState();
}

class _MarkerWidgetState extends State<MarkerWidget> {
  bool _showingOriginal = false;
  String? _lastLocale;
  int _currentImageIndex = 0;
  late final PageController _imagePageController;
  // Per-index retry counter — incrementing forces CachedNetworkImage to re-fetch.
  final Map<int, int> _imageRetryKeys = {};

  static const _kBg = Color(0xFFF1F5FA);
  static const _kBorder = Color(0xFFD5DCE6);
  static const _kTxtH = Color(0xFF1E3552);
  static const _kTxtMeta = Color(0xFF7A8EA4);
  static const _kPrimary = Color(0xFF2E6DA4);

  @override
  void initState() {
    super.initState();
    _imagePageController = PageController();
    // When auto-translate is OFF, start showing original text
    if (!getIt<AppSettingsService>().autoTranslateListings) {
      _showingOriginal = true;
    }
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(MarkerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.marker.id != widget.marker.id) {
      _imageRetryKeys.clear();
      _currentImageIndex = 0;
      if (_imagePageController.hasClients) {
        _imagePageController.jumpToPage(0);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).languageCode;
    if (_lastLocale != null && _lastLocale != locale) {
      // Reset to default based on current auto-translate setting
      _showingOriginal = !getIt<AppSettingsService>().autoTranslateListings;
    }
    _lastLocale = locale;
  }

  bool _canToggle(MapMarker marker, String locale) {
    final hasOriginalText = marker.originalTitle?.isNotEmpty == true ||
        marker.originalDescription?.isNotEmpty == true;
    if (!hasOriginalText) return false;
    final originalLang = marker.originalLanguage;
    if (originalLang != null && originalLang == locale) return false;
    return marker.showOriginal ||
        (marker.titleTranslations?.containsKey(locale) == true &&
            marker.titleTranslations![locale] != marker.originalTitle);
  }

  @override
  Widget build(BuildContext context) {
    final marker = widget.marker;
    final locale = Localizations.localeOf(context).languageCode;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = (screenWidth - 88).clamp(252.0, 310.0).toDouble();
    final l10n = AppLocalizations.of(context)!;

    final localizedTitle = marker.titleTranslations?[locale] ?? marker.title;
    final localizedDescription =
        marker.descriptionTranslations?[locale] ?? marker.description;
    final displayTitle = _showingOriginal && marker.originalTitle != null
        ? marker.originalTitle!
        : localizedTitle;
    final displayDescription =
        _showingOriginal && marker.originalDescription != null
            ? marker.originalDescription!
            : localizedDescription;

    final typeColor = _getTypeColor(marker.type);
    final categoryLabel = _categoryLabel();
    final distanceLabel = _formatDistance(l10n);

    return Container(
      width: cardWidth,
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _TypeBadge(label: categoryLabel, typeColor: typeColor),
                      _DistanceBadge(label: distanceLabel),
                      if (!marker.isActive) const _PublishingBadge(),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Align(
                  alignment: Alignment.topCenter,
                  child: GestureDetector(
                    onTap: widget.onClose,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: _kBorder,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: _kTxtMeta,
                        size: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Title
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(
              displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _kTxtH,
                height: 1.3,
              ),
            ),
          ),
          // Image
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Builder(builder: (context) {
              if (widget.deferMediaLoad) return _buildPlaceholder(marker.type);
              final urls = (marker.imageUrls.isNotEmpty
                  ? marker.imageUrls
                  : (marker.imageUrl != null && marker.imageUrl!.isNotEmpty
                      ? [marker.imageUrl!]
                      : <String>[]))
                  .map(ApiConstants.resolveMediaUrl)
                  .toList(growable: false);
              if (urls.isEmpty) return _buildPlaceholder(marker.type);
              return _buildImageGallery(urls, marker.type);
            }),
          ),
          // Description
          if (displayDescription.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text(
                displayDescription,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  color: _kTxtMeta,
                  height: 1.4,
                ),
              ),
            ),
          // Translate toggle
          if (_canToggle(marker, locale))
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: GestureDetector(
                onTap: () =>
                    setState(() => _showingOriginal = !_showingOriginal),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      size: 12,
                      color: _kPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _showingOriginal
                          ? l10n.hideOriginalButton
                          : l10n.showOriginalButton,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 11,
                        color: _kPrimary,
                      ).copyWith(
                        decoration: TextDecoration.underline,
                        decorationColor: _kPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          const Divider(height: 1, thickness: 1, color: _kBorder),
          // Footer
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 10),
            child: Row(
              children: [
                Flexible(
                  child: GestureDetector(
                    onTap: marker.authorId != null
                        ? () => context.push(
                              RouteNames.getUserProfilePath(marker.authorId!),
                            )
                        : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: _kBorder,
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: widget.deferMediaLoad ||
                                  marker.authorAvatar == null ||
                                  marker.authorAvatar!.isEmpty
                              ? const Icon(
                                  Icons.person_rounded,
                                  size: 16,
                                  color: _kTxtMeta,
                                )
                              : Image(
                                  image: CachedNetworkImageProvider(
                                    ApiConstants.resolveMediaUrl(
                                        marker.authorAvatar!),
                                    maxWidth: 56,
                                    maxHeight: 56,
                                  ),
                                  fit: BoxFit.cover,
                                ),
                        ),
                        const SizedBox(width: 7),
                        if (marker.authorName?.trim().isNotEmpty == true)
                          Flexible(
                            child: Text(
                              marker.authorName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AdaptiveFonts.soraLike(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: marker.authorId != null
                                    ? _kPrimary
                                    : _kTxtH,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.onRouteTap != null) ...[
                  _FooterButton(
                    label: l10n.commonRoute,
                    onTap: widget.onRouteTap!,
                    filled: false,
                  ),
                  const SizedBox(width: 6),
                ],
                _FooterButton(
                  label: l10n.commonView,
                  onTap: widget.onDetailsTap ?? widget.onJoinTap ?? () {},
                  filled: true,
                  fillColor: typeColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageGallery(List<String> urls, MarkerType type) {
    if (urls.length == 1) {
      final retryKey = _imageRetryKeys[0] ?? 0;
      return GestureDetector(
        onLongPress: () => showFullScreenPhotoViewer(
          context: context,
          initialIndex: 0,
          count: 1,
          imageBuilder: (ctx, _) => CachedNetworkImage(
            imageUrl: urls[0],
            fit: BoxFit.contain,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 2.2,
            child: CachedNetworkImage(
              key: ValueKey('img_0_$retryKey'),
              imageUrl: urls[0],
              fit: BoxFit.cover,
              memCacheWidth: 520,
              memCacheHeight: 280,
              maxWidthDiskCache: 520,
              maxHeightDiskCache: 280,
              fadeInDuration: Duration.zero,
              fadeOutDuration: Duration.zero,
              placeholderFadeInDuration: Duration.zero,
              placeholder: (_, __) => _buildPlaceholder(type),
              errorWidget: (_, __, ___) => _buildRetryWidget(type, 0),
            ),
          ),
        ),
      );
    }

    // Multiple images — swipeable PageView with dots
    return GestureDetector(
      onLongPress: () => showFullScreenPhotoViewer(
        context: context,
        initialIndex: _currentImageIndex,
        count: urls.length,
        imageBuilder: (ctx, i) => CachedNetworkImage(
          imageUrl: urls[i],
          fit: BoxFit.contain,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 2.2,
          child: Stack(
            children: [
              PageView.builder(
                controller: _imagePageController,
                itemCount: urls.length,
                onPageChanged: (i) => setState(() => _currentImageIndex = i),
                itemBuilder: (ctx, i) {
                  final retryKey = _imageRetryKeys[i] ?? 0;
                  return CachedNetworkImage(
                    key: ValueKey('img_${i}_$retryKey'),
                    imageUrl: urls[i],
                    fit: BoxFit.cover,
                    memCacheWidth: 520,
                    memCacheHeight: 280,
                    maxWidthDiskCache: 520,
                    maxHeightDiskCache: 280,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                    placeholderFadeInDuration: Duration.zero,
                    placeholder: (_, __) => _buildPlaceholder(type),
                    errorWidget: (_, __, ___) => _buildRetryWidget(type, i),
                  );
                },
              ),
              // Dot indicator
              Positioned(
                bottom: 6,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(urls.length, (i) {
                    final active = i == _currentImageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: active ? 10 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white
                            : Colors.white.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRetryWidget(MarkerType type, int index) {
    final color = _getTypeColor(type);
    return GestureDetector(
      onTap: () => setState(() {
        _imageRetryKeys[index] = (_imageRetryKeys[index] ?? 0) + 1;
      }),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 2.2,
          child: Container(
            color: color.withOpacity(0.10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.refresh_rounded, color: color.withOpacity(0.7), size: 28),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context)!.mapTapToRetry,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 11,
                    color: color.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder(MarkerType type) {
    final color = _getTypeColor(type);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 2.2,
        child: Container(
          color: color.withOpacity(0.10),
          child: Icon(
            _getTypeIcon(type),
            color: color.withOpacity(0.55),
            size: 34,
          ),
        ),
      ),
    );
  }

  String _categoryLabel() {
    final category = widget.marker.category?.trim();
    if (category != null && category.isNotEmpty) return category;
    final l10n = AppLocalizations.of(context)!;
    switch (widget.marker.type) {
      case MarkerType.job:
        return l10n.mapTypeJobs;
      case MarkerType.note:
        return l10n.mapTypeNotes;
      case MarkerType.request:
        return l10n.mapTypeRequests;
      case MarkerType.product:
        return l10n.mapTypeMarket;
      case MarkerType.service:
        return l10n.mapTypeServices;
      case MarkerType.events:
        return l10n.mapTypeEvents;
      case MarkerType.poputi:
        return l10n.mapTypePoputi;
    }
  }

  String _formatDistance(AppLocalizations l10n) {
    if (widget.userLocation == null) return '';
    final km = widget.userLocation!.distanceTo(widget.marker.location);
    if (km < 1) return '${(km * 1000).round()} м';
    if (km < 10) return '${km.toStringAsFixed(1)} км';
    return '${km.round()} км';
  }

  Color _getTypeColor(MarkerType type) {
    switch (type) {
      case MarkerType.job:
        return const Color(0xFF2E6DA4);
      case MarkerType.product:
        return const Color(0xFF359D6A);
      case MarkerType.service:
        return const Color(0xFFE89049);
      case MarkerType.request:
        return const Color(0xFFA560D5);
      case MarkerType.note:
        return const Color(0xFFB07A30);
      case MarkerType.events:
        return const Color(0xFFE75850);
      case MarkerType.poputi:
        return const Color(0xFF2E6DA4);
    }
  }

  IconData _getTypeIcon(MarkerType type) {
    switch (type) {
      case MarkerType.job:
        return Icons.work_outline_rounded;
      case MarkerType.note:
        return Icons.note_alt_outlined;
      case MarkerType.request:
        return Icons.help_outline_rounded;
      case MarkerType.poputi:
        return Icons.directions_car_outlined;
      case MarkerType.events:
        return Icons.event_outlined;
      case MarkerType.service:
        return Icons.build_outlined;
      case MarkerType.product:
        return Icons.shopping_bag_outlined;
    }
  }
}

// Badges

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color typeColor;

  const _TypeBadge({required this.label, required this.typeColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 160),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: typeColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: typeColor.withOpacity(0.25)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AdaptiveFonts.soraLike(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: typeColor,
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
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEBEFF5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD5DCE6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.near_me_rounded, size: 11, color: Color(0xFF7A8EA4)),
          const SizedBox(width: 3),
          Text(
            label,
            style: AdaptiveFonts.soraLike(
              fontSize: 11,
              color: const Color(0xFF7A8EA4),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublishingBadge extends StatelessWidget {
  const _PublishingBadge();

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFB07A30);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 10,
            height: 10,
            child: CircularProgressIndicator(
              strokeWidth: 1.6,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            AppLocalizations.of(context)!.commonStatusPublishing,
            style: AdaptiveFonts.soraLike(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// Footer button

class _FooterButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final Color? fillColor;

  const _FooterButton({
    required this.label,
    required this.onTap,
    required this.filled,
    this.fillColor,
  });

  static const _kBg = Color(0xFFF1F5FA);
  static const _kBorder = Color(0xFFD5DCE6);
  static const _kTxtH = Color(0xFF1E3552);

  @override
  Widget build(BuildContext context) {
    final bgColor = filled ? (fillColor ?? const Color(0xFF2E6DA4)) : _kBg;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: filled ? null : Border.all(color: _kBorder),
        ),
        child: Text(
          label,
          style: AdaptiveFonts.soraLike(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: filled ? Colors.white : _kTxtH,
          ),
        ),
      ),
    );
  }
}
