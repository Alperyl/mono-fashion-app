import 'package:material_ui/material_ui.dart';
import 'shop.dart';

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
          color: top ? const Color(0xfffaf9f7) : const Color(0xffe8e8e8),
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: () => pick(label),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: .71,
                      heightFactor: 1,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => const LinearGradient(
                          colors: [Colors.transparent, Colors.black],
                          stops: [0, .33],
                        ).createShader(rect),
                        child: Image.asset(
                          top ? 'assets/women.webp' : 'assets/men.webp',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                  if (top)
                    const SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(24, 16, 0, 0),
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: Text(
                            'MONO',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Align(
                    alignment: const Alignment(-.82, .22),
                    child: FractionallySizedBox(
                      widthFactor: .39,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 50,
                                letterSpacing: -2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Icon(Icons.east, size: 29, color: ink),
                        ],
                      ),
                    ),
                  ),
                  if (top)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: Divider(height: 1),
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
