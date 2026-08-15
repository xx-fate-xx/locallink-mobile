import 'dart:async';
import 'dart:convert';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/widgets/app_confirm_dialog.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../shared/widgets/full_screen_photo_viewer.dart';
import '../../../../shared/widgets/listing_author_row.dart';
import '../../../../shared/widgets/listing_text_section.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/utils/currency_extension.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/domain/usecases/create_conversation_usecase.dart';
import '../../../chat/presentation/navigation/chat_navigation_guard.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/pages/map_page.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_interaction.dart';
import '../../domain/usecases/apply_for_job_usecase.dart';
import '../../domain/usecases/get_jobs_usecase.dart';
import '../../domain/usecases/get_similar_jobs_usecase.dart';
import '../../domain/usecases/reply_to_interaction_usecase.dart';
import '../bloc/job_details/job_details_bloc.dart';
import '../bloc/job_details/job_details_event.dart';
import '../bloc/job_details/job_details_state.dart';
import '../../../../shared/widgets/comment_thread_section.dart';
import 'package:locallink/l10n/app_localizations.dart';

class JobDetailsPage extends StatelessWidget {
  final String jobId;

  const JobDetailsPage({super.key, required this.jobId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<JobDetailsBloc>()..add(LoadJobDetails(jobId)),
      child: BlocListener<JobDetailsBloc, JobDetailsState>(
        listenWhen: (previous, current) {
          if (current is JobDetailsError) {
            return true;
          }

          if (previous is JobDetailsLoaded && current is JobDetailsLoaded) {
            return previous.successVersion != current.successVersion;
          }

          return false;
        },
        listener: (context, state) {
          if (state is JobDetailsError) {
            final msg = state.message;
            if (_isDuplicateProposalError(msg)) {
              _showDuplicateProposalDialog(context, msg);
            } else {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(msg)));
            }
          }
          if (state is JobDetailsLoaded && state.successType != null) {
            final l10n = AppLocalizations.of(context)!;
            final message = switch (state.successType!) {
              JobDetailsSuccessType.apply => l10n.jobsResponseSent,
              JobDetailsSuccessType.reply => l10n.jobsReplySent,
              JobDetailsSuccessType.confirm => l10n.commonContractorConfirmed,
              JobDetailsSuccessType.reject => l10n.commonProposalRejected,
            };
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));

            final appliedType =
                (state.lastAppliedInteractionType ?? '').trim().toLowerCase();
            if (state.successType == JobDetailsSuccessType.apply &&
                (appliedType == 'response' || appliedType == 'proposal')) {
              unawaited(
                _sendInteractionSystemMessageForJob(
                  context,
                  job: state.job,
                  interactionType: appliedType,
                  interactionId: state.lastAppliedInteractionId,
                  expectedPrice: state.lastAppliedExpectedPrice,
                ),
              );
            }
          }
        },
        child: BlocBuilder<JobDetailsBloc, JobDetailsState>(
          builder: (context, state) {
            if (state is JobDetailsInitial || state is JobDetailsLoading) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (state is JobDetailsError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 48, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          AppLocalizations.of(context)!.errorLoadingListing,
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: () => context.read<JobDetailsBloc>().add(
                            LoadJobDetails(jobId),
                          ),
                          child: Text(AppLocalizations.of(context)!.commonRetry),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            final loaded = state as JobDetailsLoaded;
            return _JobDetailsView(
              job: loaded.job,
              interactions: loaded.interactions,
              isApplying: loaded.isApplying,
              onActionsTap: loaded.isApplying || loaded.job.isMine
                  ? null
                  : () => _showActionsSheet(context, loaded.job),
            );
          },
        ),
      ),
    );
  }

  bool _isDuplicateProposalError(String message) {
    return message.contains('only once for this listing') ||
        message.contains('only after the previous one is rejected') ||
        message.contains('maximum number of price offer') ||
        message.contains('pending proposal for this listing') ||
        message.contains('active deal for this listing');
  }

  void _showDuplicateProposalDialog(BuildContext context, String message) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx)!;
        return SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE1E7),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF3CD),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFC67C00),
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.chatDuplicateProposalTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A2E),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF6B7280),
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E6DA4),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    elevation: 0,
                  ),
                  child: Text(
                    l10n.commonOk,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      },
    );
  }

  bool _ensureAuthenticated(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      return true;
    }

    context.go(RouteNames.login);
    return false;
  }

  Location? _currentUserLocation() {
    try {
      return getIt<LocationService>().currentLocation;
    } catch (_) {
      return LocationService.instance.currentLocation;
    }
  }

  Future<void> _showApplySheet(BuildContext context, Job job) async {
    final l10n = AppLocalizations.of(context)!;
    final formKey = GlobalKey<FormState>();
    var messageText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D9E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.jobsRequestDealTitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.jobsRequestDealSubtitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    maxLines: 4,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.commonYourMessageHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (!formKey.currentState!.validate()) return;
                        final trimmedMessage = messageText.trim();
                        final currentLocation = _currentUserLocation();
                        context.read<JobDetailsBloc>().add(
                          ApplyToJobPressed(
                            jobId: job.id,
                            message: trimmedMessage.isEmpty
                                ? null
                                : trimmedMessage,
                            expectedPrice: null,
                            interactionType: 'response',
                            latitude: currentLocation?.latitude,
                            longitude: currentLocation?.longitude,
                          ),
                        );
                        Navigator.of(sheetContext).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E6DA4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        l10n.commonSendRequest,
                        style: AdaptiveFonts.soraLike(fontSize: 18),
                      ),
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

  Future<void> _showPublicCommentSheet(BuildContext context, Job job) async {
    final l10n = AppLocalizations.of(context)!;
    final formKey = GlobalKey<FormState>();
    var messageText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D9E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.jobsLeavePublicComment,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.jobsVisibleForEveryone,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    maxLines: 4,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.jobsYourCommentHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) {
                        return l10n.jobsErrorCommentRequired;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (!formKey.currentState!.validate()) return;

                        final currentLocation = _currentUserLocation();
                        final comment = messageText.trim();
                        context.read<JobDetailsBloc>().add(
                              ApplyToJobPressed(
                                jobId: job.id,
                                message: comment,
                                expectedPrice: null,
                                interactionType: 'comment',
                                latitude: currentLocation?.latitude,
                                longitude: currentLocation?.longitude,
                              ),
                            );
                        Navigator.of(sheetContext).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E6DA4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        l10n.jobsPostComment,
                        style: AdaptiveFonts.soraLike(fontSize: 18),
                      ),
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

  Future<void> _openPrivateMessage(BuildContext context, Job job) async {
    final ownerId = job.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.jobsNoAuthorError)),
      );
      return;
    }

    final budgetLabel = (job.price == 0 || job.isNegotiable)
        ? 'Договорная'
        : job.price.toCurrency(context, from: job.currency, listen: false);
    final aiBadgeLabel = job.aiBadgeLabel.trim().isNotEmpty
        ? job.aiBadgeLabel.trim()
        : (job.categoryName.trim().isNotEmpty
              ? job.categoryName.trim()
              : null);
    final imageUrl = job.images.isEmpty ? null : job.images.first.url;
    final ownerName = job.ownerName.isEmpty ? AppLocalizations.of(context)!.commonUser : job.ownerName;
    final subtitleParts = <String>[
      if (budgetLabel != null) budgetLabel,
      if (job.location.trim().isNotEmpty) job.location.trim(),
    ];
    final subtitle = subtitleParts.isEmpty ? null : subtitleParts.join(' • ');

    final controller = TextEditingController();
    String? targetConversationId;
    var isSending = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              top: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD0D9E2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppLocalizations.of(context)!.jobsPrivateMessage,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 22,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD6E0EA)),
                      ),
                      child: Row(
                        children: [
                          if (imageUrl != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                imageUrl,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF0F6),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.work_outline_rounded,
                                    size: 20,
                                    color: Color(0xFF7A9EB8),
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF0F6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.work_outline_rounded,
                                size: 20,
                                color: Color(0xFF7A9EB8),
                              ),
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  job.title,
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E3552),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (subtitle != null)
                                  Text(
                                    subtitle,
                                    style: AdaptiveFonts.soraLike(
                                      fontSize: 11,
                                      color: const Color(0xFF5E748C),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      maxLines: 4,
                      minLines: 2,
                      autofocus: true,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 17,
                        color: const Color(0xFF2A3F57),
                      ),
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(context)!.jobsWriteMessage,
                        hintStyle: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          color: const Color(0xFF7A8EA4),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFD6E0EA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFD6E0EA)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFF2E6DA4)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSending
                            ? null
                            : () async {
                                final text = controller.text.trim();
                                if (text.isEmpty) return;
                                final nav = Navigator.of(sheetContext);
                                setSheetState(() => isSending = true);
                                try {
                                  final convResult =
                                      await getIt<ChatRepository>()
                                          .createConversation(ownerId);
                                  await convResult.fold(
                                    (_) async {
                                      setSheetState(() => isSending = false);
                                    },
                                    (conversation) async {
                                      final listingJson = jsonEncode({
                                        'kind': 'listing_card',
                                        'source': 'job',
                                        'listing_id': job.id,
                                        'title': job.title,
                                        'price_label': budgetLabel,
                                        'location': job.location,
                                        'ai_badge': aiBadgeLabel,
                                        'image_url': imageUrl,
                                      });
                                      await getIt<ChatRepository>().sendMessage(
                                        conversationId: conversation.id,
                                        text:
                                            '[[listing_card]]$listingJson\n$text',
                                        type: 'text',
                                      );
                                      targetConversationId = conversation.id;
                                      nav.pop();
                                    },
                                  );
                                } catch (_) {
                                  setSheetState(() => isSending = false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E6DA4),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        child: isSending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                AppLocalizations.of(context)!.jobsSendMessage,
                                style: AdaptiveFonts.soraLike(fontSize: 18),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (targetConversationId != null && context.mounted) {
      await ChatNavigationGuard.pushChat(
        context,
        conversationId: targetConversationId!,
        title: ownerName,
      );
    }
  }

  Future<void> _sendInteractionSystemMessageForJob(
    BuildContext context, {
    required Job job,
    required String interactionType,
    String? interactionId,
    double? expectedPrice,
  }) async {
    final ownerId = job.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      return;
    }

    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

    final budgetLabel = (job.price == 0 || job.isNegotiable)
        ? 'Договорная'
        : job.price.toCurrency(context, from: job.currency, listen: false);
    final offeredPriceLabel = expectedPrice != null && expectedPrice > 0
        ? expectedPrice.toCurrency(context, from: userCurrency, listen: false)
        : null;
    final aiBadgeLabel = job.aiBadgeLabel.trim().isNotEmpty
        ? job.aiBadgeLabel.trim()
        : (job.categoryName.trim().isNotEmpty ? job.categoryName.trim() : null);

    final conversationResult = await getIt<CreateConversationUseCase>()(
      CreateConversationParams(participantId: ownerId),
    );

    await conversationResult.fold(
      (_) async {},
      (conversation) async {
        await _sendInteractionSystemMessageToConversation(
          context,
          conversationId: conversation.id,
          interactionType: interactionType,
          interactionId: interactionId,
          listingSource: 'job',
          listingId: job.id,
          listingTitle: job.title,
          counterpartName: job.ownerName,
          priceLabel: budgetLabel,
          offeredPriceLabel: offeredPriceLabel,
          location: job.location,
          aiBadge: aiBadgeLabel,
          imageUrl: job.images.isEmpty ? null : job.images.first.url,
        );
      },
    );
  }

  Future<void> _sendInteractionSystemMessageToConversation(
    BuildContext context, {
    required String conversationId,
    required String interactionType,
    String? interactionId,
    required String listingSource,
    required String listingId,
    required String listingTitle,
    required String counterpartName,
    String? priceLabel,
    String? offeredPriceLabel,
    String? location,
    String? aiBadge,
    String? imageUrl,
  }) async {
    final normalizedConversationId = conversationId.trim();
    if (normalizedConversationId.isEmpty) {
      return;
    }

    final text = _buildInteractionSystemText(
      context: context,
      interactionType: interactionType,
      listingTitle: listingTitle,
      counterpartName: counterpartName,
    );

    final payload = <String, dynamic>{
      'kind': 'listing_interaction_event',
      'action': interactionType,
      'source': listingSource,
      if (interactionId != null && interactionId.trim().isNotEmpty)
        'interaction_id': interactionId.trim(),
      'listing_id': listingId,
      if (offeredPriceLabel != null && offeredPriceLabel.trim().isNotEmpty)
        'offered_price_label': offeredPriceLabel.trim(),
      'message': text,
      'created_at': DateTime.now().toIso8601String(),
      'listing': <String, dynamic>{
        'source': listingSource,
        'listing_id': listingId,
        'title': listingTitle,
        'price_label': priceLabel,
        'location': location,
        'ai_badge': aiBadge,
        'image_url': imageUrl,
      },
    };

    final authState = context.read<AuthBloc>().state;
    final senderId = authState is AuthAuthenticated
        ? authState.user.id.toString()
        : null;

    await getIt<ChatRepository>().sendMessage(
      conversationId: normalizedConversationId,
      text: jsonEncode(payload),
      type: 'system',
      senderId: senderId,
    );
  }

  String _buildInteractionSystemText({
    required BuildContext context,
    required String interactionType,
    required String listingTitle,
    required String counterpartName,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final normalized = interactionType.trim().toLowerCase();
    final title = listingTitle.trim().isEmpty ? l10n.commonInteraction : listingTitle.trim();
    final actor = counterpartName.trim().isEmpty ? l10n.commonAuthor : counterpartName.trim();

    switch (normalized) {
      case 'private_message':
        return l10n.chatMsgStartedPrivate(actor, title);
      case 'proposal':
      case 'offer':
        return l10n.chatMsgPriceOffer(actor, title, '');
      case 'response':
      case 'request':
        return l10n.chatMsgDealRequest(actor, title, '');
      default:
        return l10n.chatMsgInteractionUpdate(actor, title);
    }
  }

  Future<void> _showActionsSheet(BuildContext context, Job job) async {
    final l10n = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        Widget actionTile({
          required IconData icon,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
          bool emphasized = false,
        }) {
          final tileColor = emphasized
              ? const Color(0xFF2E6DA4)
              : const Color(0xFFEAF0F6);
          final titleColor = emphasized
              ? Colors.white
              : const Color(0xFF1E3552);
          final subtitleColor = emphasized
              ? const Color(0xFFE4EDF7)
              : const Color(0xFF5E748C);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: tileColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: emphasized
                            ? const Color(0x33FFFFFF)
                            : const Color(0xFFD7E4F0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 18, color: titleColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 18,
                              fontWeight: FontWeight.w400,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: titleColor,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD0D9E2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.jobsActionsTitle,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF1E3552),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.jobsContactClient,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF667A8F),
                  ),
                ),
                const SizedBox(height: 14),
                actionTile(
                  icon: Icons.mail_outline_rounded,
                  title: l10n.jobsSendPrivateMessage,
                  subtitle: l10n.jobsPrivateMessageSubtitle,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated(context)) return;
                    await _openPrivateMessage(context, job);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.forum_outlined,
                  title: l10n.jobsLeavePublicComment,
                  subtitle: l10n.jobsVisibleForEveryone,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated(context)) return;
                    await _showPublicCommentSheet(context, job);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.sell_outlined,
                  title: l10n.jobsMakePriceOfferTitle,
                  subtitle: l10n.jobsPriceOfferSubtitle,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated(context)) return;
                    await _showProposeSheet(context, job);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.handshake_outlined,
                  title: l10n.jobsRequestDealTitle,
                  subtitle: l10n.jobsRequestDealTileSubtitle,
                  emphasized: true,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated(context)) return;
                    await _showApplySheet(context, job);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showProposeSheet(BuildContext context, Job job) async {
    final l10n = AppLocalizations.of(context)!;
    final formKey = GlobalKey<FormState>();
    var messageText = '';
    var budgetText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D9E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.jobsMakePriceOfferSheetTitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.jobsPriceOfferSheetSubtitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  if (job.price > 0) ...[const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0F6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFB0C4D8),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.sell_outlined,
                          size: 15,
                          color: Color(0xFF4A6580),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.marketAuthorPriceLabel(
                            job.price.toCurrency(context, from: job.currency, listen: false),
                          ),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            color: const Color(0xFF3D5A73),
                          ),
                        ),
                      ],
                    ),
                  )],
                  const SizedBox(height: 12),
                  TextFormField(
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (value) => budgetText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.jobsYourPriceHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                    validator: (value) {
                      final raw = (value ?? budgetText).trim();
                      if (raw.isEmpty) return l10n.jobsErrorEnterPrice;
                      final parsed = double.tryParse(raw.replaceAll(',', '.'));
                      if (parsed == null || parsed <= 0) {
                        return l10n.commonErrorInvalidAmount;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    maxLines: 3,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.commonYourMessageHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (!formKey.currentState!.validate()) return;

                        final expectedPrice = double.tryParse(
                          budgetText.trim().replaceAll(',', '.'),
                        );
                        final trimmedMessage = messageText.trim();
                        final currentLocation = _currentUserLocation();

                        context.read<JobDetailsBloc>().add(
                          ApplyToJobPressed(
                            jobId: job.id,
                            message: trimmedMessage.isEmpty
                                ? l10n.jobsPriceProposalDefault
                                : trimmedMessage,
                            expectedPrice: expectedPrice,
                            interactionType: 'proposal',
                            latitude: currentLocation?.latitude,
                            longitude: currentLocation?.longitude,
                          ),
                        );
                        Navigator.of(sheetContext).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E6DA4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        l10n.jobsSendOffer,
                        style: AdaptiveFonts.soraLike(fontSize: 18),
                      ),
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
}

class _JobDetailsView extends StatefulWidget {
  final Job job;
  final List<JobInteraction> interactions;
  final bool isApplying;
  final VoidCallback? onActionsTap;

  const _JobDetailsView({
    required this.job,
    required this.interactions,
    required this.isApplying,
    required this.onActionsTap,
  });

  @override
  State<_JobDetailsView> createState() => _JobDetailsViewState();
}

class _JobDetailsViewState extends State<_JobDetailsView>
    with WidgetsBindingObserver {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;

  static final Map<String, _RouteCacheEntry> _routeCache =
      <String, _RouteCacheEntry>{};
  static const int _routeCacheMaxEntries = 36;
  static const Duration _routeCacheTtl = Duration(minutes: 12);
  static final NumberFormat _priceFormat = NumberFormat('#,###');
  static _YandexPinIcons? _cachedPinIcons;
  static BitmapDescriptor? _cachedGoogleJobMarkerIcon;
  static BitmapDescriptor? _cachedGoogleUserMarkerIcon;
  static BitmapDescriptor? _cachedGoogleApplicantMarkerIcon;
  static BitmapDescriptor? _cachedGoogleProposalMarkerIcon;
  static BitmapDescriptor? _cachedGoogleQuestionMarkerIcon;
  static const List<int> _miniMapPinWidths = <int>[24, 32, 42, 52];

  late final PageController _pageController;
  late final Future<_RouteData?> _routeFuture;
  late final ValueNotifier<int> _currentImageNotifier;
  MapType _miniMapType = MapType.hybrid;
  bool _yandexPluginAvailable = true;
  _YandexPinIcons? _yandexPinIcons;
  BitmapDescriptor? _googleJobMarkerIcon;
  BitmapDescriptor? _googleUserMarkerIcon;
  BitmapDescriptor? _googleApplicantMarkerIcon;
  BitmapDescriptor? _googleProposalMarkerIcon;
  BitmapDescriptor? _googleQuestionMarkerIcon;
  _InteractionsFilter _selectedInteractionsFilter = _InteractionsFilter.all;
  bool _showAllInteractionsForAuthor = false;
  int _interactionsQuestionsCount = 0;
  int _interactionsProposalsCount = 0;
  int _interactionsResponsesCount = 0;
  List<JobInteraction> _visibleInteractions = const <JobInteraction>[];
  final TextEditingController _inlineReplyController = TextEditingController();
  final GlobalKey _interactionsSectionKey = GlobalKey();
  String? _activeReplyInteractionId;
  String? _activeReplyParentReplyId;
  final Set<String> _expandedReplyNodeKeys = <String>{};
  final Set<String> _expandedRootReplyInteractionIds = <String>{};
  Timer? _interactionsRefreshTimer;
  DateTime? _lastInteractionsRefreshDispatchAt;
  bool _mapReadyAfterFirstFrame = false;
  final Map<String, Uint8List> _miniMapAssetCache = <String, Uint8List>{};
  int _miniMapPinBucket = 2;
  bool _isOpeningSimilarJobsMap = false;
  double _devicePixelRatio = 1.0;

  Future<Uint8List> _loadResizedPngAsset(
    String assetPath, {
    required int targetWidth,
  }) async {
    final physicalWidth = (targetWidth * _devicePixelRatio).round();
    final cacheKey = '$assetPath|$physicalWidth';
    final cached = _miniMapAssetCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    final byteData = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(
      byteData.buffer.asUint8List(),
      targetWidth: physicalWidth,
    );

    late final Uint8List bytes;
    try {
      final frame = await codec.getNextFrame();
      try {
        final resizedByteData = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        bytes = resizedByteData!.buffer.asUint8List();
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }

    _miniMapAssetCache[cacheKey] = bytes;
    return bytes;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    getIt<AppSettingsService>().addListener(_onAppSettingsChanged);
    _pageController = PageController();
    _routeFuture = widget.job.isMine
        ? Future<_RouteData?>.value(null)
        : _loadRouteData();
    _currentImageNotifier = ValueNotifier<int>(0);
    _recomputeInteractionsCache();
    _prepareYandexPinIcons();
    _prepareGoogleMiniMapPins();
    _startInteractionsAutoRefresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _mapReadyAfterFirstFrame = true;
      });
    });
  }

  void _onAppSettingsChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _prepareGoogleMiniMapPins() async {
    try {
      _devicePixelRatio =
          WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
      final pinWidth = _miniMapPinWidths[_miniMapPinBucket];
      final jobBytes = await _loadResizedPngAsset(
        'assets/pins/jobs_pin.png',
        targetWidth: pinWidth,
      );
      final jobIcon = BitmapDescriptor.bytes(
        jobBytes,
        imagePixelRatio: _devicePixelRatio,
      );
      if (!mounted) return;
      setState(() {
        _googleJobMarkerIcon = jobIcon;
        _cachedGoogleJobMarkerIcon = jobIcon;
      });
    } catch (_) {}
  }

  int _zoomBucketForMiniMap(double zoom) {
    if (zoom < 12.5) return 0;
    if (zoom < 14.5) return 1;
    if (zoom < 16.5) return 2;
    return 3;
  }

  void _updateMiniMapPinBucket(double zoom) {
    final next = _zoomBucketForMiniMap(zoom);
    if (next == _miniMapPinBucket) {
      return;
    }
    _miniMapPinBucket = next;
    _prepareGoogleMiniMapPins();
    _prepareYandexPinIcons();
  }

  bool _shouldUseYandexMiniMap() {
    if (_miniMapType != MapType.normal) {
      return false;
    }
    return _selectedMapRegion() == MapRegion.postSoviet && _yandexPluginAvailable;
  }

  @override
  void didUpdateWidget(covariant _JobDetailsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.interactions, widget.interactions)) {
      _recomputeInteractionsCache();
      final hadInteractions = oldWidget.interactions.isNotEmpty;
      final hasInteractions = widget.interactions.isNotEmpty;
      if (hadInteractions != hasInteractions) {
        if (hasInteractions) {
          _startInteractionsAutoRefresh();
        } else {
          _stopInteractionsAutoRefresh();
        }
      }
    }
    if (oldWidget.job.id != widget.job.id) {
      _restartInteractionsAutoRefresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restartInteractionsAutoRefresh();
      _refreshInteractionsNow();
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _stopInteractionsAutoRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    getIt<AppSettingsService>().removeListener(_onAppSettingsChanged);
    _stopInteractionsAutoRefresh();
    _pageController.dispose();
    _currentImageNotifier.dispose();
    _inlineReplyController.dispose();
    super.dispose();
  }

  void _startInteractionsAutoRefresh() {
    if (widget.interactions.isEmpty) {
      _stopInteractionsAutoRefresh();
      return;
    }
    _stopInteractionsAutoRefresh();
    _scheduleNextInteractionsRefresh();
  }

  void _restartInteractionsAutoRefresh() {
    _startInteractionsAutoRefresh();
  }

  void _stopInteractionsAutoRefresh() {
    _interactionsRefreshTimer?.cancel();
    _interactionsRefreshTimer = null;
  }

  void _scheduleNextInteractionsRefresh({bool immediate = false}) {
    if (!mounted) return;
    _interactionsRefreshTimer?.cancel();
    final delay = immediate ? Duration.zero : _nextRefreshInterval();
    _interactionsRefreshTimer = Timer(delay, () {
      if (!mounted) return;
      _refreshInteractionsNow();
      _scheduleNextInteractionsRefresh();
    });
  }

  Duration _nextRefreshInterval() {
    final isVisible = _isInteractionsSectionVisible();
    return isVisible ? const Duration(seconds: 30) : const Duration(seconds: 90);
  }

  bool _isInteractionsSectionVisible() {
    final sectionContext = _interactionsSectionKey.currentContext;
    if (sectionContext == null) {
      return false;
    }
    final renderObject = sectionContext.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.attached) {
      return false;
    }

    final topLeft = renderObject.localToGlobal(Offset.zero);
    final bottomY = topLeft.dy + renderObject.size.height;
    final screenHeight = MediaQuery.of(context).size.height;

    return bottomY > 0 && topLeft.dy < screenHeight;
  }

  void _refreshInteractionsNow() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }

    final now = DateTime.now();
    final last = _lastInteractionsRefreshDispatchAt;
    if (last != null && now.difference(last) < const Duration(seconds: 4)) {
      return;
    }
    _lastInteractionsRefreshDispatchAt = now;
    context.read<JobDetailsBloc>().add(
      RefreshJobInteractions(jobId: widget.job.id),
    );
  }

  bool get _openedFromMap {
    try {
      return GoRouterState.of(context).uri.queryParameters['source'] == 'map';
    } catch (_) {
      return false;
    }
  }

  void _handleBackNavigation() {
    if (_openedFromMap) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/map');
      }
      return;
    }

    if (context.canPop()) {
      context.pop();
      return;
    }

    context.go('/jobs');
  }

  void _resetBackSwipeTracking() {
    _isBackSwipeCandidate = false;
    _backSwipeDx = 0;
  }

  void _handleBackSwipeStart(DragStartDetails details) {
    _isBackSwipeCandidate = true;
    _backSwipeDx = 0;
  }

  void _handleBackSwipeUpdate(DragUpdateDetails details) {
    if (!_isBackSwipeCandidate) {
      return;
    }

    if (details.delta.dx > 0) {
      _backSwipeDx += details.delta.dx;
      return;
    }

    if (_backSwipeDx <= 0 && details.delta.dx < -2) {
      _isBackSwipeCandidate = false;
    }
  }

  void _handleBackSwipeEnd(DragEndDetails details) {
    if (!_isBackSwipeCandidate) {
      _resetBackSwipeTracking();
      return;
    }

    final velocity = details.primaryVelocity ?? 0;
    final draggedEnough = _backSwipeDx >= _backSwipeDistanceThreshold;
    if (velocity > _backSwipeVelocityThreshold || draggedEnough) {
      _handleBackNavigation();
    }

    _resetBackSwipeTracking();
  }

  void _handleBackSwipeCancel() {
    _resetBackSwipeTracking();
  }

  void _cycleMiniMapType() {
    setState(() {
      _miniMapType = switch (_miniMapType) {
        MapType.normal => MapType.hybrid,
        MapType.hybrid => MapType.satellite,
        MapType.satellite => MapType.normal,
        _ => MapType.hybrid,
      };
    });
  }

  IconData _miniMapTypeIcon() {
    return switch (_miniMapType) {
      MapType.normal => Icons.map_outlined,
      MapType.hybrid => Icons.layers_rounded,
      MapType.satellite => Icons.satellite_alt_outlined,
      _ => Icons.layers_rounded,
    };
  }

  Widget _buildMiniMapTypeButton() {
    return Positioned(
      right: 10,
      bottom: 10,
      child: Material(
        color: const Color(0xE6FFFFFF),
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _cycleMiniMapType,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(_miniMapTypeIcon(), size: 18, color: const Color(0xFF2E3F55)),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniMapExpandButton(BuildContext context) {
    return Positioned(
      right: 10,
      top: 10,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _openJobOnMap(context),
          child: SizedBox(
            width: 36,
            height: 36,
            child: const Icon(
              Icons.open_in_full_rounded,
              size: 18,
              color: Color(0xFF2E6DA4),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackSwipeHotZone() {
    return Positioned(
      left: _backSwipeHotZoneLeft,
      top: 0,
      bottom: 0,
      width: _backSwipeHotZoneWidth,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: _handleBackSwipeStart,
        onHorizontalDragUpdate: _handleBackSwipeUpdate,
        onHorizontalDragEnd: _handleBackSwipeEnd,
        onHorizontalDragCancel: _handleBackSwipeCancel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userLocation = _currentUserLocation();
    final distanceKm =
        (userLocation != null &&
            widget.job.latitude != null &&
            widget.job.longitude != null)
        ? userLocation.distanceTo(
            Location(
              latitude: widget.job.latitude!,
              longitude: widget.job.longitude!,
            ),
          )
        : null;
    final etaMin = distanceKm == null ? null : ((distanceKm / 32) * 60).round();

    final images = widget.job.images
      .where((img) => img.url.trim().isNotEmpty)
      .toList(growable: false);

    return WillPopScope(
      onWillPop: () async {
        _handleBackNavigation();
        return false;
      },
      child: Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          body: Stack(
            children: [
              SafeArea(
                child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Photo gallery ──────────────────────────────────────
                  SizedBox(
                    height: 260,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (images.isEmpty)
                          Container(
                            color: const Color(0xFFE8EDF5),
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFFDDE8F5),
                                    border: Border.all(
                                      color: const Color(0xFF2E6DA4)
                                          .withOpacity(0.25),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Icon(Icons.work_outline_rounded,
                                      size: 26, color: Color(0xFF2E6DA4)),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  AppLocalizations.of(context)!.jobsNoPhotos,
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF7A8EA4),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          PageView.builder(
                            controller: _pageController,
                            physics: const PageScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics()),
                            itemCount: images.length,
                            onPageChanged: (index) =>
                                _currentImageNotifier.value = index,
                            itemBuilder: (context, index) {
                              final url = ApiConstants.resolveMediaUrl(images[index].url);
                              return GestureDetector(
                                onTap: () => showFullScreenPhotoViewer(
                                  context: context,
                                  initialIndex: index,
                                  count: images.length,
                                  imageBuilder: (ctx, i) =>
                                      CachedNetworkImage(
                                    imageUrl: ApiConstants.resolveMediaUrl(images[i].url),
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ImageFiltered(
                                      imageFilter: ui.ImageFilter.blur(
                                          sigmaX: 18, sigmaY: 18),
                                      child: CachedNetworkImage(
                                        imageUrl: url,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 200,
                                        errorWidget: (_, __, ___) =>
                                            const ColoredBox(
                                                color: Color(0xFFDDE8F5)),
                                      ),
                                    ),
                                    ColoredBox(
                                        color:
                                            Colors.black.withOpacity(0.18)),
                                    CachedNetworkImage(
                                      imageUrl: url,
                                      fit: BoxFit.contain,
                                      memCacheWidth: 800,
                                      fadeInDuration: Duration.zero,
                                      fadeOutDuration: Duration.zero,
                                      placeholderFadeInDuration:
                                          Duration.zero,
                                      placeholder: (_, __) => const Center(
                                        child: SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white70),
                                        ),
                                      ),
                                      errorWidget: (_, __, ___) =>
                                          const Center(
                                        child: Icon(
                                            Icons.broken_image_outlined,
                                            color: Colors.white54,
                                            size: 40),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          if (images.length > 1)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 12,
                              child: ValueListenableBuilder<int>(
                                valueListenable: _currentImageNotifier,
                                builder: (context, currentIndex, _) {
                                  return Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: List.generate(
                                      images.length,
                                      (index) => AnimatedContainer(
                                        duration: const Duration(
                                            milliseconds: 200),
                                        width: index == currentIndex ? 10 : 6,
                                        height: 6,
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 2.5),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: index == currentIndex
                                              ? Colors.white
                                              : Colors.white
                                                  .withOpacity(0.55),
                                          border: index == currentIndex
                                              ? null
                                              : Border.all(
                                                  color: const Color(
                                                      0xFF2E6DA4),
                                                  width: 1,
                                                ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListingAuthorRow(
                          ownerId: widget.job.ownerId,
                          ownerName: widget.job.ownerName,
                          ownerAvatarUrl: widget.job.ownerAvatarUrl,
                        ),
                        const SizedBox(height: 10),
                        ListingTextSection(
                          title: widget.job.title,
                          description: widget.job.description,
                          originalTitle: widget.job.originalTitle,
                          originalDescription: widget.job.originalDescription,
                          showOriginal: widget.job.showOriginal,
                          titleStyle: AdaptiveFonts.soraLike(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1E3552),
                          ),
                          descriptionStyle: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            height: 1.6,
                            color: const Color(0xFF5E748C),
                          ),
                          spacingBetween: 35,
                          titleOverflow: TextOverflow.visible,
                          descriptionOverflow: TextOverflow.visible,
                        ),
                        const SizedBox(height: 35),
                        Center(
                          child: SizedBox(
                            width: MediaQuery.of(context).size.width * 0.9,
                            height: 187,
                            child: _buildJobLocationMap(context),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Icon(
                              Icons.location_on,
                              size: 14,
                              color: Color(0xFF9E9E9E),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _compactLocation(widget.job.location),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 14,
                                  color: const Color(0xFF9E9E9E),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (widget.job.isMine)
                              const SizedBox.shrink()
                            else
                              FutureBuilder<_RouteData?>(
                                future: _routeFuture,
                                builder: (context, snapshot) {
                                  return Text(
                                    _distanceEtaLabel(
                                      distanceKm,
                                      etaMin,
                                      routeData: snapshot.data,
                                    ),
                                    style: AdaptiveFonts.soraLike(
                                      fontSize: 14,
                                      color: const Color(0xFF9E9E9E),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        _buildPriceRow(),
                        const SizedBox(height: 15),
                        _buildPaymentTypeRow(),
                        _buildPhoneRow(),
                        const SizedBox(height: 15),
                        _buildPublicationRow(),
                        const SizedBox(height: 20),
                        Text(
                          AppLocalizations.of(context)!.jobsSkillsLabel,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF7A8EA4),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children:
                              (widget.job.skills.isNotEmpty
                                      ? widget.job.skills
                                      : const [
                                          'plumbing',
                                          'repairing',
                                          'manual labor',
                                          'troubleshooting',
                                          'sealing',
                                          'pipe fitting',
                                        ])
                                  .map(
                                    (skill) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F1FA),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        skill,
                                        style: AdaptiveFonts.soraLike(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF2E6DA4),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
                        const SizedBox(height: 50),
                        const SizedBox(height: 18),
                        CommentThreadSection(
                          comments: widget.interactions
                              .where((i) => i.interactionType == JobInteractionType.comment)
                              .map(_jobInteractionToMap)
                              .toList(growable: false),
                          ownerUserId: widget.job.ownerId,
                          currentUserId: () {
                            final s = context.read<AuthBloc>().state;
                            return s is AuthAuthenticated ? s.user.id.toString() : null;
                          }(),
                          currentLocale: Localizations.localeOf(context).languageCode,
                          isLoading: widget.isApplying,
                          error: null,
                          onSendTopLevel: (msg) => _sendTopLevelJobComment(context, msg),
                          onSendReply: (interactionId, message, {parentReplyId}) =>
                              _sendJobReply(context, interactionId, message, parentReplyId: parentReplyId),
                          onRetry: null,
                        ),
                        const SizedBox(height: 110),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 14,
            child: SafeArea(
              bottom: false,
              child: _buildStickyBackButton(context),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildStickyBottomActions(),
          ),
          _buildBackSwipeHotZone(),
        ],
      ),
      ),
    );
  }

  Widget _buildStickyBottomActions() {
    if (widget.job.isMine) {
      return const SizedBox.shrink();
    }

    final hasPhone = widget.job.contactPhoneMode != 'none' &&
        (widget.job.resolvedPhoneNumber ?? '').trim().isNotEmpty;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (hasPhone) ...[
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final url = Uri.parse('tel:${widget.job.resolvedPhoneNumber!.trim()}');
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url);
                      }
                    },
                    icon: const Icon(Icons.phone_rounded, size: 20, color: Color(0xFF2E6DA4)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF2E6DA4),
                      side: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        AppLocalizations.of(context)!.commonCall,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 1,
              child: FractionallySizedBox(
                alignment: Alignment.centerRight,
                widthFactor: hasPhone ? 1.0 : 0.5,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: widget.onActionsTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E6DA4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.isApplying
                            ? AppLocalizations.of(context)!.commonSending
                            : AppLocalizations.of(context)!.jobsActionsTitle,
                        maxLines: 1,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractionsSection() {
    final comments = widget.interactions
        .where((i) => i.interactionType == JobInteractionType.comment)
        .toList(growable: false);

    return KeyedSubtree(
      key: _interactionsSectionKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                AppLocalizations.of(context)!.jobsCommentsTitle,
                style: AdaptiveFonts.soraLike(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
              if (comments.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${comments.length}',
                    style: AdaptiveFonts.soraLike(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2E6DA4),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (comments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                AppLocalizations.of(context)!.jobsNoCommentsYet,
                style: AdaptiveFonts.soraLike(
                  fontSize: 14,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            )
          else
            ...comments.map(_buildInteractionItem),
        ],
      ),
    );
  }

  Widget _buildInteractionsFilterRow() {
    final l10n = AppLocalizations.of(context)!;
    final allCount = widget.interactions.length;
    final questionsCount = _interactionsQuestionsCount;
    final proposalsCount = _interactionsProposalsCount;
    final responsesCount = _interactionsResponsesCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilterChip(_InteractionsFilter.all, l10n.jobsFilterAll(allCount)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildFilterChip(
              _InteractionsFilter.question,
              l10n.jobsFilterComments(questionsCount),
            ),
            _buildFilterChip(
              _InteractionsFilter.proposal,
              l10n.jobsFilterProposals(proposalsCount),
            ),
            _buildFilterChip(
              _InteractionsFilter.response,
              l10n.jobsFilterResponses(responsesCount),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterChip(_InteractionsFilter filter, String label) {
    final isSelected = _selectedInteractionsFilter == filter;
    return ChoiceChip(
      label: Text(
        label,
        style: AdaptiveFonts.soraLike(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isSelected ? Colors.white : const Color(0xFF2E6DA4),
        ),
      ),
      selected: isSelected,
      onSelected: (_) {
        if (isSelected) {
          return;
        }
        setState(() {
          _selectedInteractionsFilter = filter;
          _recomputeInteractionsCache();
        });
      },
      selectedColor: const Color(0xFF2E6DA4),
      backgroundColor: Colors.white,
      showCheckmark: false,
      side: const BorderSide(color: Color(0xFF2E6DA4)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -1, vertical: -2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    );
  }

  void _recomputeInteractionsCache() {
    var questions = 0;
    var proposals = 0;
    var responses = 0;

    for (final interaction in widget.interactions) {
      switch (interaction.interactionType) {
        case JobInteractionType.comment:
          questions++;
          break;
        case JobInteractionType.proposal:
          proposals++;
          break;
        case JobInteractionType.response:
          responses++;
          break;
      }
    }

    _interactionsQuestionsCount = questions;
    _interactionsProposalsCount = proposals;
    _interactionsResponsesCount = responses;
    _visibleInteractions = _filteredInteractions();
  }

  List<JobInteraction> _filteredInteractions() {
    if (!widget.job.isMine || !_showAllInteractionsForAuthor) {
      return widget.interactions
          .where(
            (item) => item.interactionType == JobInteractionType.comment,
          )
          .toList(growable: false);
    }

    switch (_selectedInteractionsFilter) {
      case _InteractionsFilter.all:
        return widget.interactions;
      case _InteractionsFilter.question:
        return widget.interactions
            .where(
              (item) => item.interactionType == JobInteractionType.comment,
            )
            .toList(growable: false);
      case _InteractionsFilter.proposal:
        return widget.interactions
            .where(
              (item) => item.interactionType == JobInteractionType.proposal,
            )
            .toList(growable: false);
      case _InteractionsFilter.response:
        return widget.interactions
            .where(
              (item) => item.interactionType == JobInteractionType.response,
            )
            .toList(growable: false);
    }
  }

  Widget _buildInteractionItem(JobInteraction interaction) {
    final authorName = (interaction.authorName).trim();
    final displayName = authorName.isEmpty ? AppLocalizations.of(context)!.commonUser : authorName;
    final initials = displayName
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();
    final message = interaction.message.trim().isEmpty
        ? AppLocalizations.of(context)!.jobsNoPriceComment
        : interaction.message.trim();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEAEFF5)),
        boxShadow: [
          const BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: Color(0xFFE8F1FA),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatDate(interaction.createdAt),
                      style: AdaptiveFonts.soraLike(
                        fontSize: 11,
                        color: const Color(0xFF7A8EA4),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 14,
                    height: 1.5,
                    color: const Color(0xFF3A4F64),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecisionActionButton({
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    required Color backgroundColor,
  }) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(
          label,
          style: AdaptiveFonts.soraLike(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.1,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          minimumSize: const Size(102, 38),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildThreadedReplies(
    BuildContext context,
    JobInteraction interaction,
  ) {
    final replies = _collectThreadReplies(interaction);
    final byParent = <String?, List<_InteractionThreadReply>>{};
    for (final reply in replies) {
      byParent
          .putIfAbsent(reply.parentReplyId, () => <_InteractionThreadReply>[])
          .add(reply);
    }

    for (final bucket in byParent.values) {
      bucket.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    final roots = byParent[null] ?? const <_InteractionThreadReply>[];
    final rootExpanded = _expandedRootReplyInteractionIds.contains(
      interaction.id,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: () {
            setState(() {
              if (rootExpanded) {
                _expandedRootReplyInteractionIds.remove(interaction.id);
              } else {
                _expandedRootReplyInteractionIds.add(interaction.id);
              }
            });
          },
          style: TextButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            minimumSize: const Size(0, 24),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            foregroundColor: const Color(0xFF2E6DA4),
          ),
          child: Text(
            rootExpanded
                ? AppLocalizations.of(context)!.jobsHideReplies
                : AppLocalizations.of(context)!.jobsRepliesCount(roots.length),
            style: AdaptiveFonts.soraLike(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (rootExpanded)
          ...roots.map(
            (reply) => _buildReplyThreadNode(
              context: context,
              interaction: interaction,
              node: reply,
              byParent: byParent,
              depth: 0,
            ),
          ),
      ],
    );
  }

  Widget _buildReplyThreadNode({
    required BuildContext context,
    required JobInteraction interaction,
    required _InteractionThreadReply node,
    required Map<String?, List<_InteractionThreadReply>> byParent,
    required int depth,
  }) {
    final children = byParent[node.id] ?? const <_InteractionThreadReply>[];
    final level = depth > 8 ? 8 : depth;
    final leftPadding = level * 12.0;
    final canReply = _canReplyToInteraction(interaction);
    final nodeKey = '${interaction.id}:${node.id}';
    final isExpanded = _expandedReplyNodeKeys.contains(nodeKey);
    final isAuthorReply =
        node.replyToName.trim().toLowerCase() ==
        widget.job.ownerName.trim().toLowerCase();

    return Padding(
      padding: EdgeInsets.only(left: leftPadding, bottom: 8),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: depth == 0
              ? null
              : const Border(
                  left: BorderSide(color: Color(0xFFD7E3F5), width: 1),
                ),
        ),
        padding: EdgeInsets.only(left: depth == 0 ? 0 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE1E9F5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            node.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2E6DA4),
                            ),
                          ),
                        ),
                        if (isAuthorReply) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFFB9D6FF),
                              ),
                            ),
                            child: Text(
                              AppLocalizations.of(context)!.jobsAuthorBadge,
                              style: AdaptiveFonts.soraLike(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2E6DA4),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _formatDate(node.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 10,
                              color: const Color(0xFF8C8C8C),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      node.message,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        height: 1.35,
                        color: const Color(0xFF2E2E2E),
                      ),
                    ),
                    if (canReply) ...[
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            onPressed: () => _openInlineReplyComposer(
                              interaction,
                              parentReplyId: node.id,
                            ),
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 16,
                            ),
                            tooltip: AppLocalizations.of(context)!.chatActivityReplyTooltip,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ],
                    if (_isInlineComposerVisibleFor(
                      interaction,
                      parentReplyId: node.id,
                    )) ...[
                      const SizedBox(height: 6),
                      _buildInlineReplyComposer(
                        interaction,
                        replyToName: node.replyToName,
                      ),
                    ],
                    if (children.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (isExpanded) {
                              _expandedReplyNodeKeys.remove(nodeKey);
                            } else {
                              _expandedReplyNodeKeys.add(nodeKey);
                            }
                          });
                        },
                        style: TextButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(0, 24),
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          foregroundColor: const Color(0xFF2E6DA4),
                        ),
                        child: Text(
                          isExpanded
                              ? AppLocalizations.of(context)!.jobsHideReplies
                              : AppLocalizations.of(context)!.jobsRepliesCount(children.length),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isExpanded)
                        ...children.map(
                          (child) => _buildReplyThreadNode(
                            context: context,
                            interaction: interaction,
                            node: child,
                            byParent: byParent,
                            depth: depth + 1,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openInlineReplyComposer(
    JobInteraction interaction, {
    String? parentReplyId,
  }) {
    setState(() {
      _activeReplyInteractionId = interaction.id;
      _activeReplyParentReplyId = parentReplyId;
      _inlineReplyController.clear();
    });
  }

  bool _isInlineComposerVisibleFor(
    JobInteraction interaction, {
    required String? parentReplyId,
  }) {
    return _activeReplyInteractionId == interaction.id &&
        _activeReplyParentReplyId == parentReplyId;
  }

  Widget _buildInlineReplyComposer(
    JobInteraction interaction, {
    String? replyToName,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD9E2EF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inlineReplyController,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: replyToName == null
                    ? AppLocalizations.of(context)!.jobsWriteReplyHint
                    : AppLocalizations.of(context)!.jobsReplyToHint(replyToName),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _sendInlineReply(interaction),
            icon: const Icon(Icons.send_rounded, size: 18),
            tooltip: AppLocalizations.of(context)!.commonSend,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  void _sendInlineReply(JobInteraction interaction) {
    final message = _inlineReplyController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorEnterMessage)));
      return;
    }

    final parentReplyId = _activeReplyParentReplyId;
    _inlineReplyController.clear();
    setState(() {
      _activeReplyInteractionId = null;
      _activeReplyParentReplyId = null;
    });

    context.read<JobDetailsBloc>().add(
      ReplyToInteraction(
        interactionId: interaction.id,
        message: message,
        parentReplyId: parentReplyId,
      ),
    );
  }

  List<_InteractionThreadReply> _collectThreadReplies(
    JobInteraction interaction,
  ) {
    final items = <_InteractionThreadReply>[];
    for (final reply in interaction.replies) {
      final text = reply.message.trim();
      if (text.isEmpty) {
        continue;
      }

      final isFromInteractionAuthor =
          reply.userId.trim() == interaction.userId.trim();
      final authorLabel =
          (reply.authorName != null && reply.authorName!.trim().isNotEmpty)
          ? reply.authorName!.trim()
          : interaction.authorName;
      final isMyReply = widget.job.isMine
          ? !isFromInteractionAuthor
          : isFromInteractionAuthor;

      items.add(
        _InteractionThreadReply(
          id: reply.id.isEmpty
              ? 'reply_${reply.createdAt.microsecondsSinceEpoch}'
              : reply.id,
          parentReplyId:
              (reply.parentReplyId == null ||
                  reply.parentReplyId!.trim().isEmpty)
              ? null
              : reply.parentReplyId!.trim(),
          message: text,
          createdAt: reply.createdAt,
          label: isMyReply ? AppLocalizations.of(context)!.jobsYourReply : authorLabel,
          replyToName:
              (reply.authorName != null && reply.authorName!.trim().isNotEmpty)
              ? reply.authorName!.trim()
              : interaction.authorName,
        ),
      );
    }

    if (interaction.replies.isEmpty &&
        interaction.replyMessage != null &&
        interaction.replyMessage!.trim().isNotEmpty) {
      items.add(
        _InteractionThreadReply(
          id: 'legacy_${interaction.id}',
          parentReplyId: null,
          message: interaction.replyMessage!.trim(),
          createdAt: interaction.repliedAt ?? interaction.createdAt,
          label: interaction.authorName,
          replyToName: interaction.authorName,
        ),
      );
    }

    final merged = <String, _InteractionThreadReply>{};
    for (final item in items) {
      final key = item.id.startsWith('reply_') || item.id.startsWith('legacy_')
          ? '${item.parentReplyId ?? ''}|${item.message.toLowerCase()}|${item.createdAt.toUtc().millisecondsSinceEpoch ~/ 60000}'
          : item.id;
      merged[key] = item;
    }

    return merged.values.toList(growable: false);
  }

  Widget _buildPriceRow() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.commonPriceLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F1FA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              (widget.job.price == 0 || widget.job.isNegotiable)
                  ? 'Договорная'
                  : widget.job.price.toCurrency(context, from: widget.job.currency),
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentTypeRow() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.jobsPaymentTypeLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Text(
            _paymentTypeLabel(widget.job.paymentType),
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E3552),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneRow() {
    if (!widget.job.isMine || widget.job.resolvedPhoneNumber == null || widget.job.resolvedPhoneNumber!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Контактный номер',
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            Text(
              widget.job.resolvedPhoneNumber!,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E3552),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _paymentTypeLabel(String paymentType) {
    final l10n = AppLocalizations.of(context)!;
    switch (paymentType.trim().toLowerCase()) {
      case 'hourly':
        return l10n.jobsPaymentHourly;
      case 'daily':
        return l10n.jobsPaymentDaily;
      case 'weekly':
        return l10n.jobsPaymentWeekly;
      case 'monthly':
        return l10n.jobsPaymentMonthly;
      case 'piecework':
        return l10n.jobsPaymentPiecework;
      default:
        return l10n.jobsPaymentFixed;
    }
  }

  Widget _buildPublicationRow() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.commonPublicationDate,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Text(
            _formatDate(widget.job.createdAt),
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E3552),
            ),
          ),
        ],
      ),
    );
  }

  String _formatPrice(double value) {
    return _priceFormat.format(value.round());
  }

  String _formatDate(DateTime date) {
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    final hh = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$mm.$dd.$yyyy $hh:$min';
  }

  Color _statusBadgeColor(String status) {
    switch (status.toUpperCase()) {
      case 'REPLIED':
        return const Color(0xFF3498DB);
      case 'CONFIRMED':
        return const Color(0xFF43B86D);
      case 'REJECTED':
        return const Color(0xFFE74C3C);
      default:
        return const Color(0xFF95A5A6);
    }
  }

  String _statusLabel(String status) {
    final l10n = AppLocalizations.of(context)!;
    switch (status.toUpperCase()) {
      case 'REPLIED':
        return l10n.jobsStatusReplied;
      case 'CONFIRMED':
        return l10n.jobsStatusConfirmed;
      case 'REJECTED':
        return l10n.jobsStatusRejected;
      default:
        return l10n.jobsStatusPending;
    }
  }

  Widget _buildJobLocationMap(BuildContext context) {
    if (!_mapReadyAfterFirstFrame) {
      return _buildMapLoadingPlaceholder();
    }

    final jobLat = widget.job.latitude;
    final jobLon = widget.job.longitude;

    if (jobLat == null || jobLon == null) {
      return Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Text(AppLocalizations.of(context)!.jobsNoLocation),
      );
    }

    final jobPoint = _RoutePoint(latitude: jobLat, longitude: jobLon);

    if (widget.job.isMine) {
      final applicants = _ownerInteractionLocations();
      final points = <_RoutePoint>[
        jobPoint,
        ...applicants.map((item) => item.point),
      ];
      final routeSignature =
          'owner:${points.length}:${jobPoint.latitude.toStringAsFixed(5)},${jobPoint.longitude.toStringAsFixed(5)}';
      final mapBounds = _expandedBounds(points);
      final useYandex = _shouldUseYandexMiniMap();

      final mapWidget = useYandex
          ? yandex.YandexMap(
              key: ValueKey('yandex-owner-$routeSignature'),
              onMapCreated: (controller) {
                Future<void>.delayed(
                  const Duration(milliseconds: 260),
                  () => _scheduleYandexFit(controller, points),
                );
              },
              onCameraPositionChanged: (cameraPosition, _, __) {
                _updateMiniMapPinBucket(cameraPosition.zoom);
              },
              logoAlignment: const yandex.MapAlignment(
                horizontal: yandex.HorizontalAlignment.left,
                vertical: yandex.VerticalAlignment.bottom,
              ),
              onMapTap: (_) => _openJobOnMap(context),
              mapObjects: _buildYandexOwnerObjects(
                jobPoint: jobPoint,
                applicants: applicants,
              ),
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
              cameraBounds: yandex.CameraBounds(
                minZoom: 2,
                maxZoom: 18,
                latLngBounds: yandex.BoundingBox(
                  northEast: yandex.Point(
                    latitude: mapBounds.maxLat,
                    longitude: mapBounds.maxLon,
                  ),
                  southWest: yandex.Point(
                    latitude: mapBounds.minLat,
                    longitude: mapBounds.minLon,
                  ),
                ),
              ),
              zoomGesturesEnabled: true,
              scrollGesturesEnabled: true,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
            )
          : GoogleMap(
              key: ValueKey('google-owner-$routeSignature-${getIt<AppSettingsService>().schematicMiniMaps ? 'normal' : _miniMapType.name}'),
              mapType: getIt<AppSettingsService>().schematicMiniMaps ? MapType.normal : _miniMapType,
              initialCameraPosition: CameraPosition(
                target: LatLng(jobPoint.latitude, jobPoint.longitude),
                zoom: 15,
              ),
              onMapCreated: (controller) {
                Future<void>.delayed(
                  const Duration(milliseconds: 220),
                  () => _fitGoogleToRoute(controller, points),
                );
              },
              onCameraMove: (position) {
                _updateMiniMapPinBucket(position.zoom);
              },
              onTap: (_) => _openJobOnMap(context),
              markers: _buildGoogleOwnerMarkers(
                jobPoint: jobPoint,
                applicants: applicants,
              ),
              circles: const <Circle>{},
              cameraTargetBounds: CameraTargetBounds(
                LatLngBounds(
                  southwest: LatLng(mapBounds.minLat, mapBounds.minLon),
                  northeast: LatLng(mapBounds.maxLat, mapBounds.maxLon),
                ),
              ),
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
            );

      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            mapWidget,
            _buildMiniMapExpandButton(context),
            _buildMiniMapTypeButton(),
          ],
        ),
      );
    }

    return FutureBuilder<_RouteData?>(
      future: _routeFuture,
      builder: (context, snapshot) {
        final routeData = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting &&
            routeData == null) {
          return _buildMapLoadingPlaceholder();
        }
        final points = routeData?.points.isNotEmpty == true
            ? routeData!.points
            : <_RoutePoint>[jobPoint];
        final routeSignature =
            '${points.length}:${points.first.latitude.toStringAsFixed(5)},${points.first.longitude.toStringAsFixed(5)}:${points.last.latitude.toStringAsFixed(5)},${points.last.longitude.toStringAsFixed(5)}';
        final mapBounds = _expandedBounds(points);

        final useYandex = _shouldUseYandexMiniMap();

        final mapWidget = useYandex
            ? yandex.YandexMap(
                key: ValueKey('yandex-$routeSignature'),
                onMapCreated: (controller) {
                  Future<void>.delayed(
                    const Duration(milliseconds: 260),
                    () => _scheduleYandexFit(controller, points),
                  );
                },
                onCameraPositionChanged: (cameraPosition, _, __) {
                  _updateMiniMapPinBucket(cameraPosition.zoom);
                },
                logoAlignment: const yandex.MapAlignment(
                  horizontal: yandex.HorizontalAlignment.left,
                  vertical: yandex.VerticalAlignment.bottom,
                ),
                onMapTap: (point) => _openJobOnMap(context),
                mapObjects: _buildYandexObjects(
                  routeData: routeData,
                  jobPoint: jobPoint,
                ),
                gestureRecognizers: {
                  Factory<OneSequenceGestureRecognizer>(
                    () => EagerGestureRecognizer(),
                  ),
                },
                cameraBounds: yandex.CameraBounds(
                  minZoom: 2,
                  maxZoom: 18,
                  latLngBounds: yandex.BoundingBox(
                    northEast: yandex.Point(
                      latitude: mapBounds.maxLat,
                      longitude: mapBounds.maxLon,
                    ),
                    southWest: yandex.Point(
                      latitude: mapBounds.minLat,
                      longitude: mapBounds.minLon,
                    ),
                  ),
                ),
                zoomGesturesEnabled: true,
                scrollGesturesEnabled: true,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
              )
            : GoogleMap(
                key: ValueKey('google-$routeSignature-${getIt<AppSettingsService>().schematicMiniMaps ? 'normal' : _miniMapType.name}'),
                mapType: getIt<AppSettingsService>().schematicMiniMaps ? MapType.normal : _miniMapType,
                initialCameraPosition: CameraPosition(
                  target: LatLng(jobPoint.latitude, jobPoint.longitude),
                  zoom: 15,
                ),
                onMapCreated: (controller) {
                  Future<void>.delayed(
                    const Duration(milliseconds: 220),
                    () => _fitGoogleToRoute(controller, points),
                  );
                },
                onCameraMove: (position) {
                  _updateMiniMapPinBucket(position.zoom);
                },
                onTap: (_) => _openJobOnMap(context),
                markers: _buildGoogleMarkers(
                  routeData: routeData,
                  jobPoint: jobPoint,
                ),
                circles: _buildGoogleUserCircles(routeData),
                polylines: _buildGooglePolylines(routeData),
                cameraTargetBounds: CameraTargetBounds(
                  LatLngBounds(
                    southwest: LatLng(mapBounds.minLat, mapBounds.minLon),
                    northeast: LatLng(mapBounds.maxLat, mapBounds.maxLon),
                  ),
                ),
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
              );

        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              mapWidget,
              _buildMiniMapExpandButton(context),
              _buildMiniMapTypeButton(),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Color(0x22000000),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  List<_OwnerInteractionPoint> _ownerInteractionLocations() {
    final result = <_OwnerInteractionPoint>[];
    final dedupe = <String>{};

    for (final interaction in widget.interactions) {
      final isMapInteraction =
          interaction.interactionType == JobInteractionType.response ||
          interaction.interactionType == JobInteractionType.proposal ||
          interaction.interactionType == JobInteractionType.comment;
      if (!isMapInteraction) {
        continue;
      }

      final lat = interaction.latitude;
      final lon = interaction.longitude;
      if (lat == null || lon == null) {
        continue;
      }

      final key =
          '${interaction.interactionType.name}:${lat.toStringAsFixed(5)}:${lon.toStringAsFixed(5)}';
      if (dedupe.contains(key)) {
        continue;
      }

      dedupe.add(key);
      result.add(
        _OwnerInteractionPoint(
          point: _RoutePoint(latitude: lat, longitude: lon),
          interactionType: interaction.interactionType,
        ),
      );
    }

    return result;
  }

  Widget _buildMapLoadingPlaceholder() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: const Color(0xFFF1F5FA),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildStickyBackButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _handleBackNavigation,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: Color(0xFF1E3552),
          ),
        ),
      ),
    );
  }

  String _compactLocation(String raw) {
    final parts = raw
        .split(RegExp(r'[,;]'))
        .map(_normalizeLocationToken)
        .where((e) => e.isNotEmpty)
        .where((e) => !_isNoiseLocationToken(e))
        .toList();

    final uniqueParts = <String>[];
    for (final part in parts) {
      if (!uniqueParts.contains(part)) {
        uniqueParts.add(part);
      }
    }

    if (uniqueParts.length >= 2) {
      return '${uniqueParts[0]}, ${uniqueParts[1]}';
    }
    if (uniqueParts.length == 1) return uniqueParts.first;

    final fallback = _normalizeLocationToken(raw);
    if (fallback.isNotEmpty && !_isNoiseLocationToken(fallback)) {
      return fallback;
    }

    return '';
  }

  String _normalizeLocationToken(String token) {
    var value = token.trim();
    if (value.isEmpty) return '';

    value = value
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(
          RegExp(r'^\s*[A-Z0-9]{4,10}\+[A-Z0-9]{2,4}\s*', caseSensitive: false),
          '',
        );

    value = value.replaceAll(
      RegExp(r'\b(tuman|tumani)\b', caseSensitive: false),
      'district',
    );

    return value.trim();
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

  String _distanceEtaLabel(
    double? distanceKm,
    int? etaMin, {
    _RouteData? routeData,
  }) {
    final distanceText = routeData?.routeDistanceText;
    final etaText = routeData?.etaWithTrafficText;
    if (distanceText != null && distanceText.isNotEmpty) {
      if (etaText != null && etaText.isNotEmpty) {
        return '$distanceText ~ $etaText';
      }
      return distanceText;
    }

    if (distanceKm == null || etaMin == null) {
      return AppLocalizations.of(context)!.routeSummaryPlaceholder;
    }
    return AppLocalizations.of(context)!.routeSummary(
      distanceKm.toStringAsFixed(distanceKm < 10 ? 1 : 0),
      etaMin.toString(),
    );
  }

  ({double lat, double lon})? _jobCoordinates(Job job) {
    final lat = job.latitude;
    final lon = job.longitude;
    if (lat == null || lon == null) {
      return null;
    }
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      return null;
    }
    return (lat: lat, lon: lon);
  }

  Future<void> _openJobOnMap(BuildContext context) async {
    if (_isOpeningSimilarJobsMap) {
      return;
    }

    final currentCoords = _jobCoordinates(widget.job);
    if (currentCoords == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.servicesNoMapCoords)),
      );
      return;
    }

    setState(() {
      _isOpeningSimilarJobsMap = true;
    });

    try {
      final categoryId = widget.job.categoryId.trim();
      final fetched = await getIt<GetSimilarJobsUseCase>()(widget.job.id).then((r) => r.fold((_) => <Job>[], (v) => v));

      final currentJob = widget.job;
      final points = <Map<String, dynamic>>[
        {
          'id': 'job-current-${currentJob.id}',
          'type': 'job',
          'isCurrent': true,
          'title': currentJob.title.trim().isEmpty ? AppLocalizations.of(context)!.serviceCurrentListingTitle : currentJob.title,
          'description': currentJob.description,
          'imageUrl': currentJob.images.isNotEmpty ? currentJob.images.first.url : null,
          'price': currentJob.price,
          'currency': currentJob.currency,
          'authorName': currentJob.ownerName,
          'lat': currentCoords.lat,
          'lon': currentCoords.lon,
        },
      ];

      final seen = <String>{
        'job:${currentCoords.lat.toStringAsFixed(5)}:${currentCoords.lon.toStringAsFixed(5)}',
      };

      void appendJobs(Iterable<Job> candidates) {
        for (final candidate in candidates) {
          if (candidate.id == widget.job.id) {
            continue;
          }

          final coords = _jobCoordinates(candidate);
          if (coords == null) {
            continue;
          }

          final dedupeKey =
              'job:${coords.lat.toStringAsFixed(5)}:${coords.lon.toStringAsFixed(5)}';
          if (seen.contains(dedupeKey)) {
            continue;
          }
          seen.add(dedupeKey);

          points.add({
            'id': 'job-${candidate.id}',
            'type': 'job',
            'isCurrent': false,
            'title': candidate.title.trim().isEmpty ? 'Similar listing' : candidate.title,
            'description': candidate.description,
            'imageUrl': candidate.images.isNotEmpty ? candidate.images.first.url : null,
            'price': candidate.price,
            'currency': candidate.currency,
            'authorName': candidate.ownerName,
            'lat': coords.lat,
            'lon': coords.lon,
          });
        }
      }

      appendJobs(fetched);
      if (points.length <= 1) {
        final fallback = await getIt<GetJobsUseCase>()(
          GetJobsParams(categoryId: categoryId.isEmpty ? null : categoryId),
        ).then((r) => r.fold((_) => <Job>[], (v) => v));
        appendJobs(fallback);
      }

      if (!mounted) {
        return;
      }

      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => MapPage(
            initialLatitude: currentCoords.lat,
            initialLongitude: currentCoords.lon,
            interactionPoints: points,
            showInteractionPointsOnly: true,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.jobsMapOpenError)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningSimilarJobsMap = false;
        });
      }
    }
  }

  Future<void> _sendTopLevelJobComment(BuildContext context, String comment) async {
    if (comment.trim().isEmpty) return;
    if (widget.isApplying) throw Exception('A job application is currently being submitted. Please try again.');
    final currentLocation = _currentUserLocation();
    final result = await getIt<ApplyForJobUseCase>()(
      ApplyForJobParams(
        jobId: widget.job.id,
        message: comment.trim(),
        expectedPrice: null,
        interactionType: 'comment',
        latitude: currentLocation?.latitude,
        longitude: currentLocation?.longitude,
      ),
    );
    result.fold(
      (failure) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.toString())),
        );
        throw Exception(failure.toString());
      },
      (_) {
        if (!mounted) return;
        context.read<JobDetailsBloc>().add(RefreshJobInteractions(jobId: widget.job.id));
      },
    );
  }

  Future<void> _sendJobReply(
    BuildContext context,
    String interactionId,
    String message, {
    String? parentReplyId,
  }) async {
    try {
      final result = await getIt<ReplyToInteractionUseCase>()(
        ReplyToInteractionParams(
          interactionId: interactionId,
          message: message,
          parentReplyId: parentReplyId,
        ),
      );
      result.fold(
        (failure) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(failure.toString())),
          );
          throw Exception(failure.toString());
        },
        (_) {
          if (!mounted) return;
          context.read<JobDetailsBloc>().add(RefreshJobInteractions(jobId: widget.job.id));
        },
      );
    } catch (e) {
      rethrow;
    }
  }

  Map<String, dynamic> _jobInteractionToMap(JobInteraction i) {
    return {
      'id': i.id,
      'userId': i.userId,
      'authorName': i.authorName,
      'message': i.message,
      'originalMessage': i.originalMessage,
      'originalLanguage': i.originalLanguage,
      'createdAt': i.createdAt.toIso8601String(),
      'interactionType': 'comment',
      'replies': i.replies.map((r) => {
        'id': r.id,
        'parentReplyId': r.parentReplyId,
        'userId': r.userId,
        'authorName': r.authorName ?? '',
        'message': r.message,
        'originalMessage': r.originalMessage,
        'originalLanguage': r.originalLanguage,
        'createdAt': r.createdAt.toIso8601String(),
      }).toList(),
    };
  }



  Set<Marker> _buildGoogleMarkers({
    required _RouteData? routeData,
    required _RoutePoint jobPoint,
  }) {
    final markers = <Marker>{};
    final jobIcon = _googleJobMarkerIcon;
    if (jobIcon != null) {
      markers.add(
        Marker(
          markerId: MarkerId('job-${widget.job.id}'),
          position: LatLng(jobPoint.latitude, jobPoint.longitude),
          // TODO(l10n): InfoWindow titles cannot access BuildContext easily
          infoWindow: const InfoWindow(title: 'Job'),
          icon: jobIcon,
        ),
      );
    }

    final fallbackUser = _currentUserLocation();
    final user = routeData?.userPoint ??
      (fallbackUser == null
        ? null
        : _RoutePoint(
          latitude: fallbackUser.latitude,
          longitude: fallbackUser.longitude,
          ));
    final userIcon = _googleUserMarkerIcon;
    if (user != null && userIcon != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('user-location'),
          position: LatLng(user.latitude, user.longitude),
          // TODO(l10n): InfoWindow titles cannot access BuildContext easily
          infoWindow: const InfoWindow(title: 'You'),
          icon: userIcon,
          anchor: const Offset(0.5, 0.5),
          zIndexInt: 4,
        ),
      );
    }

    return markers;
  }

  Set<Circle> _buildGoogleUserCircles(_RouteData? routeData) {
    final fallbackUser = _currentUserLocation();
    final user = routeData?.userPoint ??
        (fallbackUser == null
            ? null
            : _RoutePoint(
                latitude: fallbackUser.latitude,
                longitude: fallbackUser.longitude,
              ));
    if (user == null) {
      return const <Circle>{};
    }

    return {
      Circle(
        circleId: const CircleId('user_location_circle'),
        center: LatLng(user.latitude, user.longitude),
        radius: 50,
        fillColor: const Color(0xFF2E6DA4).withValues(alpha: 0.1),
        strokeColor: const Color(0xFF2E6DA4).withValues(alpha: 0.3),
        strokeWidth: 1,
      ),
    };
  }

  Set<Marker> _buildGoogleOwnerMarkers({
    required _RoutePoint jobPoint,
    required List<_OwnerInteractionPoint> applicants,
  }) {
    final markers = <Marker>{};
    final jobIcon = _googleJobMarkerIcon;
    if (jobIcon != null) {
      markers.add(
        Marker(
          markerId: MarkerId('job-owner-${widget.job.id}'),
          position: LatLng(jobPoint.latitude, jobPoint.longitude),
          // TODO(l10n): InfoWindow titles cannot access BuildContext easily
          infoWindow: const InfoWindow(title: 'Job location'),
          zIndexInt: 3,
          icon: jobIcon,
        ),
      );
    }

    for (var i = 0; i < applicants.length; i++) {
      final item = applicants[i];
      final point = item.point;
      final icon = _googleOwnerInteractionIcon(item.interactionType);
      if (icon == null) {
        continue;
      }
      markers.add(
        Marker(
          markerId: MarkerId('applicant-${item.interactionType.name}-$i'),
          position: LatLng(point.latitude, point.longitude),
          infoWindow: InfoWindow(
            title: '${_interactionTypeLabel(item.interactionType)} ${i + 1}',
          ),
          zIndexInt: 2,
          icon: icon,
        ),
      );
    }

    return markers;
  }

  Set<Polyline> _buildGooglePolylines(_RouteData? routeData) {
    final points = _optimizeRoutePoints(
      routeData?.points ?? const <_RoutePoint>[],
      maxPoints: 220,
    );
    if (points.length < 2) return <Polyline>{};

    return {
      Polyline(
        polylineId: const PolylineId('user_to_job_route'),
        points: points
            .map((p) => LatLng(p.latitude, p.longitude))
            .toList(growable: false),
        color: const Color(0xFF2E6DA4),
        width: 5,
      ),
    };
  }

  List<yandex.MapObject> _buildYandexObjects({
    required _RouteData? routeData,
    required _RoutePoint jobPoint,
  }) {
    final objects = <yandex.MapObject>[
      yandex.PlacemarkMapObject(
        mapId: yandex.MapObjectId('job_${widget.job.id}'),
        opacity: 1,
        zIndex: 2,
        icon: _yandexPinIcons?.jobIcon,
        point: yandex.Point(
          latitude: jobPoint.latitude,
          longitude: jobPoint.longitude,
        ),
        text: const yandex.PlacemarkText(
          text: 'Job',
          style: yandex.PlacemarkTextStyle(
            size: 12,
            color: Color(0xFF2E6DA4),
            outlineColor: Colors.white,
            placement: yandex.TextStylePlacement.top,
          ),
        ),
      ),
    ];

    final fallbackUser = _currentUserLocation();
    final user = routeData?.userPoint ??
      (fallbackUser == null
        ? null
        : _RoutePoint(
          latitude: fallbackUser.latitude,
          longitude: fallbackUser.longitude,
          ));
    if (user != null) {
      objects.add(
        yandex.PlacemarkMapObject(
          mapId: const yandex.MapObjectId('user_location_route_dot'),
          opacity: 1,
          zIndex: 4,
          icon: _yandexPinIcons?.userIcon,
          point: yandex.Point(
            latitude: user.latitude,
            longitude: user.longitude,
          ),
        ),
      );
      objects.add(
        yandex.CircleMapObject(
          mapId: const yandex.MapObjectId('user_location_route_circle'),
          circle: yandex.Circle(
            center: yandex.Point(latitude: user.latitude, longitude: user.longitude),
            radius: 50,
          ),
          fillColor: const Color(0xFF2E6DA4).withValues(alpha: 0.1),
          strokeColor: const Color(0xFF2E6DA4).withValues(alpha: 0.3),
          strokeWidth: 1,
        ),
      );
    }

    final optimizedRoutePoints = _optimizeRoutePoints(
      routeData?.points ?? const <_RoutePoint>[],
      maxPoints: 220,
    );
    if (optimizedRoutePoints.length >= 2) {
      objects.add(
        yandex.PolylineMapObject(
          mapId: const yandex.MapObjectId('user_to_job_route'),
          polyline: yandex.Polyline(
            points: optimizedRoutePoints
                .map(
                  (p) => yandex.Point(
                    latitude: p.latitude,
                    longitude: p.longitude,
                  ),
                )
                .toList(growable: false),
          ),
          strokeColor: const Color(0xFF2E6DA4),
          strokeWidth: 4,
        ),
      );
    }

    return objects;
  }

  List<yandex.MapObject> _buildYandexOwnerObjects({
    required _RoutePoint jobPoint,
    required List<_OwnerInteractionPoint> applicants,
  }) {
    final objects = <yandex.MapObject>[
      yandex.PlacemarkMapObject(
        mapId: yandex.MapObjectId('job_owner_${widget.job.id}'),
        opacity: 1,
        zIndex: 4,
        icon: _yandexPinIcons?.jobIcon,
        point: yandex.Point(
          latitude: jobPoint.latitude,
          longitude: jobPoint.longitude,
        ),
        text: const yandex.PlacemarkText(
          text: 'Job',
          style: yandex.PlacemarkTextStyle(
            size: 12,
            color: Color(0xFF2E6DA4),
            outlineColor: Colors.white,
            placement: yandex.TextStylePlacement.top,
          ),
        ),
      ),
    ];

    for (var i = 0; i < applicants.length; i++) {
      final item = applicants[i];
      final point = item.point;
      objects.add(
        yandex.PlacemarkMapObject(
          mapId: yandex.MapObjectId(
            'applicant_${item.interactionType.name}_$i',
          ),
          opacity: 1,
          zIndex: 2,
          icon: _yandexOwnerInteractionIcon(item.interactionType),
          point: yandex.Point(
            latitude: point.latitude,
            longitude: point.longitude,
          ),
          text: yandex.PlacemarkText(
            text: _interactionTypeLabel(item.interactionType),
            style: const yandex.PlacemarkTextStyle(
              size: 10,
              color: Color(0xFF6D6D6D),
              outlineColor: Colors.white,
              placement: yandex.TextStylePlacement.bottom,
            ),
          ),
        ),
      );
    }

    final user = _currentUserLocation();
    if (user != null) {
      objects.add(
        yandex.PlacemarkMapObject(
          mapId: const yandex.MapObjectId('owner_user_location_route_dot'),
          opacity: 1,
          zIndex: 4,
          icon: _yandexPinIcons?.userIcon,
          point: yandex.Point(
            latitude: user.latitude,
            longitude: user.longitude,
          ),
        ),
      );
      objects.add(
        yandex.CircleMapObject(
          mapId: const yandex.MapObjectId('owner_user_location_route_circle'),
          circle: yandex.Circle(
            center: yandex.Point(latitude: user.latitude, longitude: user.longitude),
            radius: 50,
          ),
          fillColor: const Color(0xFF2E6DA4).withValues(alpha: 0.1),
          strokeColor: const Color(0xFF2E6DA4).withValues(alpha: 0.3),
          strokeWidth: 1,
        ),
      );
    }

    return objects;
  }

  Future<void> _scheduleYandexFit(
    yandex.YandexMapController controller,
    List<_RoutePoint> points,
  ) async {
    if (!_yandexPluginAvailable) return;
    try {
      await _fitYandexToRoute(controller, points);
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _yandexPluginAvailable = false;
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _yandexPluginAvailable = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yandexPluginAvailable = false;
      });
    }
  }

  Future<void> _fitGoogleToRoute(
    GoogleMapController controller,
    List<_RoutePoint> points,
  ) async {
    final fitPoints = _optimizeRoutePoints(points, maxPoints: 80);
    if (fitPoints.isEmpty) return;

    if (fitPoints.length == 1) {
      final p = fitPoints.first;
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: LatLng(p.latitude, p.longitude), zoom: 12.9),
        ),
      );
      return;
    }

    final bounds = _expandedBounds(fitPoints);
    await Future<void>.delayed(const Duration(milliseconds: 220));

    for (final padding in const [124.0, 154.0, 184.0]) {
      try {
        await controller.animateCamera(
          CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(bounds.minLat, bounds.minLon),
              northeast: LatLng(bounds.maxLat, bounds.maxLon),
            ),
            padding,
          ),
        );
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }
    }

    final center = _center(fitPoints);
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: center, zoom: _fallbackZoom(fitPoints)),
      ),
    );
  }

  Future<void> _fitYandexToRoute(
    yandex.YandexMapController controller,
    List<_RoutePoint> points,
  ) async {
    final fitPoints = _optimizeRoutePoints(points, maxPoints: 80);
    if (fitPoints.isEmpty) return;

    if (fitPoints.length == 1) {
      final p = fitPoints.first;
      await controller.moveCamera(
        yandex.CameraUpdate.newCameraPosition(
          yandex.CameraPosition(
            target: yandex.Point(latitude: p.latitude, longitude: p.longitude),
            zoom: 12.9,
          ),
        ),
      );
      return;
    }

    final bounds = _expandedBounds(fitPoints);
    final yBounds = yandex.BoundingBox(
      northEast: yandex.Point(
        latitude: bounds.maxLat,
        longitude: bounds.maxLon,
      ),
      southWest: yandex.Point(
        latitude: bounds.minLat,
        longitude: bounds.minLon,
      ),
    );

    try {
      await controller.moveCamera(
        yandex.CameraUpdate.newGeometry(
          yandex.Geometry.fromBoundingBox(yBounds),
        ),
        animation: const yandex.MapAnimation(
          type: yandex.MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    } catch (_) {
      final polyline = yandex.Polyline(
        points: fitPoints
            .map(
              (p) => yandex.Point(latitude: p.latitude, longitude: p.longitude),
            )
            .toList(growable: false),
      );

      await controller.moveCamera(
        yandex.CameraUpdate.newGeometry(yandex.Geometry.fromPolyline(polyline)),
        animation: const yandex.MapAnimation(
          type: yandex.MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    }
  }

  List<_RoutePoint> _optimizeRoutePoints(
    List<_RoutePoint> input, {
    int maxPoints = 140,
  }) {
    if (input.length <= maxPoints) {
      return input;
    }

    final output = <_RoutePoint>[];
    final step = (input.length - 1) / (maxPoints - 1);

    for (int i = 0; i < maxPoints; i++) {
      final index = (i * step).round().clamp(0, input.length - 1);
      final point = input[index];
      if (output.isEmpty ||
          output.last.latitude != point.latitude ||
          output.last.longitude != point.longitude) {
        output.add(point);
      }
    }

    if (output.first.latitude != input.first.latitude ||
        output.first.longitude != input.first.longitude) {
      output.insert(0, input.first);
    }
    if (output.last.latitude != input.last.latitude ||
        output.last.longitude != input.last.longitude) {
      output.add(input.last);
    }

    return output;
  }

  _GeoBounds _expandedBounds(List<_RoutePoint> points) {
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLon = points.first.longitude;
    double maxLon = points.first.longitude;

    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLon = math.min(minLon, p.longitude);
      maxLon = math.max(maxLon, p.longitude);
    }

    final latSpan = math.max(maxLat - minLat, 0.0065);
    final lonSpan = math.max(maxLon - minLon, 0.0065);
    final latPad = latSpan * 0.45;
    final lonPad = lonSpan * 0.45;

    return _GeoBounds(
      minLat: (minLat - latPad).clamp(-85.0, 85.0),
      maxLat: (maxLat + latPad).clamp(-85.0, 85.0),
      minLon: (minLon - lonPad).clamp(-179.9, 179.9),
      maxLon: (maxLon + lonPad).clamp(-179.9, 179.9),
    );
  }

  LatLng _center(List<_RoutePoint> points) {
    double lat = 0;
    double lon = 0;
    for (final p in points) {
      lat += p.latitude;
      lon += p.longitude;
    }
    return LatLng(lat / points.length, lon / points.length);
  }

  double _fallbackZoom(List<_RoutePoint> points) {
    if (points.length < 2) return 15;
    final first = points.first;
    final last = points.last;
    final distanceKm = Location(
      latitude: first.latitude,
      longitude: first.longitude,
    ).distanceTo(Location(latitude: last.latitude, longitude: last.longitude));

    if (distanceKm < 0.5) return 13.8;
    if (distanceKm < 1) return 13.2;
    if (distanceKm < 3) return 12.3;
    if (distanceKm < 7) return 11.4;
    if (distanceKm < 15) return 10.6;
    return 9.9;
  }

  Future<void> _prepareYandexPinIcons() async {
    final cached = _cachedPinIcons;
    if (cached != null) {
      _yandexPinIcons = cached;
      _googleJobMarkerIcon = _cachedGoogleJobMarkerIcon;
      _googleUserMarkerIcon = _cachedGoogleUserMarkerIcon;
      _googleApplicantMarkerIcon = _cachedGoogleApplicantMarkerIcon;
      _googleProposalMarkerIcon = _cachedGoogleProposalMarkerIcon;
      _googleQuestionMarkerIcon = _cachedGoogleQuestionMarkerIcon;
      return;
    }

    try {
      final pinWidth = _miniMapPinWidths[_miniMapPinBucket];
      final jobBytes = await _loadResizedPngAsset(
        'assets/pins/jobs_pin.png',
        targetWidth: pinWidth,
      );
      final userBytes = await MapMarkerGenerator.generateUserLocationIcon(
        pixelRatio: _devicePixelRatio,
      );
      final responseBytes = await MapMarkerGenerator.generateMarkerIcon(
        color: const Color(0xFF4A90E2),
        icon: Icons.person,
        cacheKey: 'job_details_response_pin',
        size: 70,
        pixelRatio: _devicePixelRatio,
      );
      final proposalBytes = await _loadResizedPngAsset(
        'assets/pins/proposals_pin.png',
        targetWidth: pinWidth,
      );
      final questionBytes = await MapMarkerGenerator.generateMarkerIcon(
        color: const Color(0xFF43B86D),
        icon: Icons.help_outline,
        cacheKey: 'job_details_question_pin',
        size: 70,
        pixelRatio: _devicePixelRatio,
      );

      if (!mounted) return;
      setState(() {
        final generated = _YandexPinIcons(
          jobIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(jobBytes),
              anchor: const Offset(0.5, 0.85),
              scale: 0.9 / _devicePixelRatio,
            ),
          ),
          userIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(userBytes),
              anchor: const Offset(0.5, 0.5),
              scale: 0.9 / _devicePixelRatio,
            ),
          ),
          responseIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(responseBytes),
              anchor: const Offset(0.5, 0.85),
              scale: 0.58 / _devicePixelRatio,
            ),
          ),
          proposalIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(proposalBytes),
              anchor: const Offset(0.5, 0.85),
              scale: 0.58 / _devicePixelRatio,
            ),
          ),
          questionIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(questionBytes),
              anchor: const Offset(0.5, 0.85),
              scale: 0.58 / _devicePixelRatio,
            ),
          ),
        );
        final googleJob = BitmapDescriptor.bytes(
          jobBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleUser = BitmapDescriptor.bytes(
          userBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleApplicant = BitmapDescriptor.bytes(
          responseBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleProposal = BitmapDescriptor.bytes(
          proposalBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleQuestion = BitmapDescriptor.bytes(
          questionBytes,
          imagePixelRatio: _devicePixelRatio,
        );

        _yandexPinIcons = generated;
        _googleJobMarkerIcon = googleJob;
        _googleUserMarkerIcon = googleUser;
        _googleApplicantMarkerIcon = googleApplicant;
        _googleProposalMarkerIcon = googleProposal;
        _googleQuestionMarkerIcon = googleQuestion;

        _cachedPinIcons = generated;
        _cachedGoogleJobMarkerIcon = googleJob;
        _cachedGoogleUserMarkerIcon = googleUser;
        _cachedGoogleApplicantMarkerIcon = googleApplicant;
        _cachedGoogleProposalMarkerIcon = googleProposal;
        _cachedGoogleQuestionMarkerIcon = googleQuestion;
      });
    } catch (_) {}
  }

  String _interactionTypeLabel(JobInteractionType type) {
    final l10n = AppLocalizations.of(context)!;
    switch (type) {
      case JobInteractionType.response:
        return l10n.jobsInteractionTypeResponse;
      case JobInteractionType.proposal:
        return l10n.jobsInteractionTypeProposal;
      case JobInteractionType.comment:
        return l10n.jobsInteractionQuestion;
    }
  }

  BitmapDescriptor? _googleOwnerInteractionIcon(JobInteractionType type) {
    switch (type) {
      case JobInteractionType.response:
        return _googleApplicantMarkerIcon;
      case JobInteractionType.proposal:
        return _googleProposalMarkerIcon;
      case JobInteractionType.comment:
        return _googleQuestionMarkerIcon;
    }
  }

  yandex.PlacemarkIcon? _yandexOwnerInteractionIcon(JobInteractionType type) {
    switch (type) {
      case JobInteractionType.response:
        return _yandexPinIcons?.responseIcon;
      case JobInteractionType.proposal:
        return _yandexPinIcons?.proposalIcon ?? _yandexPinIcons?.responseIcon;
      case JobInteractionType.comment:
        return _yandexPinIcons?.questionIcon ?? _yandexPinIcons?.responseIcon;
    }
  }

  List<String> _imageCandidates(String rawUrl) {
    final extracted = _extractImageUrlFromRaw(rawUrl);
    final normalized = extracted
        .trim()
        .replaceAll('\\/', '/')
        .replaceAll('\\', '/');
    if (normalized.isEmpty) return const [];

    final baseApi = Uri.tryParse(ApiConstants.baseUrl);
    final hostBase = baseApi == null
        ? ''
        : '${baseApi.scheme}://${baseApi.host}${baseApi.hasPort ? ':${baseApi.port}' : ''}';

    final candidates = <String>[];
    void add(String value) {
      final cleaned = value.trim();
      if (cleaned.isEmpty) return;
      if (!candidates.contains(cleaned)) candidates.add(cleaned);
    }

    if (normalized.startsWith('http://') || normalized.startsWith('https://')) {
      add(normalized);

      final uri = Uri.tryParse(normalized);
      if (uri != null && uri.host == 'locallink') {
        add(
          uri
              .replace(
                host: '10.0.2.2',
                scheme: 'http',
                port: uri.hasPort ? uri.port : 8000,
              )
              .toString(),
        );
      }
    } else {
      final path = normalized.startsWith('/') ? normalized : '/$normalized';
      if (hostBase.isNotEmpty) {
        add('$hostBase$path');
      }

      if (path.startsWith('/storage/')) {
        if (hostBase.isNotEmpty) {
          add('$hostBase$path');
        }
      } else if (path.startsWith('/uploads/')) {
        if (hostBase.isNotEmpty) {
          add('$hostBase$path');
          add('$hostBase/storage$path');
        }
      } else if (hostBase.isNotEmpty) {
        add('$hostBase/storage$path');
      }
    }

    return candidates;
  }

  String _extractImageUrlFromRaw(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return value;

    final mapLike = RegExp(
      r'(https?://[^,}\s]+|/storage/[^,}\s]+|/uploads/[^,}\s]+)',
    ).firstMatch(value);
    if (mapLike != null) {
      return mapLike.group(1) ?? value;
    }

    return value;
  }

  bool _canReplyToInteraction(JobInteraction interaction) {
    switch (interaction.interactionType) {
      case JobInteractionType.response:
      case JobInteractionType.proposal:
        return widget.job.isMine;
      case JobInteractionType.comment:
        return true;
    }
  }

  Future<void> _confirmContractor(
    BuildContext context,
    JobInteraction interaction,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppConfirmDialog.showSuccess(
      context: context,
      icon: Icons.handshake_outlined,
      title: l10n.chatsConfirmContractorTitle,
      body: l10n.chatsConfirmContractorMessage(interaction.authorName),
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.commonConfirm,
    );

    if (!confirmed) return;
    if (!context.mounted) return;

    context.read<JobDetailsBloc>().add(
      ConfirmContractor(interactionId: interaction.id),
    );
  }

  Future<void> _rejectContractor(
    BuildContext context,
    JobInteraction interaction,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.cancel_outlined,
      title: l10n.commonRejectProposal,
      body: l10n.commonRejectProposalConfirm(interaction.authorName),
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.commonReject,
    );

    if (!confirmed) return;
    if (!context.mounted) return;

    context.read<JobDetailsBloc>().add(
      RejectContractor(interactionId: interaction.id),
    );
  }

  bool _canConfirmContractorInteraction(JobInteraction interaction) {
    if (!widget.job.isMine) {
      return false;
    }

    final isContractorCandidate =
        interaction.interactionType == JobInteractionType.response ||
        interaction.interactionType == JobInteractionType.proposal;
    if (!isContractorCandidate) {
      return false;
    }

    return !_isTerminalInteractionStatus(interaction.status);
  }

  bool _canRejectContractorInteraction(JobInteraction interaction) {
    if (!widget.job.isMine) {
      return false;
    }

    final isContractorCandidate =
        interaction.interactionType == JobInteractionType.response ||
        interaction.interactionType == JobInteractionType.proposal;
    if (!isContractorCandidate) {
      return false;
    }

    final status = interaction.status.trim().toUpperCase();
    if (status == 'CONFIRMED' || status == 'ACCEPTED' || status == 'HIRED') {
      return false;
    }

    return !_isTerminalInteractionStatus(status);
  }

  bool _isTerminalInteractionStatus(String rawStatus) {
    final status = rawStatus.trim().toUpperCase();
    if (status.isEmpty) {
      return false;
    }

    const terminalStatuses = <String>{
      'CONFIRMED',
      'ACCEPTED',
      'HIRED',
      'REJECTED',
      'DECLINED',
      'CANCELLED',
      'CANCELED',
      'ARCHIVED',
      'COMPLETED',
      'CLOSED',
    };

    return terminalStatuses.contains(status);
  }

  Future<_RouteData?> _loadRouteData() async {
    if (widget.job.isMine) {
      return null;
    }

    final user = _currentUserLocation();
    final jobLat = widget.job.latitude;
    final jobLon = widget.job.longitude;

    if (user == null || jobLat == null || jobLon == null) {
      return null;
    }

    final from = _RoutePoint(
      latitude: user.latitude,
      longitude: user.longitude,
    );
    final to = _RoutePoint(latitude: jobLat, longitude: jobLon);
    final region = _selectedMapRegion();
    final cacheKey =
        'traffic_v3_${region.name}_${from.latitude.toStringAsFixed(5)},${from.longitude.toStringAsFixed(5)}_${to.latitude.toStringAsFixed(5)},${to.longitude.toStringAsFixed(5)}';

    final cached = _readRouteCache(cacheKey);
    if (cached != null) {
      return cached;
    }

    if (region == MapRegion.postSoviet) {
      final yandexRoute = await _fetchYandexDrivingRoute(from: from, to: to);
      if (yandexRoute != null) {
        _writeRouteCache(cacheKey, yandexRoute);
        return yandexRoute;
      }
    }

    final googleRoute = await _fetchGoogleDirections(from: from, to: to);
    if (googleRoute != null) {
      _writeRouteCache(cacheKey, googleRoute);
      return googleRoute;
    }

    final osrmRoute = await _fetchOsrmRoute(from: from, to: to);
    if (osrmRoute != null) {
      _writeRouteCache(cacheKey, osrmRoute);
      return osrmRoute;
    }

    final fallbackRoute = _RouteData(points: [from, to], userPoint: from);
    _writeRouteCache(cacheKey, fallbackRoute);
    return fallbackRoute;
  }

  _RouteData? _readRouteCache(String key) {
    if (_routeCache.isEmpty) {
      return null;
    }

    _pruneExpiredRouteCacheEntries();

    final entry = _routeCache.remove(key);
    if (entry == null) {
      return null;
    }

    final isExpired =
        DateTime.now().difference(entry.createdAt) > _routeCacheTtl;
    if (isExpired) {
      return null;
    }

    _routeCache[key] = entry;
    return entry.data;
  }

  void _writeRouteCache(String key, _RouteData data) {
    _pruneExpiredRouteCacheEntries();

    _routeCache.remove(key);
    _routeCache[key] = _RouteCacheEntry(data: data, createdAt: DateTime.now());

    while (_routeCache.length > _routeCacheMaxEntries) {
      final oldestKey = _routeCache.keys.first;
      _routeCache.remove(oldestKey);
    }
  }

  void _pruneExpiredRouteCacheEntries() {
    if (_routeCache.isEmpty) {
      return;
    }

    final now = DateTime.now();
    final expiredKeys = <String>[];
    for (final entry in _routeCache.entries) {
      if (now.difference(entry.value.createdAt) > _routeCacheTtl) {
        expiredKeys.add(entry.key);
      }
    }

    for (final key in expiredKeys) {
      _routeCache.remove(key);
    }
  }

  Future<_RouteData?> _fetchYandexDrivingRoute({
    required _RoutePoint from,
    required _RoutePoint to,
  }) async {
    yandex.DrivingSession? session;
    try {
      final request = await yandex.YandexDriving.requestRoutes(
        points: [
          yandex.RequestPoint(
            point: yandex.Point(
              latitude: from.latitude,
              longitude: from.longitude,
            ),
            requestPointType: yandex.RequestPointType.wayPoint,
          ),
          yandex.RequestPoint(
            point: yandex.Point(latitude: to.latitude, longitude: to.longitude),
            requestPointType: yandex.RequestPointType.wayPoint,
          ),
        ],
        drivingOptions: yandex.DrivingOptions(
          routesCount: 1,
          departureTime: DateTime.now().toUtc(),
        ),
      );

      session = request.$1;
      final result = await request.$2.timeout(const Duration(seconds: 9));
      final routes = result.routes;
      if (routes == null || routes.isEmpty) return null;

      final route = routes.first;
      final points = _optimizeRoutePoints(
        route.geometry.points
            .map(
              (p) => _RoutePoint(latitude: p.latitude, longitude: p.longitude),
            )
            .toList(growable: false),
        maxPoints: 240,
      );
      if (points.length < 2) return null;

      final weight = route.metadata.weight;
      final timeValue = weight.time.value;
      final timeWithTrafficValue = weight.timeWithTraffic.value;
      double? delayRatio;
      double? delaySeconds;
      if (timeValue != null && timeWithTrafficValue != null && timeValue > 0) {
        delaySeconds = (timeWithTrafficValue - timeValue).clamp(0.0, 7200.0);
        delayRatio = (delaySeconds / timeValue).clamp(0.0, 2.0);
      }

      return _RouteData(
        points: points,
        userPoint: from,
        routeDistanceText: weight.distance.text,
        etaWithTrafficText: weight.timeWithTraffic.text,
        trafficDelayRatio: delayRatio,
        trafficDelaySeconds: delaySeconds,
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

  Future<_RouteData?> _fetchGoogleDirections({
    required _RoutePoint from,
    required _RoutePoint to,
  }) async {
    try {
      final response =
          await Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            ),
          ).get(
            'https://maps.googleapis.com/maps/api/directions/json',
            queryParameters: {
              'origin': '${from.latitude},${from.longitude}',
              'destination': '${to.latitude},${to.longitude}',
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
      final first = routes.first;
      if (first is! Map<String, dynamic>) return null;
      final overview = first['overview_polyline'];
      if (overview is! Map<String, dynamic>) return null;
      final encoded = overview['points'];
      if (encoded is! String || encoded.isEmpty) return null;

      final decoded = _optimizeRoutePoints(
        _decodePolyline(encoded),
        maxPoints: 240,
      );
      if (decoded.length < 2) return null;

      String? routeDistanceText;
      String? etaWithTrafficText;
      double? trafficDelayRatio;
      double? trafficDelaySeconds;

      final legs = first['legs'];
      if (legs is List &&
          legs.isNotEmpty &&
          legs.first is Map<String, dynamic>) {
        final leg = legs.first as Map<String, dynamic>;

        final distanceObj = leg['distance'];
        if (distanceObj is Map<String, dynamic>) {
          routeDistanceText = distanceObj['text'] as String?;
        }

        final durationObj = leg['duration'];
        final durationInTrafficObj = leg['duration_in_traffic'];
        if (durationInTrafficObj is Map<String, dynamic>) {
          etaWithTrafficText = durationInTrafficObj['text'] as String?;
        } else if (durationObj is Map<String, dynamic>) {
          etaWithTrafficText = durationObj['text'] as String?;
        }

        final baseSec = (durationObj is Map<String, dynamic>)
            ? (durationObj['value'] as num?)?.toDouble()
            : null;
        final trafficSec = (durationInTrafficObj is Map<String, dynamic>)
            ? (durationInTrafficObj['value'] as num?)?.toDouble()
            : null;
        if (baseSec != null && trafficSec != null && baseSec > 0) {
          trafficDelaySeconds = (trafficSec - baseSec).clamp(0.0, 7200.0);
          trafficDelayRatio = (trafficDelaySeconds / baseSec).clamp(0.0, 2.0);
        }
      }

      return _RouteData(
        points: decoded,
        userPoint: from,
        routeDistanceText: routeDistanceText,
        etaWithTrafficText: etaWithTrafficText,
        trafficDelayRatio: trafficDelayRatio,
        trafficDelaySeconds: trafficDelaySeconds,
      );
    } catch (_) {
      return null;
    }
  }

  Future<_RouteData?> _fetchOsrmRoute({
    required _RoutePoint from,
    required _RoutePoint to,
  }) async {
    try {
      final response =
          await Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            ),
          ).get(
            'https://router.project-osrm.org/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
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

      final points = <_RoutePoint>[];
      final step = coordinates.length > 520
          ? (coordinates.length / 240).ceil()
          : 1;
      for (int i = 0; i < coordinates.length; i += step) {
        final c = coordinates[i];
        if (c is List && c.length >= 2) {
          final lon = (c[0] as num?)?.toDouble();
          final lat = (c[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            points.add(_RoutePoint(latitude: lat, longitude: lon));
          }
        }
      }
      if (points.isNotEmpty) {
        final last = coordinates.last;
        if (last is List && last.length >= 2) {
          final lon = (last[0] as num?)?.toDouble();
          final lat = (last[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            final end = _RoutePoint(latitude: lat, longitude: lon);
            if (points.last.latitude != end.latitude ||
                points.last.longitude != end.longitude) {
              points.add(end);
            }
          }
        }
      }
      if (points.length < 2) return null;

      return _RouteData(points: points, userPoint: from);
    } catch (_) {
      return null;
    }
  }

  List<_RoutePoint> _decodePolyline(String encoded) {
    final points = <_RoutePoint>[];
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

      points.add(_RoutePoint(latitude: lat / 1e5, longitude: lon / 1e5));
    }

    return points;
  }

  MapRegion _selectedMapRegion() {
    try {
      return getIt<LocationService>().region;
    } catch (_) {
      return LocationService.instance.region;
    }
  }

  Location? _currentUserLocation() {
    try {
      return getIt<LocationService>().currentLocation;
    } catch (_) {
      return LocationService.instance.currentLocation;
    }
  }
}

enum _InteractionsFilter { all, question, proposal, response }

class _InteractionThreadReply {
  final String id;
  final String? parentReplyId;
  final String message;
  final DateTime createdAt;
  final String label;
  final String replyToName;

  const _InteractionThreadReply({
    required this.id,
    required this.parentReplyId,
    required this.message,
    required this.createdAt,
    required this.label,
    required this.replyToName,
  });
}

class _RoutePoint {
  final double latitude;
  final double longitude;

  const _RoutePoint({required this.latitude, required this.longitude});
}

class _OwnerInteractionPoint {
  final _RoutePoint point;
  final JobInteractionType interactionType;

  const _OwnerInteractionPoint({
    required this.point,
    required this.interactionType,
  });
}

class _RouteData {
  final List<_RoutePoint> points;
  final _RoutePoint? userPoint;
  final String? routeDistanceText;
  final String? etaWithTrafficText;
  final double? trafficDelayRatio;
  final double? trafficDelaySeconds;

  const _RouteData({
    required this.points,
    this.userPoint,
    this.routeDistanceText,
    this.etaWithTrafficText,
    this.trafficDelayRatio,
    this.trafficDelaySeconds,
  });
}

class _RouteCacheEntry {
  final _RouteData data;
  final DateTime createdAt;

  const _RouteCacheEntry({required this.data, required this.createdAt});
}

class _GeoBounds {
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  const _GeoBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });
}

class _YandexPinIcons {
  final yandex.PlacemarkIcon jobIcon;
  final yandex.PlacemarkIcon userIcon;
  final yandex.PlacemarkIcon responseIcon;
  final yandex.PlacemarkIcon proposalIcon;
  final yandex.PlacemarkIcon questionIcon;

  const _YandexPinIcons({
    required this.jobIcon,
    required this.userIcon,
    required this.responseIcon,
    required this.proposalIcon,
    required this.questionIcon,
  });
}

class _SmartNetworkImage extends StatefulWidget {
  final List<String> candidates;
  final BoxFit fit;
  final double? width;
  final Color errorColor;

  const _SmartNetworkImage({
    required this.candidates,
    required this.fit,
    required this.width,
    required this.errorColor,
  });

  @override
  State<_SmartNetworkImage> createState() => _SmartNetworkImageState();
}

class _SmartNetworkImageState extends State<_SmartNetworkImage> {
  int _index = 0;
  bool _loaded = false;
  int _attemptToken = 0;

  void _scheduleStallFallback() {
    if (_index >= widget.candidates.length - 1) return;
    final token = ++_attemptToken;
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      if (token != _attemptToken) return;
      if (_loaded) return;
      setState(() {
        _index += 1;
        _loaded = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.candidates.isEmpty || _index >= widget.candidates.length) {
      return Container(color: widget.errorColor);
    }

    final url = widget.candidates[_index];
    _scheduleStallFallback();
    return Image.network(
      key: ValueKey(url),
      url,
      fit: widget.fit,
      width: widget.width,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if ((wasSynchronouslyLoaded || frame != null) && !_loaded) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (_loaded) return;
            setState(() {
              _loaded = true;
            });
          });
        }
        return child;
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }
        return Container(
          color: widget.errorColor,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        if (_index < widget.candidates.length - 1) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              _index += 1;
              _loaded = false;
            });
          });
          return Container(
            color: widget.errorColor,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return Container(color: widget.errorColor);
      },
    );
  }
}

