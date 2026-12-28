import 'package:material_ui/material_ui.dart';
import 'kolekt_theme.dart';

class EntryPanels extends StatefulWidget {
  const EntryPanels({super.key, required this.onPick, required this.onOpened});
  final ValueChanged<String> onPick;
  final VoidCallback onOpened;

  @override
  State<EntryPanels> createState() => _EntryPanelsState();
}

class _EntryPanelsState extends State<EntryPanels>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 580),
  );

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  void pick(String label) {
    if (motion.isAnimating || motion.isCompleted) return;
    widget.onPick(label);
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onOpened();
    } else {
      motion.forward().then((_) {
        if (mounted) widget.onOpened();
      });
    }
  }

  Widget panel(bool top) {
    final label = top ? 'Kadın' : 'Erkek';
    return Expanded(
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: Offset(0, top ? -1 : 1),
        ).chain(CurveTween(curve: Curves.easeInOutCubic)).animate(motion),
        child: Material(
          color: KolektColors.dark.background,
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: () => pick(label),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRect(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      child: SizedBox.square(
                        dimension: 512,
                        child: ClipRect(
                          child: FractionallySizedBox(
                            heightFactor: 2,
                            alignment: top
                                ? Alignment.topCenter
                                : Alignment.bottomCenter,
                            child: Image.asset(
                              'assets/kolekt.png',
                              fit: BoxFit.fill,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x33000000),
                          Color(0x10000000),
                          Color(0x66000000),
                          Color(0x22000000),
                        ],
                        stops: [0, .26, .54, 1],
                      ),
                    ),
                  ),
                  if (top)
                    const SafeArea(
                      bottom: false,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('KOLEKT', style: photoWordmark),
                        ),
                      ),
                    ),
                  Center(
                    child: Text(
                      caps(label),
                      style: const TextStyle(
                        fontSize: 34,
                        letterSpacing: -.8,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (top)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: Divider(color: seam, height: 1, thickness: 1),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Column(children: [panel(true), panel(false)]);
}
