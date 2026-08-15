import 'dart:async';
import 'dart:io';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/image_picker_widget.dart';

class ChatComposerAttachmentDraft {
  final String filePath;
  final String fileName;
  final int sizeBytes;
  final String? mimeType;

  const ChatComposerAttachmentDraft({
    required this.filePath,
    required this.fileName,
    required this.sizeBytes,
    this.mimeType,
  });

  bool get isImage {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.bmp') ||
        lower.endsWith('.heic');
  }
}

class MessageInput extends StatefulWidget {
  final Future<void> Function(
    String text,
    List<ChatComposerAttachmentDraft> attachments,
  )
  onSend;
  final Future<void> Function(String filePath, int durationSeconds)? onSendVoice;
  final ValueChanged<bool>? onTypingChanged;
  final String? replyPreview;
  final String? listingAttachmentTitle;
  final String? listingAttachmentSubtitle;
  final String? listingAttachmentImageUrl;
  final VoidCallback? onCancelListingAttachment;
  final VoidCallback? onCancelReply;
  final bool enabled;
  final String? disabledHint;
  final bool isUploading;
  final double? uploadProgress;
  final String? uploadLabel;

  const MessageInput({
    Key? key,
    required this.onSend,
    this.onSendVoice,
    this.onTypingChanged,
    this.replyPreview,
    this.listingAttachmentTitle,
    this.listingAttachmentSubtitle,
    this.listingAttachmentImageUrl,
    this.onCancelListingAttachment,
    this.onCancelReply,
    this.enabled = true,
    this.disabledHint,
    this.isUploading = false,
    this.uploadProgress,
    this.uploadLabel,
  }) : super(key: key);

  @override
  State<MessageInput> createState() => _MessageInputState();
}

class _MessageInputState extends State<MessageInput> {
  final TextEditingController _ctrl = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final List<ChatComposerAttachmentDraft> _attachments =
      <ChatComposerAttachmentDraft>[];
  bool _hasText = false;
  bool _isSubmitting = false;
  bool _isRecording = false;
  bool _isRecordCanceled = false;
  // True while the user's finger is physically holding the voice button.
  // Used to detect if the finger was lifted during the async permission dialog.
  bool _longPressActive = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _recordingTimer;

  static const int _maxAttachmentBytes = 10 * 1024 * 1024;
  static const int _minVoiceBytes = 2048;
  static const int _maxVoiceSeconds = 120;
  static const int _maxImageAttachmentCount = 10;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final hasText = _ctrl.text.trim().isNotEmpty;
    widget.onTypingChanged?.call(hasText);
    if (_hasText != hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onTextChanged);
    _ctrl.dispose();
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!widget.enabled || _isSubmitting || widget.isUploading) return;
    final text = _ctrl.text.trim();
    if (text.isEmpty && _attachments.isEmpty) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await widget.onSend(text, List<ChatComposerAttachmentDraft>.from(_attachments));
      _ctrl.clear();
      setState(() {
        _attachments.clear();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _openAttachSheet() async {
    if (!widget.enabled || _isSubmitting || widget.isUploading || _isRecording) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AttachOptionTile(
                  icon: Icons.photo_library_outlined,
                  title: AppLocalizations.of(sheetContext)!.chatAttachGallery,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickFromGallery();
                  },
                ),
                _AttachOptionTile(
                  icon: Icons.camera_alt_outlined,
                  title: AppLocalizations.of(sheetContext)!.chatAttachCamera,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickFromCamera();
                  },
                ),
                _AttachOptionTile(
                  icon: Icons.insert_drive_file_outlined,
                  title: AppLocalizations.of(sheetContext)!.chatAttachFiles,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickFiles();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _requestPermissionWithRetry(
    Permission permission,
    String title,
    String message,
  ) async {
    while (mounted) {
      final status = await permission.request();
      if (status.isGranted) {
        return true;
      }

      final retry = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(AppLocalizations.of(dialogContext)!.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(AppLocalizations.of(dialogContext)!.commonRetry),
              ),
            ],
          );
        },
      );

      if (retry != true) {
        return false;
      }
    }

    return false;
  }

  Future<void> _pickFromGallery() async {
    final existingImageCount = _attachments.where((item) => item.isImage).length;
    final remainingSlots = _maxImageAttachmentCount - existingImageCount;
    if (remainingSlots <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatMaxImagesWarning)),
      );
      return;
    }

    final picked = await AppImagePicker.pickImages(
      context,
      picker: _imagePicker,
      remainingSlots: remainingSlots,
      imageQuality: 88,
      maxWidth: 1280,
      maxHeight: 1280,
      requestFullMetadata: false,
    );
    if (picked.isEmpty) {
      return;
    }

    await _addAttachmentPaths(picked.map((item) => item.path).toList());
  }

  Future<void> _pickFromCamera() async {
    final l10n = AppLocalizations.of(context)!;
    final granted = await _requestPermissionWithRetry(
      Permission.camera,
      l10n.chatPermissionRequired,
      l10n.chatCameraPermission,
    );
    if (!granted) {
      return;
    }

    final photo = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
    );
    if (photo == null) {
      return;
    }

    await _addAttachmentPaths([photo.path]);
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: false,
    );
    if (result == null || result.files.isEmpty) {
      return;
    }

    final paths = result.files
        .map((file) => file.path)
        .whereType<String>()
        .toList(growable: false);
    if (paths.isEmpty) {
      return;
    }

    await _addAttachmentPaths(paths);
  }

  Future<void> _addAttachmentPaths(List<String> filePaths) async {
    final added = <ChatComposerAttachmentDraft>[];

    for (final path in filePaths) {
      final trimmed = path.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      final file = File(trimmed);
      if (!await file.exists()) {
        continue;
      }

      final size = await file.length();
      if (size > _maxAttachmentBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.chatFileTooLarge(trimmed.split(Platform.pathSeparator).last),
              ),
            ),
          );
        }
        continue;
      }

      final fileName = trimmed.split(Platform.pathSeparator).last;
      final alreadyAdded = _attachments.any((item) => item.filePath == trimmed);
      if (alreadyAdded) {
        continue;
      }

      added.add(
        ChatComposerAttachmentDraft(
          filePath: trimmed,
          fileName: fileName,
          sizeBytes: size,
        ),
      );
    }

    if (added.isEmpty || !mounted) {
      return;
    }

    setState(() {
      _attachments.addAll(added);
    });
  }

  Future<void> _startVoiceRecording() async {
    if (_hasText || !widget.enabled || _isSubmitting || widget.isUploading || _isRecording) {
      return;
    }

    final l10nMic = AppLocalizations.of(context)!;
    final hasPermission = await _requestPermissionWithRetry(
      Permission.microphone,
      l10nMic.chatMicPermission,
      l10nMic.chatMicPermissionBody,
    );
    if (!hasPermission) {
      _longPressActive = false;
      return;
    }

    // The permission dialog is async — the user may have lifted their finger
    // while it was showing.  If so, skip starting the recording.
    if (!_longPressActive) {
      return;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final path =
          '${tempDir.path}${Platform.pathSeparator}chat_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
        ),
        path: path,
      );

      // Another check after the async start — finger might have been lifted
      // while AudioRecorder.start() was running.
      if (!_longPressActive) {
        try { await _audioRecorder.stop(); } catch (_) {}
        return;
      }

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || !_isRecording) {
          timer.cancel();
          return;
        }

        setState(() {
          _recordingDuration += const Duration(seconds: 1);
        });

        if (_recordingDuration.inSeconds >= _maxVoiceSeconds) {
          timer.cancel();
          _stopVoiceRecording(send: true);
        }
      });

      setState(() {
        _isRecording = true;
        _isRecordCanceled = false;
        _recordingDuration = Duration.zero;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatVoiceStartFailed)),
      );
    }
  }

  Future<void> _stopVoiceRecording({required bool send}) async {
    if (!_isRecording) {
      return;
    }

    _recordingTimer?.cancel();
    _recordingTimer = null;

    String? path;
    try {
      path = await _audioRecorder.stop();
    } catch (_) {
      path = null;
    }

    final shouldSend = send && !_isRecordCanceled;
    final durationSeconds = _recordingDuration.inSeconds.clamp(1, _maxVoiceSeconds);

    _longPressActive = false;
    setState(() {
      _isRecording = false;
      _isRecordCanceled = false;
      _recordingDuration = Duration.zero;
    });

    if (path == null || path.trim().isEmpty) {
      return;
    }

    if (!shouldSend) {
      unawaited(File(path).delete().catchError((_) => File(path!)));
      return;
    }

    final file = File(path);
    if (!await file.exists()) {
      return;
    }

    // Ensure recorder writer has finalized the file before reading size/uploading.
    final readyFile = await _waitForVoiceFileReady(file);
    if (readyFile == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatVoiceEmpty)),
      );
      return;
    }

    final size = await readyFile.length();
    if (size > _maxAttachmentBytes) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatVoiceTooLarge)),
      );
      unawaited(readyFile.delete().catchError((_) => readyFile));
      return;
    }

    if (size < _minVoiceBytes) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.chatVoiceTooShort)),
      );
      unawaited(readyFile.delete().catchError((_) => readyFile));
      return;
    }

    if (widget.onSendVoice == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });
    try {
      await widget.onSendVoice!(readyFile.path, durationSeconds);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<File?> _waitForVoiceFileReady(File file) async {
    var stableIterations = 0;
    var lastSize = -1;

    for (var attempt = 0; attempt < 10; attempt++) {
      if (!await file.exists()) {
        return null;
      }

      final size = await file.length();
      if (size > 0 && size == lastSize) {
        stableIterations += 1;
      } else {
        stableIterations = 0;
      }

      if (size > 0 && stableIterations >= 1) {
        return file;
      }

      lastSize = size;
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    if (!await file.exists()) {
      return null;
    }

    final finalSize = await file.length();
    return finalSize > 0 ? file : null;
  }

  void _onVoiceMove(LongPressMoveUpdateDetails details) {
    if (!_isRecording) {
      return;
    }

    // Cancel when finger is >80px to the left; un-cancel when it returns.
    final shouldCancel = details.offsetFromOrigin.dx < -80;
    if (shouldCancel != _isRecordCanceled) {
      setState(() {
        _isRecordCanceled = shouldCancel;
      });
    }
  }

  String _recordingTimerText() {
    final mm = _recordingDuration.inMinutes.toString().padLeft(2, '0');
    final ss = (_recordingDuration.inSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    // Allow sending when there is text OR attachments (even without text).
    final canSend = widget.enabled && (_hasText || _attachments.isNotEmpty);
    // Button appears active (blue) when it can send OR when voice recording
    // is available (no text typed, onSendVoice provided).
    final canVoice = widget.enabled &&
        !_hasText &&
        _attachments.isEmpty &&
        widget.onSendVoice != null &&
        !_isSubmitting;
    final buttonActive = canSend || canVoice || _isRecording;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 4, 10, bottomInset > 0 ? 6 : 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.isUploading)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.uploadLabel ?? AppLocalizations.of(context)!.chatUploading,
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 14,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: widget.uploadProgress,
                      minHeight: 4,
                      color: const Color(0xFF2E6DA4),
                      backgroundColor: const Color(0xFFD8E4EF),
                    ),
                  ],
                ),
              ),
            if (_isRecording)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: _isRecordCanceled
                      ? const Color(0xFFFDEDEC)
                      : const Color(0xFFEAF0F6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isRecordCanceled
                        ? const Color(0xFFE6B2AE)
                        : const Color(0xFFD6E0EA),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isRecordCanceled ? Icons.delete_outline : Icons.mic,
                      color: _isRecordCanceled
                          ? const Color(0xFFB6453A)
                          : const Color(0xFF2E6DA4),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isRecordCanceled
                            ? AppLocalizations.of(context)!.chatVoiceReleaseToCancel
                            : AppLocalizations.of(context)!.chatVoiceRecording(_recordingTimerText()),
                        style: AdaptiveFonts.imFellDwPicaLike(
                          fontSize: 14,
                          color: _isRecordCanceled
                              ? const Color(0xFFB6453A)
                              : const Color(0xFF1E3552),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_attachments.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0F6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD6E0EA)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _attachments
                        .asMap()
                        .entries
                        .map((entry) {
                          final index = entry.key;
                          final item = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _AttachmentChip(
                              item: item,
                              onRemove: () {
                                setState(() {
                                  _attachments.removeAt(index);
                                });
                              },
                            ),
                          );
                        })
                        .toList(growable: false),
                  ),
                ),
              ),
            if (widget.listingAttachmentTitle != null)
              _ComposerListingPreview(
                title: widget.listingAttachmentTitle!,
                subtitle: widget.listingAttachmentSubtitle,
                imageUrl: widget.listingAttachmentImageUrl,
                onClose: widget.onCancelListingAttachment,
              ),
            if (widget.replyPreview != null)
              _ComposerReplyPreview(
                preview: widget.replyPreview!,
                onClose: widget.onCancelReply,
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minHeight: 52),
                    decoration: BoxDecoration(
                      // Match the chat-page scaffold background so the
                      // input container blends with its surrounding block.
                      color: const Color(0xFFF1F5FA),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFD6E3F0),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: _openAttachSheet,
                            child: Ink(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF0F6),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: const Color(0xFFD2DEE9),
                                ),
                              ),
                              child: const Icon(
                                Icons.attach_file_rounded,
                                color: Color(0xFF47617A),
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _ctrl,
                            enabled: widget.enabled,
                            readOnly: !widget.enabled,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText:
                                  widget.enabled
                                      ? AppLocalizations.of(context)!.chatTypeMessageHintShort
                                      : (widget.disabledHint ??
                                            AppLocalizations.of(context)!.chatTypeMessageHint),
                              // Override the global theme's white fillColor so
                              // the text field matches the container background.
                              filled: true,
                              fillColor: const Color(0xFFF1F5FA),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 13,
                              ),
                              hintStyle: AdaptiveFonts.imFellDwPicaLike(
                                color: const Color(0xFF7A8EA4),
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            cursorColor: const Color(0xFF2E6DA4),
                            style: AdaptiveFonts.imFellDwPicaLike(
                              color: const Color(0xFF1E3552),
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                            ),
                            minLines: 1,
                            maxLines: 5,
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        // Extra right padding so text never touches the
                        // rounded corner of the container.
                        const SizedBox(width: 14),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  // Tap = send text/attachments.
                  onTap: canSend ? _send : null,
                  // Long-press = voice recording only when:
                  //  • no text AND no attachments (otherwise button is send)
                  //  • onSendVoice provided
                  onLongPressStart:
                      (_hasText ||
                              _attachments.isNotEmpty ||
                              widget.onSendVoice == null)
                          ? null
                          : (_) {
                              _longPressActive = true;
                              _startVoiceRecording();
                            },
                  onLongPressMoveUpdate:
                      (_hasText ||
                              _attachments.isNotEmpty ||
                              widget.onSendVoice == null)
                          ? null
                          : _onVoiceMove,
                  onLongPressEnd:
                      (_hasText ||
                              _attachments.isNotEmpty ||
                              widget.onSendVoice == null)
                          ? null
                          : (_) {
                              _longPressActive = false;
                              _stopVoiceRecording(send: true);
                            },
                  child: AnimatedScale(
                    // Scale up slightly while recording — tactile feedback.
                    scale: _isRecording ? 1.18 : 1.0,
                    duration: const Duration(milliseconds: 150),
                    child: AnimatedContainer(
                      width: 52,
                      height: 52,
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        gradient: buttonActive
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF2E6DA4), Color(0xFF3E80BB)],
                              )
                            : const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF88A7C5), Color(0xFF9AB7D1)],
                              ),
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x38406E98),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      // Show send icon when there is content to send
                      // (text OR attachments), mic icon otherwise.
                      child: Icon(
                        canSend ? Icons.send_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: canSend ? 22 : 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  final ChatComposerAttachmentDraft item;
  final VoidCallback onRemove;

  const _AttachmentChip({required this.item, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD6E0EA)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            item.isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined,
            size: 16,
            color: const Color(0xFF47617A),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              item.fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.imFellDwPicaLike(
                fontSize: 13,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onRemove,
            child: const Icon(
              Icons.close_rounded,
              size: 16,
              color: Color(0xFF5E748C),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _AttachOptionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF0F6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(icon, color: const Color(0xFF2E6DA4)),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 17,
                    color: const Color(0xFF1E3552),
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

class _ComposerListingPreview extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final VoidCallback? onClose;

  const _ComposerListingPreview({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final hasSubtitle = (subtitle ?? '').trim().isNotEmpty;
    final hasImage = (imageUrl ?? '').trim().isNotEmpty;
    const accent = Color(0xFF2E6DA4);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF2F7FD)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD6E0EA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x146D86A0),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 54,
              height: 54,
              child: hasImage
                  ? Image.network(
                      imageUrl!.trim(),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _previewPlaceholder(),
                    )
                  : _previewPlaceholder(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1F2E6DA4),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_offer_outlined,
                            size: 11,
                            color: accent,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            AppLocalizations.of(context)!.chatAttachment,
                            style: AdaptiveFonts.imFellDwPicaLike(
                              color: accent,
                              fontWeight: FontWeight.w400,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdaptiveFonts.imFellDwPicaLike(
                    fontSize: 16,
                    color: const Color(0xFF1E3552),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                if (hasSubtitle)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AdaptiveFonts.imFellDwPicaLike(
                        fontSize: 13,
                        color: const Color(0xFF5E748C),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF0F6),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              onPressed: onClose,
              icon: const Icon(
                Icons.close_rounded,
                size: 16,
                color: Color(0xFF5E748C),
              ),
              splashRadius: 16,
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEAF0F6), Color(0xFFDDE7F1)],
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.photo_outlined,
        size: 20,
        color: Color(0xFF5E748C),
      ),
    );
  }
}

class _ComposerReplyPreview extends StatelessWidget {
  final String preview;
  final VoidCallback? onClose;

  const _ComposerReplyPreview({required this.preview, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6E0EA)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.reply_rounded,
            size: 18,
            color: Color(0xFF5E748C),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.imFellDwPicaLike(
                fontSize: 14,
                color: const Color(0xFF1E3552),
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: Color(0xFF5E748C),
            ),
            splashRadius: 16,
          ),
        ],
      ),
    );
  }
}
