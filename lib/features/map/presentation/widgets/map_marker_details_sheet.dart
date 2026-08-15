import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import '../../../../shared/widgets/comment_thread_section.dart';
import '../../../../shared/widgets/full_screen_photo_viewer.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';

// ─────────────────────────────────────────────────────────────
//  Convenience function – call from map_page.dart
// ─────────────────────────────────────────────────────────────

Future<void> showMapMarkerDetailsSheet(
  BuildContext context, {
  required MapMarker marker,
  Location? userLocation,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: false,
    builder: (_) => MapMarkerDetailsSheet(
      marker: marker,
      userLocation: userLocation,
    ),
  );
}

// ─────────────────────────────────────────────────────────────
//  MapMarkerDetailsSheet
// ─────────────────────────────────────────────────────────────

class MapMarkerDetailsSheet extends StatefulWidget {
  final MapMarker marker;
  final Location? userLocation;

  const MapMarkerDetailsSheet({
    super.key,
    required this.marker,
    this.userLocation,
  });

  @override
  State<MapMarkerDetailsSheet> createState() => _MapMarkerDetailsSheetState();
}

class _MapMarkerDetailsSheetState extends State<MapMarkerDetailsSheet> {
  // ── Design tokens ────────────────────────────────────────────
  static const _kBg = Color(0xFFF1F5FA);
  static const _kSurface = Color(0xFFFFFFFF);
  static const _kBorder = Color(0xFFD5DCE6);
  static const _kTxtH = Color(0xFF1E3552);
  static const _kTxtMeta = Color(0xFF7A8EA4);
  static const _kPrimary = Color(0xFF2E6DA4);

  // ── Image gallery ────────────────────────────────────────────
  int _currentImageIndex = 0;
  late PageController _imagePageController;
  final Map<int, int> _imageRetryKeys = {};

  // ── Translation ──────────────────────────────────────────────
  bool _showingOriginal = false;

  // ── Interactions / comments ──────────────────────────────────
  bool _isInteractionsLoading = false;
  String? _interactionsError;
  List<Map<String, dynamic>> _interactions = const [];

  // ── Owner of the listing (for 'Author' badge in comments) ─────
  String? _ownerUserId;

  // ── Action (join event / respond to request) ─────────────────
  bool _isActionInProgress = false;
  bool _actionDone = false;

  @override
  void initState() {
    super.initState();
    _imagePageController = PageController();
    _loadInteractions();
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    super.dispose();
  }

  // ── Helpers ───────────────────────────────────────────────────

  Color _typeColor() => switch (widget.marker.type) {
        MarkerType.note => const Color(0xFFF5C55F),
        MarkerType.request => const Color(0xFFA560D5),
        MarkerType.events => const Color(0xFFE75850),
        _ => _kPrimary,
      };

  String _typeLabel(AppLocalizations l10n) => switch (widget.marker.type) {
        MarkerType.note => l10n.mapFilterNotes,
        MarkerType.request => l10n.mapFilterRequests,
        MarkerType.events => l10n.mapFilterEvents,
        _ => widget.marker.type.label,
      };

  bool _canToggleTranslation(String locale) {
    final m = widget.marker;
    final hasOriginal = m.originalTitle?.isNotEmpty == true ||
        m.originalDescription?.isNotEmpty == true;
    if (!hasOriginal) return false;
    final origLang = m.originalLanguage;
    if (origLang != null && origLang == locale) return false;
    return m.showOriginal ||
        (m.titleTranslations?.containsKey(locale) == true &&
            m.titleTranslations![locale] != m.originalTitle);
  }

  String? _currentUserId() {
    final auth = context.read<AuthBloc>().state;
    if (auth is AuthAuthenticated) return auth.user.id.toString();
    return null;
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')}.${l.month.toString().padLeft(2, '0')}.${l.year} '
        '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  String _formatDateShort(DateTime? dt) {
    if (dt == null) return '';
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')}.${l.month.toString().padLeft(2, '0')}.${l.year}';
  }

  String _interactionsEndpoint(int id) {
    return switch (widget.marker.type) {
      MarkerType.note =>
        ApiConstants.mapNoteInteractions.replaceFirst('{id}', '$id'),
      MarkerType.request =>
        ApiConstants.mapRequestInteractions.replaceFirst('{id}', '$id'),
      MarkerType.events =>
        ApiConstants.mapEventInteractions.replaceFirst('{id}', '$id'),
      _ => '/map/${widget.marker.type.value}/$id/interactions',
    };
  }

  String _interactionReplyEndpoint(String interactionId) {
    return switch (widget.marker.type) {
      MarkerType.note => ApiConstants.mapNoteInteractionReply
          .replaceFirst('{id}', interactionId),
      MarkerType.request => ApiConstants.mapRequestInteractionReply
          .replaceFirst('{id}', interactionId),
      MarkerType.events => ApiConstants.mapEventInteractionReply
          .replaceFirst('{id}', interactionId),
      _ =>
        '/map/${widget.marker.type.value}/interactions/$interactionId/reply',
    };
  }

  // ── API calls ─────────────────────────────────────────────────

  Future<void> _loadInteractions({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isInteractionsLoading = true;
        _interactionsError = null;
      });
    }

    try {
      final client = getIt<DioClient>();
      final resp = await client.dio
          .get<dynamic>(_interactionsEndpoint(widget.marker.id));

      List<dynamic> list;
      String? ownerId;
      final raw = resp.data;
      if (raw is List) {
        list = raw;
      } else if (raw is Map && raw['data'] is List) {
        list = raw['data'] as List;
        ownerId = raw['ownerId']?.toString();
      } else {
        list = const [];
      }

      final parsed = list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);

      if (!mounted) return;
      setState(() {
        _interactions = parsed;
        if (ownerId != null) _ownerUserId = ownerId;
        _isInteractionsLoading = false;
        _interactionsError = null;
      });
    } catch (_) {
      // Gracefully degrade – backend may not support this endpoint yet.
      if (!mounted) return;
      setState(() {
        _isInteractionsLoading = false;
      });
    }
  }

  Future<void> _sendTopLevelComment(String message) async {
    final client = getIt<DioClient>();
    await client.dio.post<dynamic>(
      _interactionsEndpoint(widget.marker.id),
      data: {'message': message, 'type': 'comment'},
    );
    await _loadInteractions(silent: true);
  }

  Future<void> _sendReply(
    String interactionId,
    String message, {
    String? parentReplyId,
  }) async {
    final client = getIt<DioClient>();
    final payload = <String, dynamic>{'message': message};
    if (parentReplyId != null) payload['parentReplyId'] = parentReplyId;
    await client.dio.post<dynamic>(
      _interactionReplyEndpoint(interactionId),
      data: payload,
    );
    await _loadInteractions(silent: true);
  }

  Future<void> _joinEvent() async {
    if (_isActionInProgress) return;
    setState(() => _isActionInProgress = true);
    try {
      final client = getIt<DioClient>();
      await client.dio.post<dynamic>(
        ApiConstants.joinMapEvent
            .replaceFirst('{id}', '${widget.marker.id}'),
      );
      if (!mounted) return;
      setState(() {
        _actionDone = true;
        _isActionInProgress = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _assignToRequest() async {
    if (_isActionInProgress) return;
    setState(() => _isActionInProgress = true);
    try {
      final client = getIt<DioClient>();
      await client.dio.post<dynamic>(
        ApiConstants.assignToMapRequest
            .replaceFirst('{id}', '${widget.marker.id}'),
        data: {'message': ''},
      );
      if (!mounted) return;
      setState(() {
        _actionDone = true;
        _isActionInProgress = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final marker = widget.marker;
    final locale = Localizations.localeOf(context).languageCode;
    final l10n = AppLocalizations.of(context)!;
    final typeColor = _typeColor();

    final localizedTitle = marker.titleTranslations?[locale] ?? marker.title;
    final localizedDesc =
        marker.descriptionTranslations?[locale] ?? marker.description;
    final displayTitle =
        (_showingOriginal && marker.originalTitle != null)
            ? marker.originalTitle!
            : localizedTitle;
    final displayDesc =
        (_showingOriginal && marker.originalDescription != null)
            ? marker.originalDescription!
            : localizedDesc;

    final imageUrls = (marker.imageUrls.isNotEmpty
        ? marker.imageUrls
        : (marker.imageUrl?.isNotEmpty == true
            ? [marker.imageUrl!]
            : <String>[]))
        .map(ApiConstants.resolveMediaUrl)
        .toList(growable: false);

    // Extra padding so the nav bar + centered FAB (75 px, half protruding
    // above the nav bar) never obscure the last comment.
    const _kNavBarHeight = kBottomNavigationBarHeight; // 56
    const _kFabOverhang = 40.0; // half of 75px FAB + margin
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom +
        _kNavBarHeight +
        _kFabOverhang;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 1.0,
      snap: true,
      snapSizes: const [0.55, 0.75, 1.0],
      builder: (ctx, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: _kBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          clipBehavior: Clip.hardEdge,
          child: Column(
            children: [
              // ── Handle bar ──
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _kBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // ── Scrollable body ──
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: EdgeInsets.only(bottom: bottomPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Image gallery
                      if (imageUrls.isNotEmpty)
                        _buildImageGallery(imageUrls, typeColor),

                      // Type + date badges
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _TypeBadge(
                              label: _typeLabel(l10n),
                              color: typeColor,
                            ),
                            if (marker.createdAt != null)
                              _MetaBadge(
                                  label: _formatDateShort(marker.createdAt)),
                            if (!marker.isActive)
                              _MetaBadge(
                                label: l10n.mapInactiveStatus,
                                bgColor:
                                    Colors.grey.shade200,
                                textColor: Colors.grey.shade700,
                              ),
                          ],
                        ),
                      ),

                      // Title
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Text(
                          displayTitle,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: _kTxtH,
                            height: 1.3,
                          ),
                        ),
                      ),

                      // Description
                      if (displayDesc.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Text(
                            displayDesc,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 14,
                              color: _kTxtH.withOpacity(0.8),
                              height: 1.55,
                            ),
                          ),
                        ),

                      // Translate toggle
                      if (_canToggleTranslation(locale))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                          child: GestureDetector(
                            onTap: () => setState(
                                () => _showingOriginal = !_showingOriginal),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.translate_rounded,
                                    size: 14, color: _kPrimary),
                                const SizedBox(width: 4),
                                Text(
                                  _showingOriginal
                                      ? l10n.hideOriginalButton
                                      : l10n.showOriginalButton,
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 12,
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

                      // Author row
                      if (marker.authorName?.trim().isNotEmpty == true)
                        _buildAuthorRow(marker),

                      // Type-specific section
                      _buildTypeSection(marker, typeColor, l10n),

                      const SizedBox(height: 12),
                      const Divider(height: 1, thickness: 1, color: _kBorder),
                      const SizedBox(height: 4),

                      // Comments
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: CommentThreadSection(
                          comments: _interactions,
                          ownerUserId: _ownerUserId,
                          currentUserId: _currentUserId(),
                          currentLocale: locale,
                          isLoading: _isInteractionsLoading,
                          error: _interactionsError,
                          onSendTopLevel: _sendTopLevelComment,
                          onSendReply: _sendReply,
                          onRetry: _loadInteractions,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Section builders ──────────────────────────────────────────

  Widget _buildAuthorRow(MapMarker marker) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: GestureDetector(
        onTap: marker.authorId != null
            ? () => context.push(
                  RouteNames.getUserProfilePath(marker.authorId!),
                )
            : null,
        child: Row(
          children: [
            _AuthorAvatar(url: marker.authorAvatar, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    marker.authorName!,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: marker.authorId != null ? _kPrimary : _kTxtH,
                    ),
                  ),
                  if (marker.createdAt != null)
                    Text(
                      _formatDate(marker.createdAt),
                      style: AdaptiveFonts.soraLike(
                        fontSize: 11,
                        color: _kTxtMeta,
                      ),
                    ),
                ],
              ),
            ),
            if (marker.authorId != null)
              const Icon(Icons.chevron_right, size: 18, color: _kTxtMeta),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSection(
    MapMarker marker,
    Color typeColor,
    AppLocalizations l10n,
  ) {
    return switch (marker.type) {
      MarkerType.note => _buildNoteSection(marker),
      MarkerType.request => _buildRequestSection(marker, typeColor),
      MarkerType.events => _buildEventSection(marker, typeColor),
      _ => const SizedBox(height: 8),
    };
  }

  Widget _buildNoteSection(MapMarker marker) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];
    if (marker.price != null && marker.price! > 0) {
      rows.add(_InfoChip(
        icon: Icons.attach_money_rounded,
        label: marker.formattedPrice,
      ));
    }
    if (marker.expiresAt != null) {
      rows.add(_InfoChip(
        icon: Icons.timer_outlined,
        label: l10n.mapExpires(_formatDate(marker.expiresAt)),
      ));
    }
    if (marker.category?.isNotEmpty == true) {
      rows.add(_InfoChip(
        icon: Icons.label_outline_rounded,
        label: marker.category!,
      ));
    }
    if (rows.isEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(spacing: 8, runSpacing: 6, children: rows),
    );
  }

  Widget _buildRequestSection(MapMarker marker, Color typeColor) {
    final l10n = AppLocalizations.of(context)!;
    final chips = <Widget>[];
    if (marker.price != null && marker.price! > 0) {
      chips.add(_InfoChip(
        icon: Icons.attach_money_rounded,
        label: marker.formattedPrice,
        color: typeColor,
      ));
    }
    if (marker.expiresAt != null) {
      chips.add(_InfoChip(
        icon: Icons.timer_outlined,
        label: l10n.mapDeadline(_formatDateShort(marker.expiresAt)),
      ));
    }
    if (marker.category?.isNotEmpty == true) {
      chips.add(_InfoChip(
        icon: Icons.category_outlined,
        label: marker.category!,
      ));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chips.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 6, children: chips),
          if (!marker.isMine) ...[
            if (chips.isNotEmpty) const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: (_isActionInProgress || _actionDone)
                    ? null
                    : _assignToRequest,
                style: FilledButton.styleFrom(
                  backgroundColor: typeColor,
                  disabledBackgroundColor:
                      _actionDone ? typeColor.withOpacity(0.6) : null,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isActionInProgress
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _actionDone
                            ? Icons.check_rounded
                            : Icons.volunteer_activism_rounded,
                        color: Colors.white,
                      ),
                label: Text(
                  _actionDone ? l10n.mapApplied : l10n.mapRespondToRequest,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEventSection(MapMarker marker, Color typeColor) {
    final l10n = AppLocalizations.of(context)!;
    final chips = <Widget>[];
    if (marker.createdAt != null) {
      chips.add(_InfoChip(
        icon: Icons.calendar_today_rounded,
        label: _formatDate(marker.createdAt),
      ));
    }
    if (marker.expiresAt != null) {
      chips.add(_InfoChip(
        icon: Icons.event_rounded,
        label: l10n.mapUntil(_formatDate(marker.expiresAt)),
      ));
    }
    if (marker.price != null && marker.price! > 0) {
      chips.add(_InfoChip(
        icon: Icons.paid_rounded,
        label: marker.formattedPrice,
        color: typeColor,
      ));
    }
    if (marker.category?.isNotEmpty == true) {
      chips.add(_InfoChip(
        icon: Icons.category_outlined,
        label: marker.category!,
      ));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chips.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 6, children: chips),
          if (!marker.isMine) ...[
            if (chips.isNotEmpty) const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: (_isActionInProgress || _actionDone)
                    ? null
                    : _joinEvent,
                style: FilledButton.styleFrom(
                  backgroundColor: typeColor,
                  disabledBackgroundColor:
                      _actionDone ? typeColor.withOpacity(0.6) : null,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isActionInProgress
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _actionDone
                            ? Icons.check_rounded
                            : Icons.group_add_rounded,
                        color: Colors.white,
                      ),
                label: Text(
                  _actionDone ? l10n.mapJoined : l10n.mapJoinEvent,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Image gallery ─────────────────────────────────────────────

  Widget _buildImageGallery(List<String> urls, Color typeColor) {
    if (urls.length == 1) {
      return GestureDetector(
        onLongPress: () => showFullScreenPhotoViewer(
          context: context,
          initialIndex: 0,
          count: 1,
          imageBuilder: (_, __) =>
              CachedNetworkImage(imageUrl: urls[0], fit: BoxFit.contain),
        ),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: CachedNetworkImage(
            key: ValueKey('img_0_${_imageRetryKeys[0] ?? 0}'),
            imageUrl: urls[0],
            fit: BoxFit.cover,
            placeholder: (_, __) => _placeholder(typeColor),
            errorWidget: (_, __, ___) => _retryWidget(typeColor, 0),
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: () => showFullScreenPhotoViewer(
        context: context,
        initialIndex: _currentImageIndex,
        count: urls.length,
        imageBuilder: (_, i) =>
            CachedNetworkImage(imageUrl: urls[i], fit: BoxFit.contain),
      ),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          children: [
            PageView.builder(
              controller: _imagePageController,
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _currentImageIndex = i),
              itemBuilder: (_, i) => CachedNetworkImage(
                key: ValueKey('img_${i}_${_imageRetryKeys[i] ?? 0}'),
                imageUrl: urls[i],
                fit: BoxFit.cover,
                placeholder: (_, __) => _placeholder(typeColor),
                errorWidget: (_, __, ___) => _retryWidget(typeColor, i),
              ),
            ),
            // Dot indicator
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(urls.length, (i) {
                  final active = i == _currentImageIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 12 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active
                          ? Colors.white
                          : Colors.white.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(Color color) => Container(
        color: color.withOpacity(0.12),
        child: Icon(Icons.image_outlined,
            color: color.withOpacity(0.4), size: 42),
      );

  Widget _retryWidget(Color color, int index) {
    final l10n = AppLocalizations.of(context)!;
    return GestureDetector(
      onTap: () => setState(
          () => _imageRetryKeys[index] = (_imageRetryKeys[index] ?? 0) + 1),
      child: Container(
        color: color.withOpacity(0.12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.refresh_rounded,
                color: color.withOpacity(0.6), size: 32),
            const SizedBox(height: 4),
            Text(l10n.mapTapToRetry,
                style:
                    TextStyle(fontSize: 12, color: color.withOpacity(0.6))),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  Small private helper widgets
// ─────────────────────────────────────────────────────────────

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _TypeBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color.withOpacity(0.9),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  final String label;
  final Color? bgColor;
  final Color? textColor;

  const _MetaBadge({
    required this.label,
    this.bgColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor ?? const Color(0xFFE8EEF5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: textColor ?? const Color(0xFF7A8EA4),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _InfoChip({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFF2E6DA4);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthorAvatar extends StatelessWidget {
  final String? url;
  final double size;

  const _AuthorAvatar({this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFD5DCE6),
      ),
      clipBehavior: Clip.hardEdge,
      child: (url?.isNotEmpty == true)
          ? Image(
              image: CachedNetworkImageProvider(ApiConstants.resolveMediaUrl(url!), maxWidth: 96, maxHeight: 96),
              fit: BoxFit.cover,
            )
          : const Icon(Icons.person_rounded, size: 20, color: Color(0xFF7A8EA4)),
    );
  }
}
