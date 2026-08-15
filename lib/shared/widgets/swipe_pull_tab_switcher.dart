import 'dart:async';

import 'package:flutter/material.dart';

typedef SwipeTabCallback = void Function();

class SwipePullTabSwitcher extends StatefulWidget {
  final Widget child;
  final WidgetBuilder? leftPreviewBuilder;
  final WidgetBuilder? rightPreviewBuilder;
  final SwipeTabCallback? onSwipeLeft;
  final SwipeTabCallback? onSwipeRight;
  final double maxPullPx;
  final double switchDistancePx;
  final double velocityThreshold;

  const SwipePullTabSwitcher({
    super.key,
    required this.child,
    this.leftPreviewBuilder,
    this.rightPreviewBuilder,
    this.onSwipeLeft,
    this.onSwipeRight,
    this.maxPullPx = 84,
    this.switchDistancePx = 68,
    this.velocityThreshold = 300,
  });

  @override
  State<SwipePullTabSwitcher> createState() => _SwipePullTabSwitcherState();
}

class _SwipePullTabSwitcherState extends State<SwipePullTabSwitcher> {
  double _dragOffsetPx = 0;
  bool _isDragging = false;
  bool _isAnimatingTransition = false;
  Widget? _leftPreviewCache;
  Widget? _rightPreviewCache;

  @override
  void didUpdateWidget(covariant SwipePullTabSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    final buildersChanged =
        oldWidget.leftPreviewBuilder != widget.leftPreviewBuilder ||
        oldWidget.rightPreviewBuilder != widget.rightPreviewBuilder;

    if (buildersChanged && !_isDragging && !_isAnimatingTransition) {
      _leftPreviewCache = null;
      _rightPreviewCache = null;
    }
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    if (_isAnimatingTransition) {
      return;
    }

    _isDragging = true;
    final next = _dragOffsetPx + details.delta.dx;
    setState(() {
      _dragOffsetPx = next.clamp(-widget.maxPullPx, widget.maxPullPx);
    });
  }

  Future<void> _handleHorizontalDragEnd(DragEndDetails details) async {
    if (_isAnimatingTransition) {
      return;
    }

    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0;
    final draggedEnough = _dragOffsetPx.abs() >= widget.switchDistancePx;
    final fastEnough = velocity.abs() >= widget.velocityThreshold;

    int? direction;
    if (fastEnough) {
      direction = velocity < 0 ? -1 : 1;
    } else if (draggedEnough) {
      direction = _dragOffsetPx < 0 ? -1 : 1;
    }

    if (direction == null) {
      setState(() {
        _dragOffsetPx = 0;
        _leftPreviewCache = null;
        _rightPreviewCache = null;
      });
      return;
    }

    final callback = direction < 0 ? widget.onSwipeLeft : widget.onSwipeRight;
    if (callback == null) {
      setState(() {
        _dragOffsetPx = 0;
        _leftPreviewCache = null;
        _rightPreviewCache = null;
      });
      return;
    }

    _isAnimatingTransition = true;
    final width = context.size?.width ?? MediaQuery.sizeOf(context).width;
    final settleOffset = direction < 0 ? -width : width;

    setState(() {
      _dragOffsetPx = settleOffset;
    });
    await Future<void>.delayed(const Duration(milliseconds: 140));

    if (!mounted) {
      return;
    }

    callback();

    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (!mounted) {
      return;
    }

    // Reset offset without reverse animation to avoid bouncing back to old page.
    setState(() {
      _isDragging = true;
      _dragOffsetPx = 0;
    });

    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (!mounted) {
      return;
    }

    setState(() {
      _isDragging = false;
      _leftPreviewCache = null;
      _rightPreviewCache = null;
    });

    _isAnimatingTransition = false;
  }

  Widget? _resolvePreviewChild(BuildContext context) {
    if (_dragOffsetPx < 0 && widget.leftPreviewBuilder != null) {
      _leftPreviewCache ??= widget.leftPreviewBuilder!(context);
      return _leftPreviewCache;
    }

    if (_dragOffsetPx > 0 && widget.rightPreviewBuilder != null) {
      _rightPreviewCache ??= widget.rightPreviewBuilder!(context);
      return _rightPreviewCache;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final previewChild = _resolvePreviewChild(context);
        double previewOffset = 0;

        if (_dragOffsetPx < 0 && previewChild != null) {
          previewOffset = width + _dragOffsetPx;
        } else if (_dragOffsetPx > 0 && previewChild != null) {
          previewOffset = -width + _dragOffsetPx;
        }

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: _handleHorizontalDragUpdate,
          onHorizontalDragEnd: (details) {
            unawaited(_handleHorizontalDragEnd(details));
          },
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (previewChild != null)
                  AnimatedContainer(
                    duration: _isDragging
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    transform: Matrix4.translationValues(previewOffset, 0, 0),
                    child: previewChild,
                  ),
                AnimatedContainer(
                  duration: _isDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  transform: Matrix4.translationValues(_dragOffsetPx, 0, 0),
                  child: widget.child,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
