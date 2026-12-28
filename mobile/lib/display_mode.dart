import 'package:material_ui/material_ui.dart';
import 'shop.dart';

const quickFilters = [
  'Tümü',
  'Pantolon',
  'Sweatshirt',
  'Tişört',
  'Baggy',
  'Boxy',
  'Oversize',
  'Gömlek',
  'Regular',
];

class DisplayControls extends StatelessWidget {
  const DisplayControls({
    super.key,
    required this.filters,
    required this.columns,
    required this.onChange,
  });
  final Widget filters;
  final int? columns;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) {
    final next = switch (columns) {
      1 => 2,
      2 => 4,
      4 => 8,
      _ => 1,
    };
    return Row(
      children: [
        Expanded(child: filters),
        SizedBox(
          height: 24,
          child: VerticalDivider(width: 1, color: context.kolektColors.border),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: IconButton(
            key: const ValueKey('display-mode'),
            style: IconButton.styleFrom(
              backgroundColor: context.kolektColors.surface,
              foregroundColor: context.kolektColors.textPrimary,
              overlayColor: context.kolektColors.accent,
              shape: context.kolektColors.tileShape,
            ),
            tooltip: '$next×$next görünüme geç',
            onPressed: () => onChange(next),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(switch (columns) {
                1 => Icons.crop_square,
                2 => Icons.grid_view_rounded,
                4 => Icons.grid_on_rounded,
                8 => Icons.apps_rounded,
                _ => Icons.view_module_outlined,
              }, key: ValueKey(columns)),
            ),
          ),
        ),
      ],
    );
  }
}

class GridSlide extends StatelessWidget {
  const GridSlide({super.key, required this.columns, required this.child});
  final int? columns;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: TweenAnimationBuilder<double>(
      key: ValueKey(columns),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      builder: (_, t, grid) => FractionalTranslation(
        translation: Offset(.22 * (1 - t), 0),
        child: Opacity(opacity: t, child: grid),
      ),
      child: child,
    ),
  );
}
