import 'package:material_ui/material_ui.dart';
import '../kolekt_theme.dart';

/// The landing screen stays mounted through the reveal, including theme changes.
class EditorialLaunch extends StatefulWidget {
  const EditorialLaunch({super.key, required this.ready, required this.child});

  final bool ready;
  final Widget child;

  @override
  State<EditorialLaunch> createState() => _EditorialLaunchState();
}

class _EditorialLaunchState extends State<EditorialLaunch>
    with SingleTickerProviderStateMixin {
  static const reveal = .62;
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late final scale = Tween<double>(begin: 1.06, end: 1)
      .chain(
        CurveTween(
          curve: const Interval(reveal, 1, curve: Curves.easeOutCubic),
        ),
      )
      .animate(controller);
  bool finished = false;

  @override
  void initState() {
    super.initState();
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() => finished = true);
      }
    });
    if (!widget.ready) controller.addListener(_holdIfLoading);
    controller.forward();
  }

  // Only a slow local load extends the hold. Never reveal a blank screen.
  void _holdIfLoading() {
    if (controller.value < reveal) return;
    controller.removeListener(_holdIfLoading);
    controller.value = reveal;
  }

  @override
  void didUpdateWidget(EditorialLaunch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready && !oldWidget.ready) {
      controller.removeListener(_holdIfLoading);
      if (!controller.isAnimating && !finished) controller.forward();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ScaleTransition(
        scale: scale,
        child: RepaintBoundary(child: widget.child),
      ),
      if (!finished) EditorialSplashOverlay(progress: controller),
    ],
  );
}

class EditorialSplashOverlay extends StatelessWidget {
  const EditorialSplashOverlay({super.key, required this.progress});
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final colors = context.kolektColors;
    final mask = Tween<Offset>(begin: const Offset(0, 1.15), end: Offset.zero)
        .chain(
          CurveTween(
            curve: const Interval(0, .42, curve: Cubic(.16, 1, .3, 1)),
          ),
        )
        .animate(progress);
    final curtain = Tween<Offset>(begin: Offset.zero, end: const Offset(0, -1))
        .chain(
          CurveTween(
            curve: const Interval(
              _EditorialLaunchState.reveal,
              1,
              curve: Cubic(.76, 0, .24, 1),
            ),
          ),
        )
        .animate(progress);
    return BlockSemantics(
      child: AbsorbPointer(
        child: SlideTransition(
          position: curtain,
          child: RepaintBoundary(
            child: ColoredBox(
              color: colors.background,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ClipRect(
                      child: SlideTransition(
                        position: mask,
                        child: RepaintBoundary(
                          child: Text(
                            'KOLEKT',
                            textDirection: TextDirection.ltr,
                            style: colors.wordmark.copyWith(
                              fontFamily: 'Manrope',
                              fontSize: 50,
                              letterSpacing: 4,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
