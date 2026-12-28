import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../theme/appearance.dart';

/// A nested tab strip owns a horizontal gesture only when a sibling exists
/// in that direction. At its edge the surrounding main-tab recognizer wins.
/// Charts, horizontal controls, vertical scrolling and the system Back
/// gesture all remain ahead of both navigation recognizers.
class DirectionalSubTabSwipe extends StatefulWidget {
  const DirectionalSubTabSwipe({
    super.key,
    required this.index,
    required this.count,
    required this.onChanged,
    required this.child,
    required this.header,
  });

  final int index;
  final int count;
  final ValueChanged<int> onChanged;
  final Widget child;

  /// Stationary controls participate in gesture recognition but never translate.
  final Widget header;

  @override
  State<DirectionalSubTabSwipe> createState() => _DirectionalSubTabSwipeState();
}

class _DirectionalSubTabSwipeState extends State<DirectionalSubTabSwipe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _position = AnimationController.unbounded(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  double _distance = 0;
  bool _settling = false;

  int _neighbor(double distance) {
    final forward = Directionality.of(context) == TextDirection.ltr
        ? distance < 0
        : distance > 0;
    return widget.index + (forward ? 1 : -1);
  }

  bool _canMove(double distance) {
    final next = _neighbor(distance);
    return distance != 0 && next >= 0 && next < widget.count;
  }

  @override
  void didUpdateWidget(covariant DirectionalSubTabSwipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index || _settling) return;
    // A direct tap on the stationary segmented control also moves its
    // content. Keep one live subtree so scroll controllers are not cloned.
    if (!HayPetAppearance.tabMotionEnabled(context)) {
      _position.value = 0;
      return;
    }
    final direction = widget.index > oldWidget.index ? 1.0 : -1.0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _position.value = direction * (rtl ? -.22 : .22);
    _position.animateTo(0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _update(double distance, double width) {
    if (!HayPetAppearance.tabMotionEnabled(context)) return;
    _position.value =
        _canMove(distance) ? (distance / width).clamp(-.22, .22).toDouble() : 0;
  }

  Future<void> _finish(double width, double velocity,
      {bool cancelled = false}) async {
    final distance = _distance;
    _distance = 0;
    final next = _neighbor(distance);
    final commit = !cancelled &&
        _canMove(distance) &&
        (distance.abs() >= (width * .2).clamp(56.0, 96.0) ||
            (distance.abs() >= 40 &&
                velocity.abs() >= 550 &&
                velocity.sign == distance.sign));
    if (!HayPetAppearance.tabMotionEnabled(context)) {
      _position.value = 0;
      if (commit) widget.onChanged(next);
      return;
    }
    setState(() => _settling = true);
    try {
      if (commit) {
        // Commit the real record filter immediately, then bring its one
        // live subtree in from the opposite direction. No second timeline
        // is mounted and no ScrollController or GlobalKey is duplicated.
        widget.onChanged(next);
        _position.value = -distance.sign * .22;
      }
      await _position
          .animateTo(
            0,
            duration: const Duration(milliseconds: 170),
            curve: Curves.easeOutCubic,
          )
          .orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) {
        _position.value = 0;
        setState(() => _settling = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.systemGestureInsetsOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      return RawGestureDetector(
        key: const ValueKey('directional-sub-tab-swipe'),
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        gestures: {
          _SubTabDragRecognizer:
              GestureRecognizerFactoryWithHandlers<_SubTabDragRecognizer>(
            _SubTabDragRecognizer.new,
            (recognizer) {
              recognizer.width = width;
              recognizer.leftInset = math.max(24.0, insets.left);
              recognizer.rightInset = math.max(24.0, insets.right);
              recognizer.canMove =
                  (distance) => _settling || _canMove(distance);
              recognizer.gestureSettings =
                  MediaQuery.maybeGestureSettingsOf(context);
              recognizer.onlyAcceptDragOnThreshold = true;
              recognizer.dragStartBehavior = DragStartBehavior.down;
              recognizer.onStart = (_) {
                if (_settling) return;
                recognizer.cancelled = false;
                _position.stop();
                _position.value = 0;
                _distance = 0;
              };
              recognizer.onUpdate = (event) {
                if (_settling) return;
                _distance += event.primaryDelta ?? 0;
                _update(_distance, width);
              };
              recognizer.onCancel = () {
                if (_settling) return;
                if (_position.value != 0) _finish(width, 0, cancelled: true);
                _distance = 0;
              };
              recognizer.onEnd = (event) {
                if (_settling) return;
                _finish(width, event.primaryVelocity ?? 0,
                    cancelled: recognizer.cancelled);
              };
            },
          ),
        },
        child: Column(
          children: [
            widget.header,
            Expanded(
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: _position,
                  child: widget.child,
                  builder: (context, child) => Transform.translate(
                    key: const ValueKey('sub-tab-translation'),
                    offset: Offset(_position.value * width, 0),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _SubTabDragRecognizer extends HorizontalDragGestureRecognizer {
  double width = 0;
  double leftInset = 24;
  double rightInset = 24;
  bool cancelled = false;
  bool Function(double) canMove = (_) => false;

  bool _inside(Offset point) =>
      point.dx >= leftInset && point.dx <= width - rightInset;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      _inside(event.localPosition) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      _inside(event.localPosition) && super.isPointerPanZoomAllowed(event);

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) cancelled = true;
    super.handleEvent(event);
  }

  // The child wins just ahead of the surrounding main tab, but only when
  // this direction has a valid sibling. Other interactive controls win first.
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved.abs() >
          computePanSlop(pointerDeviceKind, gestureSettings) + .5 &&
      canMove(globalDistanceMoved);
}
