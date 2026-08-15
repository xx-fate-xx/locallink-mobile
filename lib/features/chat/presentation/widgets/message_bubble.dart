import 'dart:async';
import 'dart:convert';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as google;
import 'package:just_audio/just_audio.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/core/network/dio_client.dart';
import 'package:locallink/features/chat/domain/entities/message.dart';
import 'package:locallink/features/map/data/services/location_service.dart';
import 'package:locallink/features/map/utils/map_marker_generator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../l10n/app_localizations.dart';

class MessageBubble extends StatelessWidget {
  static const String _listingCardPrefix = '[[listing_card]]';

  final Message message;
  final bool isMine;
  final String? currentUserName;
  final String? peerName;
  final bool showInlineReviewComposer;
  final int inlineReviewRating;
  final String inlineReviewCommentText;
  final TextEditingController? inlineReviewCommentController;
  final bool isInlineReviewSubmitting;
  final bool isInlineReviewAllowed;
  final ValueChanged<int>? onInlineReviewRatingChanged;
  final VoidCallback? onInlineReviewSubmit;
  final bool groupedWithPrevious;
  final bool groupedWithNext;
  final VoidCallback? onReply;
  final ValueChanged<int>? onOpenJob;
  final void Function(String source, String listingId)? onOpenListing;
  final bool canReviewChatAccessInMessage;
  final bool isReviewingChatAccessInMessage;
  final String? fallbackInteractionIdFromConversation;
  final Set<String> resolvedInteractionIds;
  final Future<void> Function({
    required String action,
    required String source,
    required String interactionId,
    required String listingId,
    String? offeredPriceLabel,
    String? listingPriceLabel,
    String? listingTitle,
    String? listingImageUrl,
    int requestedQuantity,
    bool priceIsPerUnit,
  })?
  onReviewChatAccessFromMessage;
  final bool canReviewTermsProposalInMessage;
  final bool isReviewingTermsProposalInMessage;
  final Future<void> Function({required String action, required double newBudget, required int dealId, String? source, int? listingId})?
  onReviewTermsProposalFromMessage;

  const MessageBubble({
    Key? key,
    required this.message,
    required this.isMine,
    this.currentUserName,
    this.peerName,
    this.showInlineReviewComposer = false,
    this.inlineReviewRating = 0,
    this.inlineReviewCommentText = '',
    this.inlineReviewCommentController,
    this.isInlineReviewSubmitting = false,
    this.isInlineReviewAllowed = true,
    this.onInlineReviewRatingChanged,
    this.onInlineReviewSubmit,
    this.groupedWithPrevious = false,
    this.groupedWithNext = false,
    this.onReply,
    this.onOpenJob,
    this.onOpenListing,
    this.canReviewChatAccessInMessage = false,
    this.isReviewingChatAccessInMessage = false,
    this.fallbackInteractionIdFromConversation,
    this.resolvedInteractionIds = const <String>{},
    this.onReviewChatAccessFromMessage,
    this.canReviewTermsProposalInMessage = false,
    this.isReviewingTermsProposalInMessage = false,
    this.onReviewTermsProposalFromMessage,
  }) : super(key: key);

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }	IconData _statusIcon(MessageStatus status) {
		switch (status) {
			case MessageStatus.pending:
				return Icons.schedule_rounded;
			case MessageStatus.sent:
				return Icons.check;
			case MessageStatus.delivered:
			case MessageStatus.read:
				return Icons.done_all;
			case MessageStatus.failed:
				return Icons.error_outline_rounded;
		}
	}

  String _formatFileSize(int? bytes, BuildContext context) {
    final value = bytes ?? 0;
    if (value <= 0) {
      return AppLocalizations.of(context)!.chatUnknownSize;
    }
    if (value < 1024) {
      return '$value B';
    }
    if (value < 1024 * 1024) {
      return '${(value / 1024).toStringAsFixed(1)} KB';
    }
    return '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  _SystemHirePayload? _parseSystemHirePayload() {
    final raw = message.text.trim();
    if (raw.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      if ((decoded['kind']?.toString() ?? '') != 'job_hired') {
        return null;
      }

      return _SystemHirePayload(
        jobTitle: (decoded['job_title']?.toString() ?? '').trim(),
        jobId: int.tryParse((decoded['job_id'] ?? '').toString()),
        agreedBudget: _SystemHirePayload.parseDouble(decoded['agreed_budget']),
        jobCard: decoded['job_card'] is Map<String, dynamic>
            ? decoded['job_card'] as Map<String, dynamic>
            : null,
        contractorName:
            (decoded['contractor_name']?.toString() ??
                    (decoded['contractor'] is Map<String, dynamic>
                        ? ((decoded['contractor']
                                      as Map<String, dynamic>)['name']
                                  ?.toString() ??
                              '')
                        : ''))
                .trim(),
        contractorLatitude: _SystemHirePayload.parseDouble(
          decoded['contractor'] is Map<String, dynamic>
              ? (decoded['contractor'] as Map<String, dynamic>)['latitude']
              : decoded['contractor_latitude'],
        ),
        contractorLongitude: _SystemHirePayload.parseDouble(
          decoded['contractor'] is Map<String, dynamic>
              ? (decoded['contractor'] as Map<String, dynamic>)['longitude']
              : decoded['contractor_longitude'],
        ),
      );
    } catch (_) {
      return null;
    }
  }

  _SystemDealEventPayload? _parseSystemDealEventPayload() {
    final raw = message.text.trim();
    if (raw.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final kind = (decoded['kind']?.toString() ?? '').trim().toLowerCase();
      const dealEventKinds = {
        'job_deal_event',
        'market_deal_event',
        'service_deal_event',
        'product_deal_event', // backward compat: pre-normalisation messages
        'listing_interaction_event',
      };
      if (!dealEventKinds.contains(kind)) {
        return null;
      }

      final listingRaw = decoded['listing'];
      final listingMap = listingRaw is Map<String, dynamic>
          ? listingRaw
          : (listingRaw is Map ? Map<String, dynamic>.from(listingRaw) : null);

      return _SystemDealEventPayload(
        kind: kind,
        action: (decoded['action'] ?? '').toString(),
        source: (decoded['source'] ?? '').toString(),
        listingId: (decoded['listing_id'] ?? decoded['listingId'] ?? '').toString(),
        actorRole: (decoded['actor_role'] ?? '').toString(),
        comment: (decoded['comment'] ?? '').toString(),
        messageText: (decoded['message'] ?? '').toString(),
        interactionId: (decoded['interaction_id'] ??
                decoded['interactionId'] ??
                decoded['source_interaction_id'] ??
                '')
            .toString(),
        newBudget: _SystemHirePayload.parseDouble(decoded['new_budget']),
        rating: int.tryParse((decoded['rating'] ?? '').toString()),
        listingCard: listingMap == null
            ? null
            : _AttachedListingCard.fromJson(listingMap),
        offeredPriceLabel: () {
          final raw = (decoded['offered_price_label'] ?? '').toString().trim();
          return raw.isNotEmpty ? raw : null;
        }(),
        requestedQuantity: int.tryParse(
                (decoded['requested_quantity'] ?? '').toString()) ??
            1,
        priceIsPerUnit: decoded['price_is_per_unit'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  String _systemFallbackText(BuildContext context) {
    final raw = message.text.trim();
    if (raw.isEmpty) {
      return AppLocalizations.of(context)!.chatSystemMessage;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final messageText = (decoded['message'] ?? '').toString().trim();
        if (messageText.isNotEmpty) {
          return messageText;
        }
      }
    } catch (_) {}

    return raw;
  }

  String _systemTitleText(BuildContext context, _SystemHirePayload? payload) {
    final l10n = AppLocalizations.of(context)!;
    if (isMine) {
      return l10n.chatHireYouSelected;
    }
    return l10n.chatHireYouWereSelected;
  }

  _MessageBodyWithListing _extractListingCardFromBody(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n');
    if (!normalized.startsWith(_listingCardPrefix)) {
      return _MessageBodyWithListing(text: rawText, listingCard: null);
    }

    final newLineIndex = normalized.indexOf('\n');
    final payloadRaw = newLineIndex == -1
        ? normalized.substring(_listingCardPrefix.length).trim()
        : normalized
              .substring(_listingCardPrefix.length, newLineIndex)
              .trim();
    final body = newLineIndex == -1
        ? ''
        : normalized.substring(newLineIndex + 1).trimRight();

    if (payloadRaw.isEmpty) {
      return _MessageBodyWithListing(text: body, listingCard: null);
    }

    try {
      final decoded = jsonDecode(payloadRaw);
      if (decoded is! Map<String, dynamic>) {
        return _MessageBodyWithListing(text: body, listingCard: null);
      }

      if ((decoded['kind']?.toString() ?? '') != 'listing_card') {
        return _MessageBodyWithListing(text: body, listingCard: null);
      }

      return _MessageBodyWithListing(
        text: body,
        listingCard: _AttachedListingCard.fromJson(decoded),
      );
    } catch (_) {
      return _MessageBodyWithListing(text: body, listingCard: null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (message.type == MessageType.system) {
      final hirePayload = _parseSystemHirePayload();
      final dealEventPayload = _parseSystemDealEventPayload();
      final titleText = hirePayload != null
          ? _systemTitleText(context, hirePayload)
          : dealEventPayload?.titleText(context) ?? _systemFallbackText(context);
      final isHighlightedDealEvent =
          dealEventPayload?.isHighlightedDealEvent ?? false;
      final interactionSource = dealEventPayload?.resolvedSource;
      final interactionId = dealEventPayload?.resolvedInteractionId(
        fallbackInteractionIdFromConversation,
      );
      final interactionListingId = dealEventPayload?.resolvedListingId;
      // Resolved IDs are scoped as 'source::interactionId' to prevent
      // cross-table collisions (job/market/service each have independent
      // auto-increment IDs, so service interaction #1 ≠ market interaction #1).
      final scopedKey = (interactionSource != null && interactionSource.isNotEmpty &&
              interactionId != null && interactionId.isNotEmpty)
          ? '$interactionSource::$interactionId'
          : (interactionId != null && interactionId.isNotEmpty ? interactionId : null);
      final isInteractionAlreadyResolved =
          scopedKey != null && resolvedInteractionIds.contains(scopedKey);
      if (dealEventPayload?.isOfferOrDealAction == true) {
        debugPrint('🔍 [bubble] msg=${message.id} '
            'action=${dealEventPayload?.action} '
            'interaction_id=$interactionId '
            'source=$interactionSource '
            'scopedKey=$scopedKey '
            'listing_id=$interactionListingId '
            'resolved=$isInteractionAlreadyResolved '
            'resolvedSet=$resolvedInteractionIds');
      }

      final decoration = isHighlightedDealEvent
          ? BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE6F1FB), Color(0xFFD8E8F7)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFAEC6DE), width: 1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x206D86A0),
                  offset: Offset(0, 3),
                  blurRadius: 10,
                ),
              ],
            )
          : BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF7F9FC), Color(0xFFEEF3F9)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD6E0EA)),
            );

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Align(
          alignment: Alignment.center,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            decoration: decoration,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isHighlightedDealEvent
                          ? const Color(0x1F2E6DA4)
                          : const Color(0xFFE6EDF5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'System',
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 12,
                        color: const Color(0xFF5E748C),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (isHighlightedDealEvent &&
                      !(dealEventPayload?.isReviewEvent ?? false)) ...[
                    Icon(
                      dealEventPayload?.icon ?? Icons.info_outline_rounded,
                      size: 19,
                      color: const Color(0xFF2E6DA4),
                    ),
                    const SizedBox(height: 5),
                  ],
                  Text(
                    titleText,
                    textAlign: TextAlign.center,
                    style: AdaptiveFonts.imFellDwPicaLike(
                      fontSize: 17,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                      height: 1.2,
                    ),
                  ),
                  if (dealEventPayload?.subtitle(context)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 6),
                    Text(
                      dealEventPayload!.subtitle(context)!,
                      textAlign: TextAlign.center,
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 14,
                        color: const Color(0xFF5E748C),
                        fontWeight: FontWeight.w400,
                        height: 1.2,
                      ),
                    ),
                  ],
                  if (dealEventPayload?.listingCard != null) ...[
                    const SizedBox(height: 10),
                    _AttachedListingCardView(
                      card: dealEventPayload!.listingCard!,
                      onOpenListing: onOpenListing,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    _formatTime(message.sentAt),
                    style: AdaptiveFonts.imFellDwPicaLike(
                      fontSize: 12,
                      color: const Color(0xFF7A8EA4),
                    ),
                  ),
                  if (dealEventPayload?.offeredPriceLabel != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3CD),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFE6C34A),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.local_offer_outlined,
                            size: 14,
                            color: Color(0xFFB8860B),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppLocalizations.of(context)!.chatOfferedPriceLabel(
                              dealEventPayload!.offeredPriceLabel!,
                            ),
                            style: AdaptiveFonts.imFellDwPicaLike(
                              fontSize: 14,
                              color: const Color(0xFF7A5C00),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (canReviewChatAccessInMessage &&
                      !isMine &&
                      dealEventPayload?.isOfferOrDealAction == true &&
                      !isInteractionAlreadyResolved &&
                      interactionSource != null &&
                      interactionSource.isNotEmpty &&
                      onReviewChatAccessFromMessage != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isReviewingChatAccessInMessage ||
                              ((interactionId == null || interactionId.isEmpty) &&
                                (interactionListingId == null ||
                                  interactionListingId.isEmpty))
                                ? null
                                : () {
                                    final review =
                                        onReviewChatAccessFromMessage;
                                    if (review == null) {
                                      return;
                                    }
                                    unawaited(
                                      review(
                                        action: 'reject',
                                        source: interactionSource,
                                        interactionId: interactionId ?? '',
                                        listingId: interactionListingId ?? '',
                                        offeredPriceLabel: dealEventPayload?.offeredPriceLabel,
                                        listingPriceLabel: dealEventPayload?.listingCard?.priceLabel,
                                        listingTitle: dealEventPayload?.listingCard?.title,
                                        listingImageUrl: dealEventPayload?.listingCard?.imageUrl,
                                        requestedQuantity: dealEventPayload?.requestedQuantity ?? 1,
                                        priceIsPerUnit: dealEventPayload?.priceIsPerUnit ?? false,
                                      ),
                                    );
                                  },
                            child: Text(AppLocalizations.of(context)!.chatDeclineButton),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: isReviewingChatAccessInMessage ||
                                ((interactionId == null || interactionId.isEmpty) &&
                                  (interactionListingId == null ||
                                    interactionListingId.isEmpty))
                                ? null
                                : () {
                                    final review =
                                        onReviewChatAccessFromMessage;
                                    if (review == null) {
                                      return;
                                    }
                                    unawaited(
                                      review(
                                        action: 'accept',
                                        source: interactionSource,
                                        interactionId: interactionId ?? '',
                                        listingId: interactionListingId ?? '',
                                        offeredPriceLabel: dealEventPayload?.offeredPriceLabel,
                                        listingPriceLabel: dealEventPayload?.listingCard?.priceLabel,
                                        listingTitle: dealEventPayload?.listingCard?.title,
                                        listingImageUrl: dealEventPayload?.listingCard?.imageUrl,
                                        requestedQuantity: dealEventPayload?.requestedQuantity ?? 1,
                                        priceIsPerUnit: dealEventPayload?.priceIsPerUnit ?? false,
                                      ),
                                    );
                                  },
                            child: Text(AppLocalizations.of(context)!.chatAcceptButton),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (showInlineReviewComposer &&
                      dealEventPayload?.isReviewPrompt == true) ...[
                    const SizedBox(height: 10),
                    _InlineReviewComposer(
                      rating: inlineReviewRating,
                      commentText: inlineReviewCommentText,
                      commentController: inlineReviewCommentController,
                      isSubmitting: isInlineReviewSubmitting,
                      isReviewAllowed: isInlineReviewAllowed,
                      onRatingChanged: onInlineReviewRatingChanged,
                      onSubmit: onInlineReviewSubmit,
                    ),
                  ],
                  if (canReviewTermsProposalInMessage &&
                      !isMine &&
                      dealEventPayload?.isTermsProposal == true &&
                      onReviewTermsProposalFromMessage != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isReviewingTermsProposalInMessage
                                ? null
                                : () {
                                    final review = onReviewTermsProposalFromMessage;
                                    final budget = dealEventPayload?.newBudget;
                                    if (review == null || budget == null) return;
                                    try {
                                      final decoded = jsonDecode(message.text.trim()) as Map<String, dynamic>;
                                      final dealId = int.tryParse((decoded['deal_id'] ?? '').toString()) ?? 0;
                                      final source = (decoded['source'] ?? '').toString().trim();
                                      final listingId = int.tryParse((decoded['job_id'] ?? '').toString());
                                      unawaited(review(action: 'reject', newBudget: budget, dealId: dealId, source: source.isEmpty ? null : source, listingId: listingId));
                                    } catch (_) {}
                                  },
                            child: Text(AppLocalizations.of(context)!.chatDealTermsRejectButton),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: isReviewingTermsProposalInMessage
                                ? null
                                : () {
                                    final review = onReviewTermsProposalFromMessage;
                                    final budget = dealEventPayload?.newBudget;
                                    if (review == null || budget == null) return;
                                    try {
                                      final decoded = jsonDecode(message.text.trim()) as Map<String, dynamic>;
                                      final dealId = int.tryParse((decoded['deal_id'] ?? '').toString()) ?? 0;
                                      final source = (decoded['source'] ?? '').toString().trim();
                                      final listingId = int.tryParse((decoded['job_id'] ?? '').toString());
                                      unawaited(review(action: 'accept', newBudget: budget, dealId: dealId, source: source.isEmpty ? null : source, listingId: listingId));
                                    } catch (_) {}
                                  },
                            child: Text(AppLocalizations.of(context)!.chatDealTermsAcceptButton),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (hirePayload != null) ...[
                    const SizedBox(height: 10),
                    _SystemHireCompactCard(
                      payload: hirePayload,
                      onOpenJob: onOpenJob,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final bubbleGradient = isMine
      ? const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2E6DA4), Color(0xFF467FB3)],
        )
      : const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAF0F6), Color(0xFFF5F8FD)],
        );
    final textColor = isMine ? Colors.white : const Color(0xFF1E3552);
    final bubbleBorderColor = isMine
      ? const Color(0xFF235A8A).withValues(alpha: 0.65)
      : const Color(0xFFD6E0EA);
    final timeColor = isMine
      ? Colors.white.withValues(alpha: 0.84)
      : const Color(0xFF6B7F93);
    final parsedBody = _extractListingCardFromBody(message.text);
    final renderedText = parsedBody.text.trimRight();
    final hasListingCard = parsedBody.listingCard != null;
    final hasRenderedText = renderedText.trim().isNotEmpty;
    final mediaUrl = ApiConstants.resolveMediaUrl((message.mediaUrl ?? '').trim());
    final isMediaMessage = message.type == MessageType.image ||
      message.type == MessageType.file ||
      message.type == MessageType.video ||
      message.type == MessageType.audio;

    return GestureDetector(
      onLongPress: onReply,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isMine ? 74 : 10,
          groupedWithPrevious ? 2 : 6,
          isMine ? 10 : 74,
          groupedWithNext ? 2 : 6,
        ),
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            decoration: BoxDecoration(
              gradient: bubbleGradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: bubbleBorderColor,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isMine
                          ? const Color(0xFF1E4F79)
                          : const Color(0xFFA8B7C7))
                      .withValues(alpha: 0.18),
                  offset: const Offset(0, 3),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isMediaMessage && mediaUrl.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Builder(
                      builder: (context) {
                        if (message.type == MessageType.image) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: AspectRatio(
                              aspectRatio: 1.55,
                              child: _RetryableImage(imageUrl: mediaUrl),
                            ),
                          );
                        }

                        if (message.type == MessageType.audio) {
                          return _AudioMessagePlayer(
                            audioUrl: mediaUrl,
                            durationSeconds: message.durationSeconds,
                            isMine: isMine,
                          );
                        }

                        final icon = message.type == MessageType.video
                            ? Icons.video_library_outlined
                            : Icons.insert_drive_file_outlined;
                        final l10n = AppLocalizations.of(context)!;
                        final title = (message.fileName ?? '').trim().isEmpty
                            ? (message.type == MessageType.video
                                  ? l10n.chatVideoAttachment
                                  : l10n.chatFileAttachment)
                            : message.fileName!.trim();

                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              final uri = Uri.tryParse(mediaUrl);
                              if (uri == null) {
                                return;
                              }
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            },
                            child: Ink(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isMine
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : const Color(0xFFFFFFFF),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isMine
                                      ? Colors.white.withValues(alpha: 0.24)
                                      : const Color(0xFFD6E0EA),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    icon,
                                    color: isMine
                                        ? Colors.white
                                        : const Color(0xFF2E6DA4),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.sourceSerif4(
                                            fontSize: 14,
                                            color: isMine
                                                ? Colors.white
                                                : const Color(0xFF1E3552),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          _formatFileSize(message.fileSizeBytes, context),
                                          style: AdaptiveFonts.imFellDwPicaLike(
                                            fontSize: 12,
                                            color: isMine
                                                ? Colors.white.withValues(alpha: 0.78)
                                                : const Color(0xFF6B7F93),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.open_in_new_rounded,
                                    size: 16,
                                    color: isMine
                                        ? Colors.white.withValues(alpha: 0.9)
                                        : const Color(0xFF5E748C),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                if (hasListingCard)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _AttachedListingCardView(
                      card: parsedBody.listingCard!,
                      onOpenListing: onOpenListing,
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    hasListingCard ? 6 : 8,
                    12,
                    8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasRenderedText)
                        Text(
                          renderedText,
                          style: GoogleFonts.sourceSerif4(
                            fontSize: 17,
                            color: textColor,
                            height: 1.25,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatTime(message.sentAt),
                              style: AdaptiveFonts.imFellDwPicaLike(
                                fontSize: 12,
                                color: timeColor,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            if (isMine) ...[
                              const SizedBox(width: 4),
                              Icon(
                                _statusIcon(message.status),
                                size: 13,							color: message.status == MessageStatus.read
									? const Color(0xFFB9E1FF)
									: message.status == MessageStatus.failed
									? const Color(0xFFFF5252)
									: message.status == MessageStatus.pending
									? const Color(0xFFFFE19A)
									: Colors.white.withValues(alpha: 0.62),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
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

class _AudioMessagePlayer extends StatefulWidget {
  final String audioUrl;
  final int? durationSeconds;
  final bool isMine;

  const _AudioMessagePlayer({
    required this.audioUrl,
    required this.durationSeconds,
    required this.isMine,
  });

  @override
  State<_AudioMessagePlayer> createState() => _AudioMessagePlayerState();
}

class _AudioMessagePlayerState extends State<_AudioMessagePlayer> {
  static const Duration _replayThreshold = Duration(milliseconds: 250);

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<PlayerException>? _errorSubscription;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _isPlaying = false;
  bool _hasError = false;
  bool _isPrepared = false;
  bool _isPreparing = false;

  @override
  void initState() {
    super.initState();
    _duration = widget.durationSeconds == null
        ? null
        : Duration(seconds: widget.durationSeconds!);
  }

  @override
  void didUpdateWidget(covariant _AudioMessagePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioUrl != widget.audioUrl) {
      _resetStateForNewSource();
      unawaited(_disposePlayer());
    } else if (oldWidget.durationSeconds != widget.durationSeconds) {
      _duration = widget.durationSeconds == null
          ? null
          : Duration(seconds: widget.durationSeconds!);
    }
  }

  void _resetStateForNewSource() {
    _position = Duration.zero;
    _duration = widget.durationSeconds == null
        ? null
        : Duration(seconds: widget.durationSeconds!);
    _isPlaying = false;
    _hasError = false;
    _isPrepared = false;
    _isPreparing = false;
  }

  Future<void> _ensurePlayer() async {
    if (_player != null) {
      return;
    }

    final player = AudioPlayer();
    _player = player;

    _stateSubscription = player.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        final isCompleted = state.processingState == ProcessingState.completed;
        _isPlaying = isCompleted ? false : state.playing;
        if (state.processingState == ProcessingState.completed) {
          final total = _duration;
          if (total != null) {
            _position = total;
          }
        }
      });
    });

    _positionSubscription = player.positionStream.listen((position) {
      if (!mounted) return;
      setState(() {
        _position = position;
      });
    });

    _errorSubscription = player.errorStream.listen((error) {
      debugPrint('Audio playback error: ${error.code} ${error.message}');
      if (!mounted) {
        return;
      }
      setState(() {
        _hasError = true;
      });
    });
  }

  Future<void> _prepareIfNeeded() async {
    if (_isPrepared || _isPreparing) {
      return;
    }

    _isPreparing = true;
    try {
      await _ensurePlayer();
      final parsed = await _setPlayerSource(widget.audioUrl);
      if (!mounted) return;
      setState(() {
        _position = Duration.zero;
        // Prefer actual parsed duration; fall back to server-provided hint when
        // the player reports zero (can happen for very short or empty files).
        _duration = (parsed != null && parsed > Duration.zero) ? parsed : (_duration ?? parsed);
        _hasError = false;
        _isPrepared = true;
      });
    } catch (error) {
      debugPrint('Audio prepare failed for ${widget.audioUrl}: $error');
      if (!mounted) {
        return;
      }
      setState(() {
        _hasError = true;
      });
    } finally {
      _isPreparing = false;
    }
  }

  Future<Duration?> _setPlayerSource(String source) async {
    final uri = Uri.tryParse(source);
    final isRemote = uri != null &&
        (uri.scheme.toLowerCase() == 'http' ||
            uri.scheme.toLowerCase() == 'https');

    final player = _player;
    if (player == null) {
      throw StateError('Audio player is not initialized');
    }

    if (!isRemote) {
      return player.setFilePath(source);
    }

    final cached = await DefaultCacheManager().getFileFromCache(source);
    if (cached != null) {
      return player.setFilePath(cached.file.path);
    }

    final parsed = await player.setUrl(source);
    unawaited(DefaultCacheManager().downloadFile(source));
    return parsed;
  }

  Future<void> _disposePlayer() async {
    _stateSubscription?.cancel();
    _stateSubscription = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _errorSubscription?.cancel();
    _errorSubscription = null;

    final player = _player;
    _player = null;
    if (player != null) {
      await player.dispose();
    }
  }

  @override
  void dispose() {
    unawaited(_disposePlayer());
    super.dispose();
  }

  String _durationText(Duration value) {
    final mm = value.inMinutes.toString().padLeft(2, '0');
    final ss = (value.inSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final total = _duration ?? Duration.zero;
    final current = _position > total && total > Duration.zero
        ? total
        : _position;
    final progress = total.inMilliseconds <= 0
        ? 0.0
        : current.inMilliseconds / total.inMilliseconds;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: widget.isMine
            ? Colors.white.withValues(alpha: 0.14)
            : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.isMine
              ? Colors.white.withValues(alpha: 0.24)
              : const Color(0xFFD6E0EA),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _hasError
                ? null
                : () async {
              await _prepareIfNeeded();
              if (_hasError) {
                return;
              }

              final player = _player;
              if (player == null) {
                return;
              }

              if (_isPlaying) {
                await player.pause();
              } else {
                final total = _duration;
                if (total != null && _position >= total - _replayThreshold) {
                  await player.seek(Duration.zero);
                  if (!mounted) {
                    return;
                  }
                  setState(() {
                    _position = Duration.zero;
                  });
                }
                await player.play();
              }
            },
            icon: Icon(
              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: widget.isMine ? Colors.white : const Color(0xFF2E6DA4),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 4,
                    color: widget.isMine
                        ? Colors.white
                        : const Color(0xFF2E6DA4),
                    backgroundColor: widget.isMine
                        ? Colors.white.withValues(alpha: 0.24)
                        : const Color(0xFFD7E3EF),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _hasError
                      ? AppLocalizations.of(context)!.chatAudioUnavailable
                      : '${_durationText(current)} / ${_durationText(total)}',
                  style: AdaptiveFonts.spaceMonoLike(
                    fontSize: 11,
                    color: widget.isMine
                        ? Colors.white.withValues(alpha: 0.88)
                        : const Color(0xFF5E748C),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBodyWithListing {
  final String text;
  final _AttachedListingCard? listingCard;

  const _MessageBodyWithListing({required this.text, required this.listingCard});
}

class _AttachedListingCard {
  final String source;
  final String listingId;
  final String title;
  final String? priceLabel;
  final String? location;
  final String? aiBadge;
  final String? imageUrl;

  const _AttachedListingCard({
    required this.source,
    required this.listingId,
    required this.title,
    required this.priceLabel,
    required this.location,
    required this.aiBadge,
    required this.imageUrl,
  });

  factory _AttachedListingCard.fromJson(Map<String, dynamic> json) {
    return _AttachedListingCard(
      source: (json['source']?.toString() ?? '').trim(),
      listingId: (json['listing_id']?.toString() ?? '').trim(),
      title: (json['title']?.toString() ?? '').trim(),
      priceLabel: (json['price_label']?.toString() ?? '').trim(),
      location: (json['location']?.toString() ?? '').trim(),
      aiBadge: _resolveBadgeLabel(json),
      imageUrl: (json['image_url']?.toString() ?? '').trim(),
    );
  }

  static String? _resolveBadgeLabel(Map<String, dynamic> json) {
    final candidates = <String?>[
      json['ai_badge']?.toString(),
      json['aiBadge']?.toString(),
      json['ai_badge_label']?.toString(),
      json['aiBadgeLabel']?.toString(),
      json['badge']?.toString(),
      json['category_name']?.toString(),
      json['categoryName']?.toString(),
    ];

    for (final candidate in candidates) {
      final normalized = _shortBadgeLabel(candidate);
      if (normalized != null) {
        return normalized;
      }
    }

    return null;
  }

  static String? _shortBadgeLabel(String? raw) {
    final normalized = (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) {
      return null;
    }

    final chunks = normalized
        .split(RegExp(r'\s*(?:>|&|/|\||•|,)\s*'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);

    final value = chunks.isEmpty ? normalized : chunks.first;
    if (value.length <= 18) {
      return value;
    }

    return '${value.substring(0, 17).trimRight()}…';
  }

  String sourceLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    switch (source.toLowerCase()) {
      case 'job':
        return l10n.chatListingTypeJob;
      case 'product':
        return l10n.chatListingTypeProduct;
      case 'service':
        return l10n.chatListingTypeService;
      default:
        return l10n.chatListingTypeDefault;
    }
  }

  String subtitle(BuildContext context) {
    final parts = <String>[];
    final price = (priceLabel ?? '').trim();
    final place = (location ?? '').trim();
    if (price.isNotEmpty) {
      parts.add(price);
    }
    if (place.isNotEmpty) {
      parts.add(place);
    }
    if (parts.isEmpty) {
      return sourceLabel(context);
    }
    return parts.join(' • ');
  }
}

class _AttachedListingCardView extends StatefulWidget {
  final _AttachedListingCard card;
  final void Function(String source, String listingId)? onOpenListing;

  const _AttachedListingCardView({required this.card, this.onOpenListing});

  @override
  State<_AttachedListingCardView> createState() =>
      _AttachedListingCardViewState();
}

class _AttachedListingCardViewState extends State<_AttachedListingCardView> {
  static final Map<String, String?> _badgeCache = <String, String?>{};

  Future<String?>? _badgeFuture;

  @override
  void initState() {
    super.initState();
    _badgeFuture = _resolveBadge();
  }

  @override
  void didUpdateWidget(covariant _AttachedListingCardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.source != widget.card.source ||
        oldWidget.card.listingId != widget.card.listingId ||
        oldWidget.card.aiBadge != widget.card.aiBadge) {
      _badgeFuture = _resolveBadge();
    }
  }

  Future<String?> _resolveBadge() async {
    final fromPayload = _shortBadgeLabel(widget.card.aiBadge);
    if (fromPayload != null) {
      return fromPayload;
    }

    final cacheKey =
        '${widget.card.source.trim().toLowerCase()}:${widget.card.listingId.trim()}';
    if (_badgeCache.containsKey(cacheKey)) {
      return _badgeCache[cacheKey];
    }

    final fallback = _fetchBadgeFromApi();
    final resolved = await fallback;
    _badgeCache[cacheKey] = resolved;
    return resolved;
  }

  Future<String?> _fetchBadgeFromApi() async {
    final listingId = widget.card.listingId.trim();
    if (listingId.isEmpty) {
      return null;
    }

    String endpoint;
    switch (widget.card.source.trim().toLowerCase()) {
      case 'job':
        endpoint = ApiConstants.jobDetails.replaceAll('{id}', listingId);
        break;
      case 'product':
        endpoint = ApiConstants.productDetails.replaceAll('{id}', listingId);
        break;
      case 'service':
        endpoint = ApiConstants.serviceDetails.replaceAll('{id}', listingId);
        break;
      default:
        return null;
    }

    try {
      final response = await getIt<DioClient>().dio.get(endpoint);
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return null;
      }

      final candidates = <String?>[
        data['ai_badge']?.toString(),
        data['aiBadge']?.toString(),
        data['ai_badge_label']?.toString(),
        data['aiBadgeLabel']?.toString(),
        data['badge']?.toString(),
        data['category_name']?.toString(),
        data['categoryName']?.toString(),
      ];

      for (final candidate in candidates) {
        final normalized = _shortBadgeLabel(candidate);
        if (normalized != null) {
          return normalized;
        }
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  String? _shortBadgeLabel(String? raw) {
    final normalized = (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) {
      return null;
    }

    final chunks = normalized
        .split(RegExp(r'\s*(?:>|&|/|\||•|,)\s*'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);

    final value = chunks.isEmpty ? normalized : chunks.first;
    if (value.length <= 18) {
      return value;
    }

    return '${value.substring(0, 17).trimRight()}…';
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final theme = Theme.of(context);
    final accentColor = _accentColor(theme);
    final cardTitle = card.title.isEmpty ? card.sourceLabel(context) : card.title;
    final hasImage = (card.imageUrl ?? '').trim().isNotEmpty;
    final price = (card.priceLabel ?? '').trim();
    final location = (card.location ?? '').trim();

    return FutureBuilder<String?>(
      future: _badgeFuture,
      builder: (context, snapshot) {
        final aiBadgeLabel = (snapshot.data ?? '').trim();

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: widget.onOpenListing == null || card.listingId.isEmpty
                ? null
                : () => widget.onOpenListing!(card.source, card.listingId),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    theme.colorScheme.surface,
                    theme.colorScheme.surfaceContainerLowest,
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.08),
                    offset: const Offset(0, 5),
                    blurRadius: 14,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                    child: AspectRatio(
                      aspectRatio: 1.95,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          hasImage
                              ? CachedNetworkImage(
                                  imageUrl: ApiConstants.resolveMediaUrl(card.imageUrl!.trim()),
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      _cardImagePlaceholder(),
                                  placeholder: (_, __) =>
                                      _cardImagePlaceholder(),
                                )
                              : _cardImagePlaceholder(),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  const Color(
                                    0xFF101722,
                                  ).withValues(alpha: 0.62),
                                ],
                                stops: const [0.45, 1],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            left: 10,
                            child: _PillTag(
                              icon: _sourceIcon(),
                              text: card.sourceLabel(context),
                              background: const Color(
                                0xFF0E1824,
                              ).withValues(alpha: 0.55),
                              foreground: Colors.white,
                            ),
                          ),
                          if (price.isNotEmpty)
                            Positioned(
                              bottom: 10,
                              left: 10,
                              child: _PillTag(
                                icon: Icons.sell_outlined,
                                text: price,
                                background: accentColor.withValues(alpha: 0.88),
                                foreground: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (aiBadgeLabel.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      aiBadgeLabel,
                                      style: AdaptiveFonts.imFellDwPicaLike(
                                        color: accentColor,
                                        fontWeight: FontWeight.w400,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const Spacer(),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.arrow_outward_rounded,
                                size: 15,
                                color: accentColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          cardTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AdaptiveFonts.imFellDwPicaLike(
                            fontSize: 17,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF1E3552),
                            height: 1.15,
                          ),
                        ),
                        if (location.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 15,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AdaptiveFonts.imFellDwPicaLike(
                                    color: const Color(0xFF5E748C),
                                    fontWeight: FontWeight.w400,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Color _accentColor(ThemeData theme) {
    switch (widget.card.source.toLowerCase()) {
      case 'job':
        return const Color(0xFF2A6A9A);
      case 'product':
        return const Color(0xFF2F7A64);
      case 'service':
        return const Color(0xFF7A5A2F);
      default:
        return theme.colorScheme.primary;
    }
  }

  IconData _sourceIcon() {
    switch (widget.card.source.toLowerCase()) {
      case 'job':
        return Icons.work_outline_rounded;
      case 'product':
        return Icons.inventory_2_outlined;
      case 'service':
        return Icons.design_services_outlined;
      default:
        return Icons.article_outlined;
    }
  }

  Widget _cardImagePlaceholder() {
    const background = Color(0xFFE7ECF2);
    const foreground = Color(0xFF6D7987);

    return Container(
      color: background,
      alignment: Alignment.center,
      child: const Icon(
        Icons.photo_outlined,
        size: 28,
        color: foreground,
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  const _PillTag({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });

  bool _hasDigits(String value) {
    return RegExp(r'\d').hasMatch(value);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 4),
          Text(
            text,
            style: _hasDigits(text)
                ? AdaptiveFonts.spaceMonoLike(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    letterSpacing: 0.1,
                  )
                : AdaptiveFonts.imFellDwPicaLike(
                    color: foreground,
                    fontWeight: FontWeight.w400,
                    fontSize: 12,
                    letterSpacing: 0.1,
                  ),
          ),
        ],
      ),
    );
  }
}

class _SystemHirePayload {
  final String jobTitle;
  final int? jobId;
  final double? agreedBudget;
  final Map<String, dynamic>? jobCard;
  final String contractorName;
  final double? contractorLatitude;
  final double? contractorLongitude;

  const _SystemHirePayload({
    required this.jobTitle,
    required this.jobId,
    required this.agreedBudget,
    required this.jobCard,
    required this.contractorName,
    required this.contractorLatitude,
    required this.contractorLongitude,
  });

  static double? parseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse('${value ?? ''}');
  }

  String get compactJobTitle {
    final fromCard = (jobCard?['title']?.toString() ?? '').trim();
    if (fromCard.isNotEmpty) {
      return fromCard;
    }
    if (jobTitle.trim().isNotEmpty) {
      return jobTitle.trim();
    }
    return '';
  }

  String get compactLocation {
    var value = (jobCard?['location']?.toString() ?? '').trim();
    if (value.isEmpty) {
      return '';
    }

    value = value
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(
          RegExp(
            r'^\s*[A-Z0-9]{4,10}\+[A-Z0-9]{2,4}\s*,?\s*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    if (value.isEmpty) {
      return '';
    }

    final segments = value
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) {
      return value;
    }

    final cleaned = <String>[];
    for (final segment in segments) {
      if (_isNoiseLocationToken(segment)) {
        continue;
      }
      if (!cleaned.contains(segment)) {
        cleaned.add(segment);
      }
      if (cleaned.length == 2) {
        break;
      }
    }

    if (cleaned.isEmpty) {
      return '';
    }
    return cleaned.join(', ');
  }

  bool _isNoiseLocationToken(String token) {
    final value = token.trim();
    if (value.isEmpty) return true;
    if (RegExp(
      r'^[A-Z0-9]{4,10}\+[A-Z0-9]{2,4}$',
      caseSensitive: false,
    ).hasMatch(value)) {
      return true;
    }
    if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(value)) {
      return true;
    }
    return false;
  }

  String get compactBudget {
    final budget =
        agreedBudget ??
        parseDouble(jobCard?['agreed_budget']) ??
        parseDouble(jobCard?['budget']) ??
        0;
    final currency = (jobCard?['currency']?.toString() ?? 'UZS').trim();
    if (budget <= 0) {
      return '';
    }
    final formatted = budget % 1 == 0
        ? budget.toStringAsFixed(0)
        : budget.toStringAsFixed(2);
    return '$formatted $currency';
  }

  double? get jobLatitude => parseDouble(jobCard?['latitude']);
  double? get jobLongitude => parseDouble(jobCard?['longitude']);

  int? get resolvedJobId {
    if (jobId != null) {
      return jobId;
    }

    return int.tryParse((jobCard?['id'] ?? '').toString());
  }
}

class _SystemDealEventPayload {
  final String kind;
  final String action;
  final String source;
  final String listingId;
  final String actorRole;
  final String comment;
  final String messageText;
  final String interactionId;
  final double? newBudget;
  final int? rating;
  final _AttachedListingCard? listingCard;
  final String? offeredPriceLabel;
  final int requestedQuantity;
  final bool priceIsPerUnit;

  const _SystemDealEventPayload({
    required this.kind,
    required this.action,
    required this.source,
    required this.listingId,
    required this.actorRole,
    required this.comment,
    required this.messageText,
    required this.interactionId,
    required this.newBudget,
    required this.rating,
    required this.listingCard,
    required this.offeredPriceLabel,
    this.requestedQuantity = 1,
    this.priceIsPerUnit = false,
  });

  String? get resolvedSource {
    final normalized = source.trim().toLowerCase();
    if (normalized.isNotEmpty) {
      return normalized;
    }

    final listingSource = listingCard?.source.trim().toLowerCase() ?? '';
    if (listingSource.isNotEmpty) {
      return listingSource;
    }

    return null;
  }

  String? resolvedInteractionId(String? fallbackFromConversation) {
    final normalized = interactionId.trim();
    if (normalized.isNotEmpty) {
      return normalized;
    }

    final fallback = (fallbackFromConversation ?? '').trim();
    if (fallback.isNotEmpty) {
      return fallback;
    }

    return null;
  }

  String? get resolvedListingId {
    final normalized = listingId.trim();
    if (normalized.isNotEmpty) {
      return normalized;
    }

    final cardListingId = listingCard?.listingId.trim() ?? '';
    if (cardListingId.isNotEmpty) {
      return cardListingId;
    }

    return null;
  }

  String _actorLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return switch (actorRole.trim().toLowerCase()) {
      'customer' => l10n.chatRoleCustomer,
      'contractor' => l10n.chatRoleContractor,
      _ => l10n.chatRoleDealParticipant,
    };
  }

  String titleText(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (kind == 'listing_interaction_event') {
      final trimmed = messageText.trim();
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
      return l10n.chatInteractionUpdate;
    }

    final actor = _actorLabel(context);
    final normalized = action.trim().toLowerCase();
    return switch (normalized) {
      'completion_confirmed' => l10n.chatDealConfirmedCompletion(actor),
      'completed' => '$actor ${l10n.chatDealCompletedOrder}',
      'candidate_cancelled' => '$actor ${l10n.chatDealCancelledSelection}',
      'conflict_opened' => '$actor ${l10n.chatDealOpenedConflict}',
      'terms_updated' => '$actor ${l10n.chatDealUpdatedTerms}',
      'terms_proposed' => '$actor ${l10n.chatDealProposedTerms}',
      'terms_accepted' => '$actor ${l10n.chatDealAcceptedTerms}',
      'terms_rejected' => '$actor ${l10n.chatDealRejectedTerms}',
      'review_left' => '$actor ${l10n.chatDealLeftReview}',
      'review_prompt' => l10n.chatRateTheDeal,
      _ => '$actor ${l10n.chatDealUpdatedStatus}',
    };
  }

  bool get isReviewPrompt => action.trim().toLowerCase() == 'review_prompt';

  bool get isTermsProposal => action.trim().toLowerCase() == 'terms_proposed';

  bool get isOfferOrDealAction {
    final normalized = action.trim().toLowerCase();
    return normalized == 'proposal' ||
        normalized == 'offer' ||
        normalized == 'response' ||
        normalized == 'request';
  }

  bool get isReviewEvent {
    final normalized = action.trim().toLowerCase();
    return normalized == 'review_prompt' || normalized == 'review_left';
  }

  bool get isHighlightedDealEvent {
    final normalized = action.trim().toLowerCase();
    return normalized == 'completion_confirmed' ||
        normalized == 'completed' ||
        normalized == 'review_prompt' ||
        normalized == 'review_left';
  }

  IconData get icon {
    final normalized = action.trim().toLowerCase();
    return switch (normalized) {
      'completion_confirmed' => Icons.task_alt_rounded,
      'completed' => Icons.check_circle_outline_rounded,
      'review_prompt' => Icons.star_border_rounded,
      'review_left' => Icons.rate_review_outlined,
      _ => Icons.info_outline_rounded,
    };
  }

  String? subtitle(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final chunks = <String>[];
    if (rating != null && rating! >= 1 && rating! <= 5) {
      final stars = '★' * rating! + '☆' * (5 - rating!);
      chunks.add(l10n.chatRatingLabel(stars));
    }

    if (newBudget != null && newBudget! > 0) {
      final priceText = newBudget! % 1 == 0
          ? newBudget!.toStringAsFixed(0)
          : newBudget!.toStringAsFixed(2);
      chunks.add(l10n.chatNewPriceLabel(priceText));
    }

    final normalizedComment = comment.trim();
    if (normalizedComment.isNotEmpty) {
      chunks.add(normalizedComment);
    }

    if (chunks.isEmpty) {
      return null;
    }

    return chunks.join('\n');
  }
}

class _InlineReviewComposer extends StatelessWidget {
  final int rating;
  final String commentText;
  final TextEditingController? commentController;
  final bool isSubmitting;
  final bool isReviewAllowed;
  final ValueChanged<int>? onRatingChanged;
  final VoidCallback? onSubmit;

  const _InlineReviewComposer({
    required this.rating,
    required this.commentText,
    required this.commentController,
    required this.isSubmitting,
    required this.isReviewAllowed,
    required this.onRatingChanged,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final isReadOnly = onSubmit == null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD6E0EA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)!.chatLeaveRating,
            style: AdaptiveFonts.imFellDwPicaLike(
              fontWeight: FontWeight.w400,
              fontSize: 16,
              color: const Color(0xFF1E3552),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: List<Widget>.generate(5, (index) {
              final number = index + 1;
              return IconButton(
                visualDensity: VisualDensity.compact,
                splashRadius: 20,
                onPressed: isReadOnly || onRatingChanged == null
                    ? null
                    : () => onRatingChanged!(number),
                icon: Icon(
                  rating >= number
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: rating >= number
                      ? const Color(0xFFE3A22E)
                      : const Color(0xFFA3B3C4),
                  size: 26,
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          if (isReadOnly)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0F6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD6E0EA)),
              ),
              child: Text(
                commentText.trim().isEmpty
                    ? AppLocalizations.of(context)!.chatNoCommentProvided
                    : commentText.trim(),
                style: AdaptiveFonts.imFellDwPicaLike(
                  color: const Color(0xFF5E748C),
                  fontSize: 14,
                ),
              ),
            )
          else
            TextField(
              controller: commentController,
              maxLines: 3,
              style: AdaptiveFonts.imFellDwPicaLike(
                color: const Color(0xFF1E3552),
                fontSize: 15,
              ),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context)!.chatReviewCommentHint,
                hintStyle: AdaptiveFonts.imFellDwPicaLike(
                  color: const Color(0xFF7A8EA4),
                  fontSize: 14,
                ),
                filled: true,
                fillColor: const Color(0xFFFFFFFF),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                ),
              ),
            ),
          if (!isReviewAllowed) ...[
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context)!.chatReviewAfterCompletion,
              style: AdaptiveFonts.imFellDwPicaLike(
                color: const Color(0xFF5E748C),
                fontSize: 13,
              ),
            ),
          ],
          if (!isReadOnly) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  foregroundColor: Colors.white,
                ),
                onPressed: isSubmitting ? null : onSubmit,
                child: Text(
                  isSubmitting ? AppLocalizations.of(context)!.chatSubmitting : AppLocalizations.of(context)!.chatSubmitReview,
                  style: AdaptiveFonts.imFellDwPicaLike(fontSize: 16),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SystemHireCompactCard extends StatelessWidget {
  final _SystemHirePayload payload;
  final ValueChanged<int>? onOpenJob;

  const _SystemHireCompactCard({required this.payload, this.onOpenJob});

  @override
  Widget build(BuildContext context) {
    final hasRoute =
        payload.contractorLatitude != null &&
        payload.contractorLongitude != null &&
        payload.jobLatitude != null &&
        payload.jobLongitude != null;
    final resolvedJobId = payload.resolvedJobId;
    final canOpenJob = resolvedJobId != null && onOpenJob != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD6E0EA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x146D86A0),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canOpenJob ? () => onOpenJob!(resolvedJobId) : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  payload.compactJobTitle.isNotEmpty
                      ? payload.compactJobTitle
                      : AppLocalizations.of(context)!.chatListingTypeJob,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontWeight: FontWeight.w400,
                    fontSize: 18,
                    color: const Color(0xFF1E3552),
                    decoration: canOpenJob
                        ? TextDecoration.underline
                        : TextDecoration.none,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (payload.compactBudget.isNotEmpty)
                      _SystemInfoChip(
                        icon: Icons.payments_outlined,
                        text: payload.compactBudget,
                      ),
                    if (payload.compactLocation.isNotEmpty)
                      _SystemInfoChip(
                        icon: Icons.place_outlined,
                        text: payload.compactLocation,
                      ),
                    if (payload.contractorName.isNotEmpty)
                      _SystemInfoChip(
                        icon: Icons.person_outline,
                        text: payload.contractorName,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (hasRoute) ...[
            const SizedBox(height: 8),
            _SystemHireRouteMap(
              contractorLatitude: payload.contractorLatitude!,
              contractorLongitude: payload.contractorLongitude!,
              jobLatitude: payload.jobLatitude!,
              jobLongitude: payload.jobLongitude!,
            ),
          ],
        ],
      ),
    );
  }
}

class _SystemInfoChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _SystemInfoChip({required this.icon, required this.text});

  bool _hasDigits(String value) {
    return RegExp(r'\d').hasMatch(value);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD6E0EA)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF4B6386)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _hasDigits(text)
                  ? AdaptiveFonts.spaceMonoLike(
                      color: const Color(0xFF415673),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    )
                  : AdaptiveFonts.imFellDwPicaLike(
                      color: const Color(0xFF415673),
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SystemHireRouteMap extends StatefulWidget {
  final double contractorLatitude;
  final double contractorLongitude;
  final double jobLatitude;
  final double jobLongitude;

  const _SystemHireRouteMap({
    required this.contractorLatitude,
    required this.contractorLongitude,
    required this.jobLatitude,
    required this.jobLongitude,
  });

  @override
  State<_SystemHireRouteMap> createState() => _SystemHireRouteMapState();
}

class _SystemHireRouteMapState extends State<_SystemHireRouteMap> {
  List<_ChatRoutePoint> _points = const [];
  String _distanceText = '';
  String _etaText = '';
  Uint8List? _yandexContractorPinBytes;
  Uint8List? _yandexJobPinBytes;
  google.BitmapDescriptor? _googleJobPinIcon;
  bool _isRouteLoading = true;

  @override
  void initState() {
    super.initState();
    _preparePinIcons();
    _loadTrafficAwareRoute();
  }

  Future<void> _preparePinIcons() async {
    try {
      final contractor = await MapMarkerGenerator.generateMarkerIcon(
        color: const Color(0xFF2E9BFF),
        icon: Icons.person_pin_circle,
        cacheKey: 'chat_hire_contractor_pin',
        size: 74,
      );
      Uint8List job;
      try {
        final jobAsset = await rootBundle.load('assets/pins/jobs_pin.png');
        job = jobAsset.buffer.asUint8List();
      } catch (_) {
        job = await MapMarkerGenerator.generateMarkerIcon(
          color: const Color(0xFF785CFF),
          icon: Icons.work,
          cacheKey: 'chat_hire_job_pin',
          size: 74,
        );
      }

      if (!mounted) return;
      setState(() {
        _yandexContractorPinBytes = contractor;
        _yandexJobPinBytes = job;
        _googleJobPinIcon = google.BitmapDescriptor.bytes(job);
      });
    } catch (_) {}
  }

  Future<void> _loadTrafficAwareRoute() async {
    _TrafficAwareRouteData? route;

    if (_selectedRegion() == MapRegion.postSoviet) {
      route = await _fetchYandexTrafficRoute();
    }

    route ??= await _fetchGoogleTrafficRoute();
    route ??= await _fetchOsrmFallbackRoute();

    if (!mounted) return;
    setState(() {
      if (route != null && route.points.length >= 2) {
        _points = route.points;
        _distanceText = route.distanceText;
        _etaText = route.etaText;
      }
      _isRouteLoading = false;
    });
  }

  Future<_TrafficAwareRouteData?> _fetchYandexTrafficRoute() async {
    yandex.DrivingSession? session;
    try {
      final request = await yandex.YandexDriving.requestRoutes(
        points: [
          yandex.RequestPoint(
            point: yandex.Point(
              latitude: widget.contractorLatitude,
              longitude: widget.contractorLongitude,
            ),
            requestPointType: yandex.RequestPointType.wayPoint,
          ),
          yandex.RequestPoint(
            point: yandex.Point(
              latitude: widget.jobLatitude,
              longitude: widget.jobLongitude,
            ),
            requestPointType: yandex.RequestPointType.wayPoint,
          ),
        ],
        drivingOptions: yandex.DrivingOptions(
          routesCount: 1,
          departureTime: DateTime.now().toUtc(),
        ),
      );

      session = request.$1;
      final result = await request.$2.timeout(const Duration(seconds: 8));
      final routes = result.routes;
      if (routes == null || routes.isEmpty) {
        return null;
      }

      final first = routes.first;
      final points = first.geometry.points
          .map(
            (point) => _ChatRoutePoint(
              latitude: point.latitude,
              longitude: point.longitude,
            ),
          )
          .toList(growable: false);
      if (points.length < 2) {
        return null;
      }

      final weight = first.metadata.weight;
      final distanceText = weight.distance.text.trim();
      final etaText = weight.timeWithTraffic.text.trim();

      return _TrafficAwareRouteData(
        points: points,
        distanceText: distanceText,
        etaText: etaText,
      );
    } catch (_) {
      return null;
    } finally {
      if (session != null) {
        try {
          await session.close();
        } catch (_) {}
      }
    }
  }

  Future<_TrafficAwareRouteData?> _fetchGoogleTrafficRoute() async {
    if (ApiConstants.googleMapsApiKey.trim().isEmpty) {
      return null;
    }

    try {
      final response =
          await Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 7),
              receiveTimeout: const Duration(seconds: 7),
            ),
          ).get(
            'https://maps.googleapis.com/maps/api/directions/json',
            queryParameters: {
              'origin':
                  '${widget.contractorLatitude},${widget.contractorLongitude}',
              'destination': '${widget.jobLatitude},${widget.jobLongitude}',
              'mode': 'driving',
              'departure_time': 'now',
              'traffic_model': 'best_guess',
              'key': ApiConstants.googleMapsApiKey,
            },
          );

      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final routes = data['routes'];
      if (routes is! List || routes.isEmpty) return null;
      final route = routes.first;
      if (route is! Map<String, dynamic>) return null;

      final overview = route['overview_polyline'];
      if (overview is! Map<String, dynamic>) return null;
      final encoded = overview['points'];
      if (encoded is! String || encoded.isEmpty) return null;

      final points = _decodePolyline(encoded);
      if (points.length < 2) return null;

      String distanceText = '';
      String etaText = '';
      final legs = route['legs'];
      if (legs is List &&
          legs.isNotEmpty &&
          legs.first is Map<String, dynamic>) {
        final leg = legs.first as Map<String, dynamic>;
        final distanceObj = leg['distance'];
        final durationObj = leg['duration'];
        final durationTrafficObj = leg['duration_in_traffic'];

        if (distanceObj is Map<String, dynamic>) {
          distanceText = (distanceObj['text']?.toString() ?? '').trim();
        }
        if (durationTrafficObj is Map<String, dynamic>) {
          etaText = (durationTrafficObj['text']?.toString() ?? '').trim();
        } else if (durationObj is Map<String, dynamic>) {
          etaText = (durationObj['text']?.toString() ?? '').trim();
        }
      }

      return _TrafficAwareRouteData(
        points: points,
        distanceText: distanceText,
        etaText: etaText,
      );
    } catch (_) {
      return null;
    }
  }

  Future<_TrafficAwareRouteData?> _fetchOsrmFallbackRoute() async {
    try {
      final response =
          await Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 7),
              receiveTimeout: const Duration(seconds: 7),
            ),
          ).get(
            'https://router.project-osrm.org/route/v1/driving/${widget.contractorLongitude},${widget.contractorLatitude};${widget.jobLongitude},${widget.jobLatitude}',
            queryParameters: {'overview': 'full', 'geometries': 'geojson'},
          );

      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final routes = data['routes'];
      if (routes is! List || routes.isEmpty) return null;
      final route = routes.first;
      if (route is! Map<String, dynamic>) return null;

      final geometry = route['geometry'];
      if (geometry is! Map<String, dynamic>) return null;
      final coordinates = geometry['coordinates'];
      if (coordinates is! List || coordinates.isEmpty) return null;

      final points = <_ChatRoutePoint>[];
      for (final c in coordinates) {
        if (c is List && c.length >= 2) {
          final lon = (c[0] as num?)?.toDouble();
          final lat = (c[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            points.add(_ChatRoutePoint(latitude: lat, longitude: lon));
          }
        }
      }
      if (points.length < 2) return null;

      final distanceMeters = (route['distance'] as num?)?.toDouble();
      final durationSec = (route['duration'] as num?)?.toDouble();

      final distanceText = distanceMeters == null || distanceMeters <= 0
          ? ''
          : '${(distanceMeters / 1000).toStringAsFixed(1)} km';
      final etaText = durationSec == null || durationSec <= 0
          ? ''
          : '${math.max(1, (durationSec / 60).round())} min';

      return _TrafficAwareRouteData(
        points: points,
        distanceText: distanceText,
        etaText: etaText,
      );
    } catch (_) {
      return null;
    }
  }

  List<_ChatRoutePoint> _decodePolyline(String encoded) {
    final points = <_ChatRoutePoint>[];
    int index = 0;
    int lat = 0;
    int lon = 0;

    while (index < encoded.length) {
      int shift = 0;
      int result = 0;
      int b;

      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);

      final dLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dLat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);

      final dLon = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lon += dLon;

      points.add(_ChatRoutePoint(latitude: lat / 1e5, longitude: lon / 1e5));
    }

    return points;
  }

  MapRegion _selectedRegion() {
    try {
      return getIt<LocationService>().region;
    } catch (_) {
      return LocationService.instance.region;
    }
  }

  _ChatGeoBounds _routeBounds() {
    final fitPoints = _points.length >= 2
        ? _points
        : <_ChatRoutePoint>[
            _ChatRoutePoint(
              latitude: widget.contractorLatitude,
              longitude: widget.contractorLongitude,
            ),
            _ChatRoutePoint(
              latitude: widget.jobLatitude,
              longitude: widget.jobLongitude,
            ),
          ];

    double minLat = fitPoints.first.latitude;
    double maxLat = fitPoints.first.latitude;
    double minLon = fitPoints.first.longitude;
    double maxLon = fitPoints.first.longitude;

    for (final point in fitPoints) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLon = math.min(minLon, point.longitude);
      maxLon = math.max(maxLon, point.longitude);
    }

    final latPad = math.max((maxLat - minLat) * 0.18, 0.005);
    final lonPad = math.max((maxLon - minLon) * 0.18, 0.005);

    return _ChatGeoBounds(
      minLat: (minLat - latPad).clamp(-85.0, 85.0),
      maxLat: (maxLat + latPad).clamp(-85.0, 85.0),
      minLon: (minLon - lonPad).clamp(-179.9, 179.9),
      maxLon: (maxLon + lonPad).clamp(-179.9, 179.9),
    );
  }

  Future<void> _fitGoogleBounds(
    google.GoogleMapController controller,
    _ChatGeoBounds bounds,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    try {
      await controller.animateCamera(
        google.CameraUpdate.newLatLngBounds(
          google.LatLngBounds(
            southwest: google.LatLng(bounds.minLat, bounds.minLon),
            northeast: google.LatLng(bounds.maxLat, bounds.maxLon),
          ),
          42,
        ),
      );
    } catch (_) {}
  }

  Future<void> _fitYandexBounds(
    yandex.YandexMapController controller,
    _ChatGeoBounds bounds,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    try {
      await controller.moveCamera(
        yandex.CameraUpdate.newGeometry(
          yandex.Geometry.fromBoundingBox(
            yandex.BoundingBox(
              northEast: yandex.Point(
                latitude: bounds.maxLat,
                longitude: bounds.maxLon,
              ),
              southWest: yandex.Point(
                latitude: bounds.minLat,
                longitude: bounds.minLon,
              ),
            ),
          ),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final start = _ChatRoutePoint(
      latitude: widget.contractorLatitude,
      longitude: widget.contractorLongitude,
    );
    final end = _ChatRoutePoint(
      latitude: widget.jobLatitude,
      longitude: widget.jobLongitude,
    );
    final bounds = _routeBounds();
    final center = google.LatLng(
      (start.latitude + end.latitude) / 2,
      (start.longitude + end.longitude) / 2,
    );
    final l10n = AppLocalizations.of(context)!;
    final routeLabel = _isRouteLoading
        ? l10n.chatContractorRouteLoading
        : (_distanceText.isNotEmpty || _etaText.isNotEmpty)
        ? l10n.chatContractorRouteDistance('$_distanceText${_etaText.isNotEmpty ? ' • $_etaText' : ''}')
        : l10n.chatContractorRouteUnavailable;

    final useYandex = _selectedRegion() == MapRegion.postSoviet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 152,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: useYandex
                    ? yandex.YandexMap(
                        mapObjects: [
                          if (_points.length >= 2)
                            yandex.PolylineMapObject(
                              mapId: const yandex.MapObjectId(
                                'contractor_job_route',
                              ),
                              polyline: yandex.Polyline(
                                points: _points
                                    .map(
                                      (point) => yandex.Point(
                                        latitude: point.latitude,
                                        longitude: point.longitude,
                                      ),
                                    )
                                    .toList(growable: false),
                              ),
                              strokeColor: const Color(0xFF3473B1),
                              strokeWidth: 4,
                            ),
                          yandex.PlacemarkMapObject(
                            mapId: const yandex.MapObjectId('contractor_point'),
                            point: yandex.Point(
                              latitude: start.latitude,
                              longitude: start.longitude,
                            ),
                            icon: _yandexContractorPinBytes == null
                                ? null
                                : yandex.PlacemarkIcon.single(
                                    yandex.PlacemarkIconStyle(
                                      image: yandex.BitmapDescriptor.fromBytes(
                                        _yandexContractorPinBytes!,
                                      ),
                                      anchor: const Offset(0.5, 0.88),
                                      scale: 0.9,
                                    ),
                                  ),
                            zIndex: 50,
                            text: const yandex.PlacemarkText(
                              text: 'Contractor',
                              style: yandex.PlacemarkTextStyle(
                                size: 10,
                                placement: yandex.TextStylePlacement.bottom,
                              ),
                            ),
                          ),
                          yandex.PlacemarkMapObject(
                            mapId: const yandex.MapObjectId('job_point'),
                            point: yandex.Point(
                              latitude: end.latitude,
                              longitude: end.longitude,
                            ),
                            icon: _yandexJobPinBytes == null
                                ? null
                                : yandex.PlacemarkIcon.single(
                                    yandex.PlacemarkIconStyle(
                                      image: yandex.BitmapDescriptor.fromBytes(
                                        _yandexJobPinBytes!,
                                      ),
                                      anchor: const Offset(0.5, 0.88),
                                      scale: 0.9,
                                    ),
                                  ),
                            zIndex: 50,
                            text: const yandex.PlacemarkText(
                              text: 'Job',
                              style: yandex.PlacemarkTextStyle(
                                size: 10,
                                placement: yandex.TextStylePlacement.bottom,
                              ),
                            ),
                          ),
                        ],
                        onMapCreated: (controller) {
                          _fitYandexBounds(controller, bounds);
                        },
                        zoomGesturesEnabled: true,
                        scrollGesturesEnabled: true,
                        rotateGesturesEnabled: false,
                        tiltGesturesEnabled: false,
                        gestureRecognizers: {
                          Factory<OneSequenceGestureRecognizer>(
                            () => EagerGestureRecognizer(),
                          ),
                        },
                      )
                    : google.GoogleMap(
                        onMapCreated: (controller) {
                          _fitGoogleBounds(controller, bounds);
                        },
                        initialCameraPosition: google.CameraPosition(
                          target: center,
                          zoom: 11.8,
                        ),
                        markers: {
                          if (_googleJobPinIcon != null)
                            google.Marker(
                              markerId: const google.MarkerId('job_point'),
                              position: google.LatLng(
                                end.latitude,
                                end.longitude,
                              ),
                              infoWindow: const google.InfoWindow(title: 'Job'),
                              icon: _googleJobPinIcon!,
                            ),
                        },
                        circles: {
                          google.Circle(
                            circleId: const google.CircleId(
                              'contractor_location_circle',
                            ),
                            center: google.LatLng(
                              start.latitude,
                              start.longitude,
                            ),
                            radius: 50,
                            fillColor: const Color(0xFF3473B1).withValues(
                              alpha: 0.1,
                            ),
                            strokeColor: const Color(0xFF3473B1).withValues(
                              alpha: 0.3,
                            ),
                            strokeWidth: 1,
                          ),
                        },
                        polylines: {
                          if (_points.length >= 2)
                            google.Polyline(
                              polylineId: const google.PolylineId(
                                'contractor_job_route',
                              ),
                              color: const Color(0xFF3473B1),
                              width: 4,
                              points: _points
                                  .map(
                                    (point) => google.LatLng(
                                      point.latitude,
                                      point.longitude,
                                    ),
                                  )
                                  .toList(growable: false),
                            ),
                        },
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        mapToolbarEnabled: false,
                        scrollGesturesEnabled: true,
                        zoomGesturesEnabled: true,
                        rotateGesturesEnabled: false,
                        tiltGesturesEnabled: false,
                        gestureRecognizers: {
                          Factory<OneSequenceGestureRecognizer>(
                            () => EagerGestureRecognizer(),
                          ),
                        },
                      ),
              ),
              if (_isRouteLoading)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFDCE6F4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 6),
                        Text(AppLocalizations.of(context)!.chatLoadingRoute, style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          routeLabel,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: const Color(0xFF5D6878),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ChatRoutePoint {
  final double latitude;
  final double longitude;

  const _ChatRoutePoint({required this.latitude, required this.longitude});
}

class _TrafficAwareRouteData {
  final List<_ChatRoutePoint> points;
  final String distanceText;
  final String etaText;

  const _TrafficAwareRouteData({
    required this.points,
    required this.distanceText,
    required this.etaText,
  });
}

class _ChatGeoBounds {
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  const _ChatGeoBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });
}

// ─── Retryable image ──────────────────────────────────────────────────────────

/// Wraps [CachedNetworkImage] with automatic retry on load failure.
///
/// `php artisan serve` can drop connections under concurrent load, causing
/// [ClientException: Connection closed].  This widget retries up to [_maxRetries]
/// times with exponential back-off so the image eventually loads without the
/// user having to re-enter the chat.
class _RetryableImage extends StatefulWidget {
  final String imageUrl;

  const _RetryableImage({required this.imageUrl});

  @override
  State<_RetryableImage> createState() => _RetryableImageState();
}

class _RetryableImageState extends State<_RetryableImage> {
  static const int _maxRetries = 4;
  static const Duration _baseDelay = Duration(seconds: 1);

  int _attempt = 0;
  bool _retrying = false;

  void _scheduleRetry() {
    if (_attempt >= _maxRetries || _retrying || !mounted) return;
    _retrying = true;
    final delay = _baseDelay * (1 << _attempt); // 1s, 2s, 4s, 8s
    Future.delayed(delay, () {
      if (!mounted) return;
      setState(() {
        _attempt++;
        _retrying = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      key: ValueKey('${widget.imageUrl}_$_attempt'),
      imageUrl: widget.imageUrl,
      fit: BoxFit.cover,
      placeholder: (_, __) => const ColoredBox(
        color: Color(0xFFEAF0F6),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorWidget: (_, __, ___) {
        _scheduleRetry();
        return Container(
          color: const Color(0xFFEAF0F6),
          alignment: Alignment.center,
          child: _attempt < _maxRetries
              ? const CircularProgressIndicator(strokeWidth: 2)
              : const Icon(Icons.broken_image_outlined),
        );
      },
    );
  }
}
