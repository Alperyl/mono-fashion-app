import 'package:material_ui/material_ui.dart';

/// Keep the store selector outside this widget. Only the outer vertical list
/// drives the controls, never a horizontal shelf or a programmatic brand jump.
class ScrollControls extends StatefulWidget {
  const ScrollControls({
    super.key,
    required this.controls,
    required this.body,
    required this.resultsKey,
  });

  final Widget controls;
  final Widget body;
  final Object resultsKey;

  @override
  State<ScrollControls> createState() => _ScrollControlsState();
}

class _ScrollControlsState extends State<ScrollControls> {
  static const hideDistance = 48.0;
  static const revealDistance = 24.0;
  final controlsKey = GlobalKey();
  bool visible = true;
  double travel = 0;

  @override
  void didUpdateWidget(ScrollControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resultsKey != widget.resultsKey) {
      visible = true;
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
      if (!visible) setState(() => visible = true);
      return false;
    }
    if (event.dragDetails == null || metrics.outOfRange) return false;
    final delta = event.scrollDelta ?? 0;
    if (delta == 0) return false;
    if (travel.sign != delta.sign) travel = 0;
    travel += delta;
    // Short lists must remain scrollable after the viewport grows.
    if (visible &&
        travel >= hideDistance &&
        metrics.maxScrollExtent >
            (controlsKey.currentContext?.size?.height ?? 0)) {
      travel = 0;
      setState(() => visible = false);
    } else if (!visible && travel <= -revealDistance) {
      travel = 0;
      setState(() => visible = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TweenAnimationBuilder<double>(
        tween: Tween(end: visible ? 1.0 : 0.0),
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
          key: controlsKey,
          excluding: !visible,
          child: IgnorePointer(ignoring: !visible, child: widget.controls),
        ),
      ),
      Expanded(
        child: NotificationListener<ScrollNotification>(
          onNotification: onScroll,
          child: widget.body,
        ),
      ),
    ],
  );
}
