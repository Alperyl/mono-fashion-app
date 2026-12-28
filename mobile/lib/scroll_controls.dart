import 'package:material_ui/material_ui.dart';

import 'kolekt_theme.dart';

/// The pinned store selector stays between two sliding rows. Only the vertical list
/// drives the controls, never a horizontal shelf or a programmatic brand jump.
class ScrollControls extends StatefulWidget {
  const ScrollControls({
    super.key,
    this.header,
    this.pinned,
    this.controlsHeight = 50,
    required this.controls,
    required this.body,
    required this.resultsKey,
  });

  final Widget? header;
  // A jump past the expanded inset only needs to clear the visible rows.
  final Widget Function(double hiddenHeight)? pinned;
  final double controlsHeight;
  final Widget controls;
  final Widget Function(double topInset) body;
  final Object resultsKey;

  @override
  State<ScrollControls> createState() => _ScrollControlsState();
}

class _ScrollControlsState extends State<ScrollControls> {
  static const hideDistance = 48.0;
  static const revealDistance = 24.0;
  static const titleHeight = 48.0;
  static const railHeight = 74.0;
  final visible = ValueNotifier<bool>(true);
  double travel = 0;

  @override
  void didUpdateWidget(ScrollControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resultsKey != widget.resultsKey) {
      visible.value = true;
      travel = 0;
    }
  }

  bool onScroll(ScrollNotification event) {
    final metrics = event.metrics;
    if (event.depth != 0 || metrics.axis != Axis.vertical) return false;
    if (event is ScrollStartNotification || event is ScrollEndNotification) {
      travel = 0;
    }
    if (event is! ScrollUpdateNotification) return false;
    if (metrics.extentBefore <= 0) {
      travel = 0;
      visible.value = true;
      return false;
    }
    if (event.dragDetails == null || metrics.outOfRange) return false;
    final delta = event.scrollDelta ?? 0;
    if (delta == 0) return false;
    if (travel.sign != delta.sign) travel = 0;
    travel += delta;
    if (visible.value && travel >= hideDistance) {
      travel = 0;
      visible.value = false;
    } else if (!visible.value && travel <= -revealDistance) {
      travel = 0;
      visible.value = true;
    }
    return false;
  }

  @override
  void dispose() {
    visible.dispose();
    super.dispose();
  }

  Widget sliding(Widget content, double height) => ValueListenableBuilder<bool>(
    valueListenable: visible,
    child: SizedBox(height: height, child: content),
    builder: (context, shown, child) => TweenAnimationBuilder<double>(
      tween: Tween(end: shown ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (_, factor, child) => ClipRect(
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: factor,
          child: child,
        ),
      ),
      child: ExcludeSemantics(
        excluding: !shown,
        child: IgnorePointer(ignoring: !shown, child: child),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final slidingHeight =
        (widget.header == null ? 0.0 : titleHeight) + widget.controlsHeight;
    // This is scrollable padding, never a function of the animation progress.
    final totalExpandedHeaderHeight =
        slidingHeight + (widget.pinned == null ? 0.0 : railHeight) + 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: onScroll,
          child: widget.body(totalExpandedHeaderHeight),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ColoredBox(
            color: context.kolektColors.background,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.header != null) sliding(widget.header!, titleHeight),
                if (widget.pinned != null)
                  SizedBox(
                    height: railHeight,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: visible,
                      builder: (_, shown, _) =>
                          widget.pinned!(shown ? 0 : slidingHeight),
                    ),
                  ),
                sliding(widget.controls, widget.controlsHeight),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: context.kolektColors.border,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
