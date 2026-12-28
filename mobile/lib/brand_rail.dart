import 'package:material_ui/material_ui.dart';
import 'catalog.dart';
import 'shop.dart';

const brandMarks = {
  3: '3.png',
  4: '4.png',
  5: '5.png',
  6: '6.jpeg',
  7: '7.png',
  8: '8.png',
  9: '9.webp',
};

Widget brandMark(BuildContext context, RowData brand) {
  final id = brand['id'];
  final file = brandMarks[id];
  return file == null
      ? Center(
          child: Text(
            brand['name'].toString().substring(0, 1).toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: context.isGallery
                  ? context.kolektColors.textPrimary
                  : context.kolektColors.background,
            ),
          ),
        )
      : Padding(
          padding: EdgeInsets.all(id == 3 || id == 9 ? 5 : 9),
          child: Image.asset(
            'assets/brands/$file',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        );
}

class BrandRail extends StatefulWidget {
  const BrandRail({
    super.key,
    required this.brands,
    required this.selected,
    required this.onChanged,
    this.jumpMode = false,
    this.multiple = const {},
  });
  final List<RowData> brands;
  final int? selected;
  final bool jumpMode;
  final Set<dynamic> multiple;
  final ValueChanged<int?> onChanged;

  @override
  State<BrandRail> createState() => _BrandRailState();
}

class _BrandRailState extends State<BrandRail> {
  final controller = PageController(viewportFraction: .19, keepPage: false);
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 74,
    child: Padding(
      padding: const EdgeInsets.only(left: 10),
      child: PageView.builder(
        controller: controller,
        padEnds: false,
        itemCount: widget.brands.length + 1,
        itemBuilder: (context, index) {
          final brand = index == 0 ? null : widget.brands[index - 1];
          final id = brand?['id'] as int?;
          final name =
              brand?['name'] as String? ??
              (widget.jumpMode ? 'Başa dön' : 'Tüm markalar');
          final selected = widget.multiple.isEmpty
              ? widget.selected == id
              : widget.multiple.contains(id);
          return Center(
            child: Semantics(
              button: true,
              selected: selected,
              label: name,
              child: InkWell(
                key: ValueKey('brand-${id ?? "all"}'),
                customBorder: const CircleBorder(),
                onTap: () => widget.onChanged(
                  selected && !widget.jumpMode && widget.multiple.length <= 1
                      ? null
                      : id,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 62,
                  height: 62,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? context.kolektColors.accent
                          : context.kolektColors.border,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: id == null
                          ? context.kolektColors.surface
                          : context.logoBackground,
                    ),
                    child: id == null
                        ? Icon(
                            widget.jumpMode
                                ? Icons.vertical_align_top
                                : Icons.shuffle_rounded,
                            color: context.kolektColors.textPrimary,
                          )
                        : brandMark(context, brand!),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
