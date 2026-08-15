import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/router/route_names.dart';
import 'package:locallink/app/theme/app_colors.dart';
import 'package:locallink/features/chat/data/services/guest_support_service.dart';
import 'package:locallink/features/chat/presentation/widgets/message_input.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

/// Chat page for unauthenticated (guest) users contacting support.
///
/// Identifies the device via [GuestSupportService] using a persistent UUID.
/// Messages are polled every 5 seconds — no WebSocket required.
class GuestSupportChatPage extends StatefulWidget {
  const GuestSupportChatPage({super.key});

  @override
  State<GuestSupportChatPage> createState() => _GuestSupportChatPageState();
}

class _GuestSupportChatPageState extends State<GuestSupportChatPage> {
  final _service = getIt<GuestSupportService>();
  final _scrollController = ScrollController();

  List<GuestMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initSession() async {
    try {
      final result = await _service.startOrResume();
      if (mounted) {
        setState(() {
          _messages = result.messages;
          _loading = false;
        });
        _scrollToBottom();
        _startPolling();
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

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final messages = await _service.fetchMessages();
        if (!mounted) return;
        // Compare by last message id (not count) to catch edits/read receipts.
        final lastId = _messages.isNotEmpty ? _messages.last.id : -1;
        final incomingLastId = messages.isNotEmpty ? messages.last.id : -1;
        if (incomingLastId != lastId || messages.length != _messages.length) {
          setState(() => _messages = messages);
          if (incomingLastId != lastId) _scrollToBottom();
        }
      } on GuestSessionExpiredException {
        _pollTimer?.cancel();
        // Token expired while polling — restart the session silently.
        await _service.clearSession();
        await _initSession();
      }
    });
  }

  /// Reads the local file and stores it in [DefaultCacheManager] under the
  /// server-provided URL key. This makes [CachedNetworkImage] resolve the image
  /// from disk immediately after upload without an extra HTTP request.
  void _preCacheLocalFile(String localPath, String serverUrl) {
    File(localPath).readAsBytes().then((bytes) {
      DefaultCacheManager().putFile(
        serverUrl,
        bytes,
        fileExtension: localPath.split('.').last,
        maxAge: const Duration(days: 7),
      );
    }).catchError((_) {});
  }

  Future<void> _send(String text, List<ChatComposerAttachmentDraft> attachments) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty) return;

    setState(() => _sending = true);

    try {
      // Send text message first (if any).
      if (trimmed.isNotEmpty) {
        final msg = await _service.sendMessage(trimmed);
        if (mounted && msg != null) {
          setState(() => _messages = [..._messages, msg]);
          _scrollToBottom();
        } else if (mounted && trimmed.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.commonErrGeneric)),
          );
        }
      }

      // Send each attachment sequentially.
      for (final attachment in attachments) {
        final msg = await _service.sendFile(attachment.filePath);
        if (mounted && msg != null) {
          // Pre-populate the cache so the image renders immediately without
          // waiting for an HTTP round-trip after a successful upload.
          if (msg.type == 'image' && msg.mediaUrl != null) {
            _preCacheLocalFile(attachment.filePath, msg.mediaUrl!);
          }
          setState(() => _messages = [..._messages, msg]);
          _scrollToBottom();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.commonErrGeneric)),
          );
        }
      }
    } on GuestSessionExpiredException {
      await _service.clearSession();
      if (mounted) {
        setState(() {
          _loading = true;
          _error = null;
          _messages = [];
        });
        await _initSession();
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendVoice(String filePath, int durationSeconds) async {
    setState(() => _sending = true);
    try {
      final msg = await _service.sendVoice(filePath, durationSeconds);
      if (mounted) {
        if (msg != null) {
          setState(() => _messages = [..._messages, msg]);
          _scrollToBottom();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.commonErrGeneric)),
          );
        }
      }
    } on GuestSessionExpiredException {
      await _service.clearSession();
      if (mounted) await _initSession();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : const Color(0xFFF1F5FA),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isDark ? AppColors.cardDark : const Color(0xFFF7F9FC),
        titleSpacing: 0,
        toolbarHeight: 68,
        automaticallyImplyLeading: false,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2A3142) : const Color(0xFFEAF0F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: isDark ? Colors.white : const Color(0xFF1E3552),
            ),
          ),
        ),
        title: GestureDetector(
          onTap: () => context.push(RouteNames.supportProfile),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFFE3EDF7),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      size: 20,
                      color: Color(0xFF2E6DA4),
                    ),
                  ),
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4CAF50),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? AppColors.cardDark : const Color(0xFFF7F9FC),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Text(
                          l10n.profileSectionSupport,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : const Color(0xFF1E3552),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: Color(0xFF2E6DA4),
                        ),
                      ],
                    ),
                    Text(
                      l10n.chatOnline,
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 13,
                        color: const Color(0xFF4CAF50),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          _GuestBanner(onLogin: () => context.go(RouteNames.profile)),
          Expanded(child: _buildBody(theme, isDark)),
          MessageInput(
            onSend: _send,
            onSendVoice: _sendVoice,
            enabled: !_sending,
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme, bool isDark) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.wifi_off_rounded,
                size: 48,
                color: theme.colorScheme.onSurface.withOpacity(0.3),
              ),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context)!.commonErrGeneric,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _initSession();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(AppLocalizations.of(context)!.commonRetry),
              ),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 56,
                color: theme.colorScheme.onSurface.withOpacity(0.2),
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context)!.guestSupportWelcome,
                textAlign: TextAlign.center,
                style: AdaptiveFonts.inderLike(
                  fontSize: 15,
                  color: theme.colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: _messages.length,
      itemBuilder: (context, index) => _MessageBubble(
        message: _messages[index],
        isDark: isDark,
      ),
    );
  }

}

// ─── Guest banner ─────────────────────────────────────────────────────────────

class _GuestBanner extends StatelessWidget {
  final VoidCallback onLogin;
  const _GuestBanner({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      color: const Color(0xFF2E6DA4).withOpacity(0.08),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: Color(0xFF2E6DA4),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.guestSupportBannerText,
              style: AdaptiveFonts.inderLike(
                fontSize: 12,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ),
          GestureDetector(
            onTap: onLogin,
            child: Text(
              l10n.guestSupportLoginHint,
              style: AdaptiveFonts.inderLike(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Message bubble ───────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final GuestMessage message;
  final bool isDark;

  const _MessageBubble({required this.message, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    final bgMine = const Color(0xFF2E6DA4);
    final bgTheir = isDark ? const Color(0xFF2A3142) : const Color(0xFFEEF3F8);
    final textMine = Colors.white;
    final textTheir = isDark ? Colors.white : const Color(0xFF1A2332);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isMine ? bgMine : bgTheir,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMine ? 18 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            _buildContent(message, isMine ? textMine : textTheir, isMine),
            const SizedBox(height: 3),
            Text(
              _formatTime(message.sentAt),
              style: AdaptiveFonts.inderLike(
                fontSize: 10,
                color: (isMine ? textMine : textTheir).withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(GuestMessage msg, Color textColor, bool isMine) {
    final url = msg.mediaUrl;

    if (msg.type == 'audio') {
      if (url != null && url.isNotEmpty) {
        return _GuestAudioPlayer(
          audioUrl: url,
          durationSeconds: msg.durationSeconds,
          isMine: isMine,
        );
      }
      // No URL yet — show a placeholder with duration if available.
      final seconds = msg.durationSeconds ?? 0;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mic_rounded, size: 18, color: textColor.withOpacity(0.85)),
          const SizedBox(width: 6),
          _WaveformPlaceholder(color: textColor),
          const SizedBox(width: 8),
          Text(
            _formatDuration(seconds),
            style: AdaptiveFonts.inderLike(
              fontSize: 13,
              color: textColor.withOpacity(0.75),
            ),
          ),
        ],
      );
    }

    if (msg.type == 'image' && url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: _GuestRetryableImage(imageUrl: url),
      );
    }

    if ((msg.type == 'file' || msg.type == 'video') && url != null) {
      final name = msg.fileName ?? url.split('/').last;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            msg.type == 'video' ? Icons.video_file_outlined : Icons.insert_drive_file_outlined,
            size: 22,
            color: textColor.withOpacity(0.8),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              style: AdaptiveFonts.inderLike(fontSize: 13, color: textColor),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    return Text(
      msg.content,
      style: AdaptiveFonts.inderLike(fontSize: 14, color: textColor),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.toLocal().hour.toString().padLeft(2, '0');
    final m = dt.toLocal().minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ─── Guest audio player ───────────────────────────────────────────────────────

class _GuestAudioPlayer extends StatefulWidget {
  final String audioUrl;
  final int? durationSeconds;
  final bool isMine;

  const _GuestAudioPlayer({
    required this.audioUrl,
    required this.durationSeconds,
    required this.isMine,
  });

  @override
  State<_GuestAudioPlayer> createState() => _GuestAudioPlayerState();
}

class _GuestAudioPlayerState extends State<_GuestAudioPlayer> {
  AudioPlayer? _player;
  bool _isPlaying = false;
  bool _hasError = false;
  Duration _position = Duration.zero;
  Duration? _duration;

  @override
  void initState() {
    super.initState();
    if (widget.durationSeconds != null) {
      _duration = Duration(seconds: widget.durationSeconds!);
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_hasError) return;
    try {
      var player = _player;
      if (player == null) {
        player = AudioPlayer();
        _player = player;
        player.playerStateStream.listen((s) {
          if (!mounted) return;
          setState(() => _isPlaying = s.playing);
        });
        player.positionStream.listen((p) {
          if (!mounted) return;
          setState(() => _position = p);
        });
        player.durationStream.listen((d) {
          if (!mounted || d == null || d == Duration.zero) return;
          setState(() => _duration = d);
        });
        final uri = Uri.tryParse(widget.audioUrl);
        final isRemote = uri != null &&
            (uri.scheme == 'http' || uri.scheme == 'https');
        if (isRemote) {
          await player.setUrl(widget.audioUrl);
        } else {
          await player.setFilePath(widget.audioUrl);
        }
      }
      if (_isPlaying) {
        await player.pause();
      } else {
        final total = _duration;
        if (total != null && _position >= total - const Duration(milliseconds: 250)) {
          await player.seek(Duration.zero);
        }
        await player.play();
      }
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  String _fmt(Duration d) {
    final mm = d.inMinutes.toString().padLeft(2, '0');
    final ss = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final total = _duration ?? Duration.zero;
    final current = _position > total && total > Duration.zero ? total : _position;
    final progress = total.inMilliseconds <= 0
        ? 0.0
        : current.inMilliseconds / total.inMilliseconds;
    final accent = widget.isMine ? Colors.white : const Color(0xFF2E6DA4);

    return SizedBox(
      width: 200,
      child: Row(
        children: [
          IconButton(
            onPressed: _hasError ? null : _toggle,
            icon: Icon(
              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: accent,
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
                    color: accent,
                    backgroundColor: accent.withOpacity(0.25),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isPlaying
                      ? '${_fmt(current)} / ${_fmt(total)}'
                      : _fmt(total),
                  style: TextStyle(fontSize: 11, color: accent.withOpacity(0.8)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Retryable image ──────────────────────────────────────────────────────────

class _GuestRetryableImage extends StatefulWidget {
  final String imageUrl;
  const _GuestRetryableImage({required this.imageUrl});

  @override
  State<_GuestRetryableImage> createState() => _GuestRetryableImageState();
}

class _GuestRetryableImageState extends State<_GuestRetryableImage> {
  static const int _maxRetries = 4;
  int _attempt = 0;
  bool _retrying = false;

  void _scheduleRetry() {
    if (_attempt >= _maxRetries || _retrying || !mounted) return;
    _retrying = true;
    final delay = Duration(seconds: 1 << _attempt); // 1s, 2s, 4s, 8s
    Future.delayed(delay, () {
      if (!mounted) return;
      setState(() { _attempt++; _retrying = false; });
    });
  }

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      key: ValueKey('${widget.imageUrl}_$_attempt'),
      imageUrl: widget.imageUrl,
      width: 200,
      fit: BoxFit.cover,
      placeholder: (_, __) => const SizedBox(
        width: 200,
        height: 120,
        child: ColoredBox(
          color: Color(0xFFEAF0F6),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
      errorWidget: (_, __, ___) {
        _scheduleRetry();
        return SizedBox(
          width: 200,
          height: 80,
          child: ColoredBox(
            color: const Color(0xFFEAF0F6),
            child: Center(
              child: _attempt < _maxRetries
                  ? const CircularProgressIndicator(strokeWidth: 2)
                  : const Icon(Icons.broken_image_outlined),
            ),
          ),
        );
      },
    );
  }
}

// ─── Waveform placeholder ─────────────────────────────────────────────────────

class _WaveformPlaceholder extends StatelessWidget {
  final Color color;
  const _WaveformPlaceholder({required this.color});

  @override
  Widget build(BuildContext context) {
    const heights = [8.0, 14.0, 10.0, 16.0, 8.0, 12.0, 6.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: heights
          .map(
            (h) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Container(
                width: 3,
                height: h,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
