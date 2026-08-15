import 'dart:ui';
import 'package:flutter/material.dart';

/// Shows a full-screen photo overlay with blurred + darkened background.
/// Tap the photo again to dismiss.
void showFullScreenPhotoViewer({
  required BuildContext context,
  required int initialIndex,
  required int count,
  required Widget Function(BuildContext context, int index) imageBuilder,
}) {
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: '',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (ctx, animation, _, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
    pageBuilder: (ctx, _, __) => _FullScreenPhotoViewer(
      initialIndex: initialIndex,
      count: count,
      imageBuilder: imageBuilder,
    ),
  );
}

// ---------------------------------------------------------------------------

class _FullScreenPhotoViewer extends StatefulWidget {
  const _FullScreenPhotoViewer({
    required this.initialIndex,
    required this.count,
    required this.imageBuilder,
  });

  final int initialIndex;
  final int count;
  final Widget Function(BuildContext context, int index) imageBuilder;

  @override
  State<_FullScreenPhotoViewer> createState() => _FullScreenPhotoViewerState();
}

class _FullScreenPhotoViewerState extends State<_FullScreenPhotoViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // ── Blurred + darkened background ──────────────────────────────
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.6),
            ),
          ),
        ),

        // ── Photos (tap to dismiss, pinch/pan to zoom) ────────────────
        PageView.builder(
          controller: _pageController,
          itemCount: widget.count,
          onPageChanged: (i) => setState(() => _currentIndex = i),
          itemBuilder: (context, index) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _close,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 48),
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 5.0,
                    panEnabled: true,
                    scaleEnabled: true,
                    child: widget.imageBuilder(context, index),
                  ),
                ),
              ),
            );
          },
        ),

        // ── Dot indicator ──────────────────────────────────────────────
        if (widget.count > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.count, (i) {
                final active = i == _currentIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: active ? 20 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}
