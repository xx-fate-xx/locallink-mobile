import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

/// YouTube-style threaded comment section.
///
/// Top-level comments are always visible; replies are collapsed by default and
/// can be expanded with a toggle. The listing owner's direct replies
/// (parentReplyId == null) are shown as an inline preview inside each
/// top-level comment card even while collapsed.
///
/// Data format expected in [comments]:
/// ```
/// {
///   'id': String,
///   'userId': String,
///   'authorName': String,
///   'message': String,         // already localized (or original if no translation)
///   'originalMessage': String?, // null when no translation available
///   'originalLanguage': String?,
///   'createdAt': String (ISO 8601),
///   'replies': [
///     {
///       'id': String,
///       'parentReplyId': String?,
///       'userId': String,
///       'authorName': String,
///       'message': String,
///       'originalMessage': String?,
///       'originalLanguage': String?,
///       'createdAt': String,
///     }
///   ],
/// }
/// ```
class CommentThreadSection extends StatefulWidget {
  const CommentThreadSection({
    super.key,
    required this.comments,
    this.ownerUserId,
    this.currentUserId,
    this.currentLocale,
    this.isLoading = false,
    this.error,
    required this.onSendTopLevel,
    required this.onSendReply,
    required this.onRetry,
  });

  /// Flat list of top-level comment interactions.
  final List<Map<String, dynamic>> comments;

  /// User ID of the listing owner (used for "Author" badge + reply preview).
  final String? ownerUserId;

  /// Currently authenticated user's ID (reserved for future use).
  final String? currentUserId;

  /// Current UI locale language code (e.g. 'ru', 'uz', 'en').
  /// Used to decide whether to show the "Show original" toggle.
  final String? currentLocale;

  final bool isLoading;
  final String? error;

  /// Called when the user submits a new top-level comment.
  final Future<void> Function(String message) onSendTopLevel;

  /// Called when the user submits a reply.
  /// [parentReplyId] is null when replying directly to the interaction.
  final Future<void> Function(
    String interactionId,
    String message, {
    String? parentReplyId,
  }) onSendReply;

  final VoidCallback? onRetry;

  @override
  State<CommentThreadSection> createState() => _CommentThreadSectionState();
}

class _CommentThreadSectionState extends State<CommentThreadSection> {
  // Tracks which comment/reply has its children expanded.
  // Key is commentId for top-level toggle, or replyId for nested toggle.
  final Map<String, bool> _expandedReplies = {};

  // Tracks which messages are showing original (vs translated).
  // Key: 'c_$commentId' for top-level, 'r_$replyId' for replies.
  final Map<String, bool> _showingOriginal = {};

  // At most one reply-input is open at a time
  String? _activeReplyInteractionId;
  String? _activeReplyParentReplyId; // null → direct reply to interaction
  String? _activeReplyTargetAuthor;
  String _replyDraft = '';
  int _replyVersion = 0;
  bool _isSendingReply = false;

  // Top-level new-comment input
  String _newCommentDraft = '';
  int _newCommentVersion = 0;
  bool _isSendingNewComment = false;

  // ── helpers ──────────────────────────────────────────────────────────────

  static String _initials(String name) {
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();
  }

  static String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return '';
    }
  }

  void _openReplyInput(
    String interactionId, {
    String? parentReplyId,
    String? targetAuthor,
  }) {
    setState(() {
      _activeReplyInteractionId = interactionId;
      _activeReplyParentReplyId = parentReplyId;
      _activeReplyTargetAuthor = targetAuthor;
      _replyDraft = '';
      _replyVersion++;
      _expandedReplies['c_$interactionId'] = true;
    });
  }

  void _closeReplyInput() {
    setState(() {
      _activeReplyInteractionId = null;
      _activeReplyParentReplyId = null;
      _activeReplyTargetAuthor = null;
      _replyDraft = '';
    });
  }

  Future<void> _submitNewComment() async {
    final msg = _newCommentDraft.trim();
    if (msg.isEmpty || _isSendingNewComment) return;
    setState(() => _isSendingNewComment = true);
    try {
      await widget.onSendTopLevel(msg);
      if (!mounted) return;
      setState(() {
        _newCommentDraft = '';
        _newCommentVersion++;
        _isSendingNewComment = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSendingNewComment = false);
    }
  }

  Future<void> _submitReply() async {
    final msg = _replyDraft.trim();
    if (msg.isEmpty || _isSendingReply || _activeReplyInteractionId == null) {
      return;
    }
    final interactionId = _activeReplyInteractionId!;
    final parentReplyId = _activeReplyParentReplyId;
    setState(() => _isSendingReply = true);
    try {
      await widget.onSendReply(
        interactionId,
        msg,
        parentReplyId: parentReplyId,
      );
      if (!mounted) return;
      setState(() {
        _isSendingReply = false;
        _replyDraft = '';
        _replyVersion++;
        _activeReplyInteractionId = null;
        _activeReplyParentReplyId = null;
        _activeReplyTargetAuthor = null;
        _expandedReplies['c_$interactionId'] = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSendingReply = false);
    }
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildNewCommentInput(l10n),
        const SizedBox(height: 20),
        _buildHeader(l10n),
        const SizedBox(height: 12),
        if (widget.isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (widget.error != null)
          _buildError(l10n)
        else if (widget.comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.jobsNoCommentsYet,
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          )
        else
          ...widget.comments.map((c) => _buildCommentCard(c, l10n)),
      ],
    );
  }

  // ── new-comment input ────────────────────────────────────────────────────

  Widget _buildNewCommentInput(AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF0F6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCCDBEE), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 14),
          Expanded(
            child: TextField(
              key: ValueKey('comment-input-$_newCommentVersion'),
              maxLines: 1,
              onChanged: (v) => _newCommentDraft = v,
              textAlignVertical: TextAlignVertical.center,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                color: const Color(0xFF1E3552),
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF0F6FF),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: l10n.jobsYourCommentHint,
                hintStyle: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            ),
          ),
          if (_isSendingNewComment)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            InkWell(
              onTap: _submitNewComment,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: SvgPicture.asset(
                  'assets/icons/send_btn.svg',
                  width: 20,
                  height: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── header ───────────────────────────────────────────────────────────────

  Widget _buildHeader(AppLocalizations l10n) {
    return Row(
      children: [
        Text(
          l10n.jobsCommentsTitle,
          style: AdaptiveFonts.soraLike(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        if (widget.comments.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F1FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${widget.comments.length}',
              style: AdaptiveFonts.soraLike(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── error ────────────────────────────────────────────────────────────────

  Widget _buildError(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.error!,
          style: AdaptiveFonts.soraLike(
            fontSize: 12,
            color: const Color(0xFF7A8EA4),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: widget.onRetry ?? () {},
          child: Text(l10n.commonRetry),
        ),
      ],
    );
  }

  // ── top-level comment card ───────────────────────────────────────────────

  Widget _buildCommentCard(
    Map<String, dynamic> comment,
    AppLocalizations l10n,
  ) {
    final commentId = (comment['id'] ?? '').toString();
    final authorName = (comment['authorName'] ?? '').toString().trim();
    final commentUserId = (comment['userId'] ?? '').toString();
    final isOwner =
        widget.ownerUserId != null &&
        commentUserId.isNotEmpty &&
        commentUserId == widget.ownerUserId;
    final translatedMessage = (comment['message'] ?? '').toString().trim();
    final originalMessage = comment['originalMessage'] as String?;
    final hasTranslation = originalMessage != null && originalMessage.isNotEmpty;
    final showingOriginal = _showingOriginal['c_$commentId'] == true;
    final message = (hasTranslation && showingOriginal) ? originalMessage : translatedMessage;
    final createdAt = (comment['createdAt'] ?? '').toString();
    final rawReplies = (comment['replies'] as List?) ?? const [];
    final replies = rawReplies
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();

    final displayName =
        authorName.isEmpty ? 'User #$commentId' : authorName;
    final initials = _initials(displayName);
    final avatarUrl = (comment['authorAvatar'] as String?)?.trim().isNotEmpty == true
        ? (comment['authorAvatar'] as String).trim()
        : null;

    final totalReplies = replies.length;
    final isExpanded = _expandedReplies['c_$commentId'] == true;
    final hasReplyInput = _activeReplyInteractionId == commentId;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD0DEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── commenter row ────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatar(initials, isOwner: isOwner, avatarUrl: avatarUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isOwner) ...[_buildAuthorBadge(l10n), const SizedBox(width: 5)],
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
                          _formatDate(createdAt),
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
                    if (hasTranslation) ...[
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () => setState(() {
                          _showingOriginal['c_$commentId'] = !showingOriginal;
                        }),
                        child: Text(
                          showingOriginal
                              ? l10n.hideOriginalButton
                              : l10n.showOriginalButton,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 11,
                            color: const Color(0xFF2E6DA4),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // ── toggle + "Reply" row ─────────────────────────────────────────
          if (totalReplies > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() {
                      final closing = isExpanded;
                      _expandedReplies['c_$commentId'] = !isExpanded;
                      if (closing) {
                        // сбрасываем вложенные ветки чтобы при следующем открытии они были свёрнуты
                        for (final r in replies) {
                          final id = (r['id'] ?? '').toString();
                          _expandedReplies.remove('r_$id');
                        }
                        if (_activeReplyInteractionId == commentId) {
                          _closeReplyInput();
                        }
                      }
                    });
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: const Color(0xFF2E6DA4),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        isExpanded
                            ? l10n.jobsHideReplies
                            : l10n.chatActivityShowReplies(totalReplies),
                        style: AdaptiveFonts.soraLike(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2E6DA4),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _buildReplyButton(commentId, displayName, hasReplyInput, l10n),
              ],
            ),
          ] else ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Spacer(),
                _buildReplyButton(commentId, displayName, hasReplyInput, l10n),
              ],
            ),
          ],

          // ── expanded reply tree ──────────────────────────────────────────
          if (isExpanded && totalReplies > 0) ...[
            const SizedBox(height: 10),
            const Divider(color: Color(0xFFF0F4F8), thickness: 1),
            const SizedBox(height: 4),
            ..._buildReplyTree(
              replies: replies,
              commentId: commentId,
              parentId: null,
              depth: 0,
              l10n: l10n,
            ),
          ],

          // ── reply input ──────────────────────────────────────────────────
          if (hasReplyInput && _activeReplyParentReplyId == null) ...[
            const SizedBox(height: 10),
            _buildReplyInput(l10n),
          ],
        ],
      ),
    );
  }

  // ── threaded reply tree ───────────────────────────────────────────────────

  /// Builds direct children of [parentId] (null = direct replies to comment).
  /// Each reply with children gets its own "show N replies" toggle.
  List<Widget> _buildReplyTree({
    required List<Map<String, dynamic>> replies,
    required String commentId,
    required String? parentId,
    required int depth,
    required AppLocalizations l10n,
  }) {
    final children = replies.where((r) {
      final rParent = r['parentReplyId']?.toString();
      return parentId == null ? rParent == null : rParent == parentId;
    }).toList();

    if (children.isEmpty) return const [];

    final result = <Widget>[];
    for (final reply in children) {
      final replyId = (reply['id'] ?? '').toString();
      final grandchildren = replies.where((r) {
        final rParent = r['parentReplyId']?.toString();
        return rParent == replyId;
      }).toList();
      final isReplyExpanded = _expandedReplies['r_$replyId'] == true;

      result.add(_buildReplyTile(
        reply: reply,
        commentId: commentId,
        depth: depth,
        childCount: grandchildren.length,
        isExpanded: isReplyExpanded,
        l10n: l10n,
      ));

      // Show children inline only when this reply is expanded
      if (isReplyExpanded && grandchildren.isNotEmpty) {
        result.addAll(_buildReplyTree(
          replies: replies,
          commentId: commentId,
          parentId: replyId,
          depth: depth + 1,
          l10n: l10n,
        ));
      }
    }
    return result;
  }

  Widget _buildReplyTile({
    required Map<String, dynamic> reply,
    required String commentId,
    required int depth,
    required int childCount,
    required bool isExpanded,
    required AppLocalizations l10n,
  }) {
    final replyId = (reply['id'] ?? '').toString();
    final authorName = (reply['authorName'] ?? '').toString().trim();
    final replyUserId = (reply['userId'] ?? '').toString();
    final translatedReplyMsg = (reply['message'] ?? '').toString().trim();
    final originalReplyMsg = reply['originalMessage'] as String?;
    final hasReplyTranslation = originalReplyMsg != null && originalReplyMsg.isNotEmpty;
    final showingReplyOriginal = _showingOriginal['r_$replyId'] == true;
    final message = (hasReplyTranslation && showingReplyOriginal) ? originalReplyMsg : translatedReplyMsg;
    final createdAt = (reply['createdAt'] ?? '').toString();
    final displayName = authorName.isEmpty ? 'User' : authorName;
    final initials = _initials(displayName);
    final replyAvatarUrl = (reply['authorAvatar'] as String?)?.trim().isNotEmpty == true
        ? (reply['authorAvatar'] as String).trim()
        : null;
    final isOwner =
        widget.ownerUserId != null && replyUserId == widget.ownerUserId;
    final isReplyInputTarget = _activeReplyInteractionId == commentId &&
        _activeReplyParentReplyId == replyId;

    final indent = (depth.clamp(0, 3) * 16).toDouble();
    final activeReplyColor = const Color(0xFF2E6DA4);
    final mutedColor = const Color(0xFF7A8EA4);

    return Padding(
      padding: EdgeInsets.only(top: 8, left: indent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatar(initials, size: 26, isOwner: isOwner, avatarUrl: replyAvatarUrl),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── header: badge · name · date · reply ──────────────
                    Row(
                      children: [
                        if (isOwner) ...[
                          _buildAuthorBadge(l10n),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1E3552),
                            ),
                          ),
                        ),
                        Text(
                          _formatDate(createdAt),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 10,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // "Reply" — compact icon-only tap target
                        GestureDetector(
                          onTap: () {
                            if (isReplyInputTarget) {
                              _closeReplyInput();
                            } else {
                              _openReplyInput(
                                commentId,
                                parentReplyId: replyId,
                                targetAuthor: displayName,
                              );
                            }
                          },
                          child: Icon(
                            Icons.reply_rounded,
                            size: 16,
                            color: isReplyInputTarget
                                ? activeReplyColor
                                : mutedColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 13,
                        height: 1.4,
                        color: const Color(0xFF3A4F64),
                      ),
                    ),
                    if (hasReplyTranslation) ...[
                      const SizedBox(height: 3),
                      GestureDetector(
                        onTap: () => setState(() {
                          _showingOriginal['r_$replyId'] = !showingReplyOriginal;
                        }),
                        child: Text(
                          showingReplyOriginal
                              ? l10n.hideOriginalButton
                              : l10n.showOriginalButton,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 10,
                            color: const Color(0xFF2E6DA4),
                          ),
                        ),
                      ),
                    ],
                    // ── children toggle (only when there are children) ───
                    if (childCount > 0) ...[
                      const SizedBox(height: 3),
                      GestureDetector(
                        onTap: () => setState(
                          () => _expandedReplies['r_$replyId'] = !isExpanded,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: activeReplyColor,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              isExpanded
                                  ? l10n.jobsHideReplies
                                  : l10n.chatActivityShowReplies(childCount),
                              style: AdaptiveFonts.soraLike(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: activeReplyColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (isReplyInputTarget) ...[
            const SizedBox(height: 6),
            _buildReplyInput(l10n),
          ],
        ],
      ),
    );
  }

  // ── reply button ──────────────────────────────────────────────────────────

  Widget _buildReplyButton(
    String commentId,
    String displayName,
    bool hasReplyInput,
    AppLocalizations l10n,
  ) {
    final isActive = hasReplyInput && _activeReplyParentReplyId == null;
    return GestureDetector(
      onTap: () {
        if (isActive) {
          _closeReplyInput();
        } else {
          _openReplyInput(commentId, targetAuthor: displayName);
        }
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.reply_rounded,
            size: 16,
            color: isActive ? const Color(0xFF2E6DA4) : const Color(0xFF7A8EA4),
          ),
          const SizedBox(width: 4),
          Text(
            l10n.chatActivityReplyTooltip,
            style: AdaptiveFonts.soraLike(
              fontSize: 13,
              color: isActive ? const Color(0xFF2E6DA4) : const Color(0xFF7A8EA4),
            ),
          ),
        ],
      ),
    );
  }

  // ── reply input ───────────────────────────────────────────────────────────

  Widget _buildReplyInput(AppLocalizations l10n) {
    final hintText = _activeReplyTargetAuthor != null
        ? l10n.jobsReplyToHint(_activeReplyTargetAuthor!)
        : l10n.jobsYourCommentHint;

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F2FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBDD0E8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: ValueKey('reply-input-$_replyVersion'),
              autofocus: true,
              maxLines: 1,
              onChanged: (v) => _replyDraft = v,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                color: const Color(0xFF1E3552),
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFE8F2FF),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: hintText,
                hintStyle: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            ),
          ),
          if (_isSendingReply)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            GestureDetector(
              onTap: _submitReply,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: SvgPicture.asset(
                  'assets/icons/send_btn.svg',
                  width: 20,
                  height: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── avatar ────────────────────────────────────────────────────────────────

  Widget _buildAvatar(String initials, {double size = 36, bool isOwner = false, String? avatarUrl}) {
    final resolvedUrl = avatarUrl != null ? ApiConstants.resolveMediaUrl(avatarUrl) : null;
    if (resolvedUrl != null) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: resolvedUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (ctx, url) => _buildInitialsAvatar(initials, size: size, isOwner: isOwner),
          errorWidget: (ctx, url, e) => _buildInitialsAvatar(initials, size: size, isOwner: isOwner),
        ),
      );
    }
    return _buildInitialsAvatar(initials, size: size, isOwner: isOwner);
  }

  Widget _buildInitialsAvatar(String initials, {double size = 36, bool isOwner = false}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isOwner ? const Color(0xFF2E6DA4) : const Color(0xFFE8F1FA),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: AdaptiveFonts.soraLike(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          color: isOwner ? Colors.white : const Color(0xFF2E6DA4),
        ),
      ),
    );
  }

  // ── "Author" badge ────────────────────────────────────────────────────────

  Widget _buildAuthorBadge(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F1FA),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        l10n.commonAuthorBadge,
        style: AdaptiveFonts.soraLike(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF2E6DA4),
        ),
      ),
    );
  }
}
