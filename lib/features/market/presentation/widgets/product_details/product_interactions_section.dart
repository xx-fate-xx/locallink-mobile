import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/core/utils/currency_extension.dart';

import '../../../../../l10n/app_localizations.dart';
import '../../../domain/entities/product.dart';

enum ProductInteractionsFilter { all, comment, proposal, response }

class ProductInteractionThreadReply {
  final String id;
  final String? parentReplyId;
  final String message;
  final DateTime createdAt;
  final String label;
  final String replyToName;

  const ProductInteractionThreadReply({
    required this.id,
    required this.parentReplyId,
    required this.message,
    required this.createdAt,
    required this.label,
    required this.replyToName,
  });
}

class ProductInteractionsSection extends StatefulWidget {
  final Product product;
  final bool isOwnerListing;
  final List<Map<String, dynamic>> interactions;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final Future<void> Function(
      String interactionId, String message, String? parentReplyId) onReply;
  final Future<void> Function(String interactionId) onConfirm;
  final Future<void> Function(String interactionId) onReject;
  final Future<void> Function(String interactionId) onManageDeal;

  const ProductInteractionsSection({
    super.key,
    required this.product,
    required this.isOwnerListing,
    required this.interactions,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onReply,
    required this.onConfirm,
    required this.onReject,
    required this.onManageDeal,
  });

  @override
  State<ProductInteractionsSection> createState() =>
      _ProductInteractionsSectionState();
}

class _ProductInteractionsSectionState
    extends State<ProductInteractionsSection> {
  ProductInteractionsFilter _selectedFilter = ProductInteractionsFilter.all;
  bool _showAllInteractionsForOwner = false;
  List<Map<String, dynamic>> _visibleInteractions = [];
  int _questionsCount = 0;
  int _offersCount = 0;
  int _responsesCount = 0;

  final TextEditingController _inlineReplyController = TextEditingController();
  String? _activeReplyInteractionId;
  String? _activeReplyParentReplyId;
  final Set<String> _expandedRootReplyIds = {};
  final Set<String> _expandedReplyNodeKeys = {};

  bool _isActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _recomputeCache();
  }

  @override
  void didUpdateWidget(ProductInteractionsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.interactions != oldWidget.interactions) {
      _recomputeCache();
    }
  }

  @override
  void dispose() {
    _inlineReplyController.dispose();
    super.dispose();
  }

  void _recomputeCache() {
    var questions = 0;
    var proposals = 0;
    var responses = 0;

    for (final interaction in widget.interactions) {
      switch (_mapType((interaction['interactionType'] ?? '').toString())) {
        case ProductInteractionsFilter.comment:
          questions++;
          break;
        case ProductInteractionsFilter.proposal:
          proposals++;
          break;
        case ProductInteractionsFilter.response:
          responses++;
          break;
        case ProductInteractionsFilter.all:
          break;
      }
    }

    _questionsCount = questions;
    _offersCount = proposals;
    _responsesCount = responses;
    _visibleInteractions = _filteredInteractions();
  }

  List<Map<String, dynamic>> _filteredInteractions() {
    if (!widget.isOwnerListing || !_showAllInteractionsForOwner) {
      return widget.interactions
          .where(
            (item) =>
                _mapType((item['interactionType'] ?? '').toString()) ==
                ProductInteractionsFilter.comment,
          )
          .toList(growable: false);
    }

    if (_selectedFilter == ProductInteractionsFilter.all) {
      return widget.interactions;
    }

    return widget.interactions.where((item) {
      return _mapType((item['interactionType'] ?? '').toString()) ==
          _selectedFilter;
    }).toList(growable: false);
  }

  ProductInteractionsFilter _mapType(String value) {
    switch (value.trim().toLowerCase()) {
      case 'comment':
        return ProductInteractionsFilter.comment;
      case 'proposal':
        return ProductInteractionsFilter.proposal;
      case 'response':
        return ProductInteractionsFilter.response;
      default:
        return ProductInteractionsFilter.all;
    }
  }

  String _statusLabel(String status) {
    final l10n = AppLocalizations.of(context)!;
    if (status.isEmpty) return l10n.marketStatusPending;
    final s = status.trim().toUpperCase();
    if (s == 'CONFIRMED' || s == 'ACCEPTED' || s == 'HIRED') return l10n.marketStatusConfirmed;
    if (s == 'REJECTED' || s == 'DECLINED') return l10n.marketStatusRejected;
    if (s == 'CANCELLED' || s == 'CANCELED') return l10n.marketStatusCancelled;
    return status[0].toUpperCase() + status.substring(1).toLowerCase();
  }

  Color _statusBadgeColor(String status) {
    final s = status.trim().toUpperCase();
    if (s == 'CONFIRMED' || s == 'ACCEPTED' || s == 'HIRED' || s == 'COMPLETED') {
      return const Color(0xFF43B86D);
    }
    if (s == 'REJECTED' || s == 'DECLINED' || s == 'CANCELLED' || s == 'CANCELED') {
      return const Color(0xFFE74C3C);
    }
    return const Color(0xFF7A838D);
  }

  DateTime _parseDate(String raw, {DateTime? fallback}) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed;
    return fallback ?? DateTime.now();
  }

  String _formatDateTime(DateTime dateTime) {
    final mm = dateTime.month.toString().padLeft(2, '0');
    final dd = dateTime.day.toString().padLeft(2, '0');
    final yyyy = dateTime.year.toString();
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final min = dateTime.minute.toString().padLeft(2, '0');
    return '$mm.$dd.$yyyy $hh:$min';
  }

  bool _isTerminal(String rawStatus) {
    final status = rawStatus.trim().toUpperCase();
    if (status.isEmpty) return false;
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

  bool _canReplyTo(Map<String, dynamic> item) {
    final interactionType =
        (item['interactionType'] ?? 'response').toString().trim().toLowerCase();
    if (interactionType == 'response' || interactionType == 'proposal') {
      return widget.isOwnerListing;
    }
    if (interactionType == 'comment') return true;
    return false;
  }

  bool _canConfirm(Map<String, dynamic> item) {
    if (!widget.isOwnerListing) return false;
    final interactionType =
        (item['interactionType'] ?? 'response').toString().trim().toLowerCase();
    if (interactionType != 'response' && interactionType != 'proposal') {
      return false;
    }
    final status = (item['status'] ?? '').toString();
    return !_isTerminal(status);
  }

  bool _canReject(Map<String, dynamic> item) {
    if (!widget.isOwnerListing) return false;
    final interactionType =
        (item['interactionType'] ?? 'response').toString().trim().toLowerCase();
    if (interactionType != 'response' && interactionType != 'proposal') {
      return false;
    }
    final status = (item['status'] ?? '').toString().trim().toUpperCase();
    if (status == 'CONFIRMED' || status == 'ACCEPTED' || status == 'HIRED') {
      return false;
    }
    return !_isTerminal(status);
  }

  bool _canManageDeal(Map<String, dynamic> item) {
    if (!widget.isOwnerListing) return false;
    final status = (item['status'] ?? '').toString().trim().toUpperCase();
    return status == 'CONFIRMED';
  }

  List<ProductInteractionThreadReply> _collectReplies(
      Map<String, dynamic> interaction) {
    final interactionId = (interaction['id'] ?? '').toString();
    final interactionAuthorId = (interaction['userId'] ?? '').toString();
    final interactionAuthorName =
        (interaction['authorName'] ?? AppLocalizations.of(context)!.commonUser).toString().trim();
    final createdAt = _parseDate((interaction['createdAt'] ?? '').toString());

    final items = <ProductInteractionThreadReply>[];
    final repliesRaw = interaction['replies'];
    if (repliesRaw is List) {
      for (final entry in repliesRaw) {
        if (entry is! Map) continue;
        final reply = Map<String, dynamic>.from(entry);
        final text = (reply['message'] ?? '').toString().trim();
        if (text.isEmpty) continue;

        final replyId = (reply['id'] ?? '').toString();
        final userId = (reply['userId'] ?? '').toString();
        final authorName = (reply['authorName'] ?? '').toString().trim();
        final parentReplyIdRaw =
            (reply['parentReplyId'] ?? '').toString().trim();
        final replyCreatedAt =
            _parseDate((reply['createdAt'] ?? '').toString());

        final isFromInteractionAuthor =
            userId.isNotEmpty && userId == interactionAuthorId;
        final fallbackAuthor =
            authorName.isNotEmpty ? authorName : interactionAuthorName;
        final isMyReply = widget.isOwnerListing
            ? !isFromInteractionAuthor
            : isFromInteractionAuthor;

        items.add(
          ProductInteractionThreadReply(
            id: replyId.isEmpty
                ? 'reply_${replyCreatedAt.microsecondsSinceEpoch}'
                : replyId,
            parentReplyId: parentReplyIdRaw.isEmpty ? null : parentReplyIdRaw,
            message: text,
            createdAt: replyCreatedAt,
            label: isMyReply ? AppLocalizations.of(context)!.marketYourReply : fallbackAuthor,
            replyToName: fallbackAuthor,
          ),
        );
      }
    }

    final legacyReplyMessage = (interaction['replyMessage'] ?? '').toString();
    if (items.isEmpty && legacyReplyMessage.trim().isNotEmpty) {
      items.add(
        ProductInteractionThreadReply(
          id: 'legacy_$interactionId',
          parentReplyId: null,
          message: legacyReplyMessage.trim(),
          createdAt: _parseDate(
            (interaction['repliedAt'] ?? '').toString(),
            fallback: createdAt,
          ),
          label: interactionAuthorName.isEmpty ? AppLocalizations.of(context)!.commonUser : interactionAuthorName,
          replyToName:
              interactionAuthorName.isEmpty ? AppLocalizations.of(context)!.commonUser : interactionAuthorName,
        ),
      );
    }

    final merged = <String, ProductInteractionThreadReply>{};
    for (final item in items) {
      final dedupeKey = item.id.startsWith('reply_') ||
              item.id.startsWith('legacy_')
          ? '${item.parentReplyId ?? ''}|${item.message.toLowerCase()}|${item.createdAt.toUtc().millisecondsSinceEpoch ~/ 60000}'
          : item.id;
      merged[dedupeKey] = item;
    }

    return merged.values.toList(growable: false);
  }

  void _openComposer(Map<String, dynamic> interaction,
      {String? parentReplyId}) {
    final interactionId = (interaction['id'] ?? '').toString();
    if (interactionId.isEmpty) return;
    setState(() {
      _activeReplyInteractionId = interactionId;
      _activeReplyParentReplyId = parentReplyId;
      _inlineReplyController.clear();
    });
  }

  bool _isComposerVisibleFor(Map<String, dynamic> interaction,
      {required String? parentReplyId}) {
    final interactionId = (interaction['id'] ?? '').toString();
    return _activeReplyInteractionId == interactionId &&
        _activeReplyParentReplyId == parentReplyId;
  }

  Future<void> _handleSendReply(Map<String, dynamic> interaction) async {
    final interactionId = (interaction['id'] ?? '').toString();
    if (interactionId.trim().isEmpty || _isActionInProgress) return;

    final message = _inlineReplyController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorEnterMessage)));
      return;
    }

    final parentReplyId = _activeReplyParentReplyId;
    _inlineReplyController.clear();
    setState(() {
      _activeReplyInteractionId = null;
      _activeReplyParentReplyId = null;
      _isActionInProgress = true;
    });

    try {
      await widget.onReply(interactionId, message, parentReplyId);
    } finally {
      if (mounted) setState(() => _isActionInProgress = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (widget.isLoading && widget.interactions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (widget.error != null && widget.interactions.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.marketInteractionsTitle,
            style: GoogleFonts.balsamiqSans(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.marketErrorLoadInteractions,
            style: GoogleFonts.balsamiqSans(
              fontSize: 13,
              color: const Color(0xFF8A8A8A),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: widget.onRetry, child: Text(l10n.commonRetry)),
        ],
      );
    }

    if (widget.interactions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.jobsCommentsTitle,
                style: AdaptiveFonts.inderLike(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF000000),
                ),
              ),
            ),
            if (widget.isOwnerListing)
              TextButton(
                onPressed: () {
                  setState(() {
                    _showAllInteractionsForOwner =
                        !_showAllInteractionsForOwner;
                    _selectedFilter = ProductInteractionsFilter.all;
                    _visibleInteractions = _filteredInteractions();
                  });
                },
                child: Text(
                  _showAllInteractionsForOwner
                      ? l10n.jobsShowCommentsOnly
                      : l10n.jobsViewAllInteractions,
                  style: GoogleFonts.balsamiqSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF3473B1),
                  ),
                ),
              ),
            if (widget.isLoading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_showAllInteractionsForOwner && widget.isOwnerListing) ...[
          _buildFilterRow(),
          const SizedBox(height: 10),
        ],
        if (_visibleInteractions.isEmpty)
          Text(
            _showAllInteractionsForOwner && widget.isOwnerListing
                ? l10n.jobsNoInteractionsFilter
                : l10n.jobsNoCommentsYet,
            style: GoogleFonts.balsamiqSans(
              fontSize: 12,
              color: const Color(0xFF8C8C8C),
            ),
          )
        else
          ..._visibleInteractions.map((item) => _buildCard(item)),
      ],
    );
  }

  Widget _buildFilterRow() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilterChip(
            ProductInteractionsFilter.all, l10n.servicesFilterAll(widget.interactions.length)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildFilterChip(ProductInteractionsFilter.comment,
              l10n.servicesFilterComments(_questionsCount)),
            _buildFilterChip(
                ProductInteractionsFilter.proposal, l10n.marketFilterProposals(_offersCount)),
            _buildFilterChip(
                ProductInteractionsFilter.response, l10n.marketFilterResponses(_responsesCount)),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterChip(ProductInteractionsFilter filter, String label) {
    final isSelected = _selectedFilter == filter;
    return ChoiceChip(
      label: Text(
        label,
        style: GoogleFonts.balsamiqSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isSelected ? Colors.white : const Color(0xFF3473B1),
        ),
      ),
      selected: isSelected,
      onSelected: (_) {
        if (isSelected) return;
        setState(() {
          _selectedFilter = filter;
          _visibleInteractions = _filteredInteractions();
        });
      },
      selectedColor: const Color(0xFF3473B1),
      backgroundColor: Colors.white,
      showCheckmark: false,
      side: const BorderSide(color: Color(0xFF3473B1)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -1, vertical: -2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    );
  }

  Widget _buildCard(Map<String, dynamic> item) {
    final interactionId = (item['id'] ?? '').toString();
    final authorName = (item['authorName'] ?? AppLocalizations.of(context)!.commonUser).toString();
    final interactionType = (item['interactionType'] ?? 'response').toString();
    final status = (item['status'] ?? 'PENDING').toString();
    final rawMessage = (item['message'] ?? '').toString().trim();
    final typeValue = interactionType.trim().toLowerCase();
    final l10n = AppLocalizations.of(context)!;
    final message = rawMessage.isEmpty
        ? (typeValue == 'proposal' ? l10n.marketPriceProposal : l10n.marketNoComment)
        : rawMessage;
    final expectedPrice = (item['expectedPrice'] as num?)?.toDouble();
    final createdAtRaw = (item['createdAt'] ?? '').toString();

    final canReply = _canReplyTo(item);
    final canConfirm = _canConfirm(item);
    final canReject = _canReject(item);
    final typeLabel = typeValue == 'proposal'
        ? l10n.jobsInteractionTypeProposal
        : (typeValue == 'comment' ? l10n.jobsInteractionTypeComment : l10n.jobsInteractionTypeResponse);
    final threadReplies = _collectReplies(item);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDCE6F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFBED8FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  typeLabel,
                  style: GoogleFonts.balsamiqSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF3473B1),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (status != 'PENDING') ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusBadgeColor(status),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _statusLabel(status),
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.balsamiqSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2E2E2E),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatDateTime(_parseDate(createdAtRaw)),
                style: GoogleFonts.balsamiqSans(
                  fontSize: 11,
                  color: const Color(0xFF8C8C8C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: AdaptiveFonts.carmeLike(
              fontSize: 13,
              height: 1.4,
              color: const Color(0xFF4A4A4A),
            ),
          ),
          if (canReply) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () => _openComposer(item),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                tooltip: l10n.chatReply,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
            ),
          ],
          if (_isComposerVisibleFor(item, parentReplyId: null)) ...[
            const SizedBox(height: 8),
            _buildInlineComposer(item),
          ],
          if (threadReplies.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildThreadedReplies(item, threadReplies),
          ],
          if (expectedPrice != null) ...[
            const SizedBox(height: 8),
            Text(
              l10n.marketOffered(expectedPrice.toCurrency(context, from: widget.product.currency)),
              style: GoogleFonts.balsamiqSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF3473B1),
              ),
            ),
          ],
          if (canConfirm || canReject) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (canConfirm)
                  _buildDecisionActionButton(
                    onPressed: () async {
                      if (_isActionInProgress) return;
                      setState(() => _isActionInProgress = true);
                      try {
                        await widget.onConfirm(interactionId);
                      } finally {
                        if (mounted) setState(() => _isActionInProgress = false);
                      }
                    },
                    icon: Icons.check_circle_rounded,
                    label: l10n.marketSelect,
                    backgroundColor: const Color(0xFF43B86D),
                  ),
                if (canReject)
                  _buildDecisionActionButton(
                    onPressed: () async {
                      if (_isActionInProgress) return;
                      setState(() => _isActionInProgress = true);
                      try {
                        await widget.onReject(interactionId);
                      } finally {
                        if (mounted) setState(() => _isActionInProgress = false);
                      }
                    },
                    icon: Icons.cancel_rounded,
                    label: l10n.marketReject,
                    backgroundColor: const Color(0xFFE74C3C),
                  ),
              ],
            ),
          ],
                if (_canManageDeal(item))
                  _buildActionButton(
                    icon: Icons.handshake_rounded,
                    label: l10n.marketDeal,
                    color: const Color(0xFF355E9A),
                    onPressed: _isActionInProgress
                        ? null
                        : () async {
                            setState(() => _isActionInProgress = true);
                            try {
                              await widget.onManageDeal(interactionId);
                            } finally {
                              if (mounted) {
                                setState(() => _isActionInProgress = false);
                              }
                            }
                          },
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
          style: GoogleFonts.balsamiqSans(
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

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(
          label,
          style: GoogleFonts.balsamiqSans(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.1,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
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
    Map<String, dynamic> interaction,
    List<ProductInteractionThreadReply> replies,
  ) {
    final byParent = <String?, List<ProductInteractionThreadReply>>{};
    for (final reply in replies) {
      byParent
          .putIfAbsent(reply.parentReplyId, () => <ProductInteractionThreadReply>[])
          .add(reply);
    }

    for (final bucket in byParent.values) {
      bucket.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    final interactionId = (interaction['id'] ?? '').toString();
    final roots = byParent[null] ?? const <ProductInteractionThreadReply>[];
    final rootExpanded = _expandedRootReplyIds.contains(interactionId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: () {
            setState(() {
              if (rootExpanded) {
                _expandedRootReplyIds.remove(interactionId);
              } else {
                _expandedRootReplyIds.add(interactionId);
              }
            });
          },
          style: TextButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            minimumSize: const Size(0, 24),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            foregroundColor: const Color(0xFF3473B1),
          ),
          child: Text(
            rootExpanded
                ? AppLocalizations.of(context)!.marketHideReplies
                : AppLocalizations.of(context)!.marketRepliesCount(roots.length),
            style: GoogleFonts.balsamiqSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (rootExpanded)
          ...roots.map(
            (reply) => _buildReplyNode(
              interaction: interaction,
              node: reply,
              byParent: byParent,
              depth: 0,
            ),
          ),
      ],
    );
  }

  Widget _buildReplyNode({
    required Map<String, dynamic> interaction,
    required ProductInteractionThreadReply node,
    required Map<String?, List<ProductInteractionThreadReply>> byParent,
    required int depth,
  }) {
    final children = byParent[node.id] ?? const <ProductInteractionThreadReply>[];
    final level = depth > 8 ? 8 : depth;
    final leftPadding = level * 12.0;
    final canReply = _canReplyTo(interaction);
    final interactionId = (interaction['id'] ?? '').toString();
    final nodeKey = '$interactionId:${node.id}';
    final isExpanded = _expandedReplyNodeKeys.contains(nodeKey);
    final isAuthorReply = node.replyToName.trim().toLowerCase() ==
        widget.product.ownerName.trim().toLowerCase();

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
                  border: Border.all(color: const Color(0xFFE1E9F5))),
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
                            style: GoogleFonts.balsamiqSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF3473B1),
                            ),
                          ),
                        ),
                        if (isAuthorReply) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: const Color(0xFFB9D6FF)),
                            ),
                            child: Text(
                              AppLocalizations.of(context)!.commonAuthor,
                              style: GoogleFonts.balsamiqSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF3473B1),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _formatDateTime(node.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.balsamiqSans(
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
                      style: AdaptiveFonts.carmeLike(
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
                            onPressed: () => _openComposer(
                              interaction,
                              parentReplyId: node.id,
                            ),
                            icon: const Icon(Icons.chat_bubble_outline, size: 16),
                            tooltip: AppLocalizations.of(context)!.chatReply,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                                minWidth: 28, minHeight: 28),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ],
                    if (_isComposerVisibleFor(
                      interaction,
                      parentReplyId: node.id,
                    )) ...[
                      const SizedBox(height: 6),
                      _buildInlineComposer(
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
                          foregroundColor: const Color(0xFF3473B1),
                        ),
                        child: Text(
                          isExpanded
                              ? AppLocalizations.of(context)!.marketHideReplies
                              : AppLocalizations.of(context)!.marketRepliesCount(children.length),
                          style: GoogleFonts.balsamiqSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isExpanded)
                        ...children.map(
                          (child) => _buildReplyNode(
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

  Widget _buildInlineComposer(Map<String, dynamic> interaction,
      {String? replyToName}) {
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
              readOnly: _isActionInProgress,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: replyToName == null
                    ? AppLocalizations.of(context)!.marketWriteReply
                    : AppLocalizations.of(context)!.marketReplyTo(replyToName),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _handleSendReply(interaction),
            icon: _isActionInProgress
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded, size: 18),
            tooltip: AppLocalizations.of(context)!.chatSend,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
