import 'package:material_ui/material_ui.dart';
import 'catalog.dart';

const ink = Color(0xff111111),
    muted = Color(0xff6e6e73),
    mist = Color(0xfff5f5f7),
    line = Color(0xffe8e8ed);
final round = BorderRadius.circular(10);
const gap = SizedBox(height: 14);
const gutter = EdgeInsets.symmetric(horizontal: 16);
ThemeData get shopTheme => ThemeData(
  scaffoldBackgroundColor: Colors.white,
  colorScheme: const ColorScheme.light(
    primary: ink,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: muted,
    outlineVariant: line,
    secondary: ink,
    secondaryContainer: ink,
    onSecondaryContainer: Colors.white,
  ),
  dividerColor: line,
  dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: ink,
      foregroundColor: Colors.white,
      minimumSize: const Size(64, 48),
      shape: RoundedRectangleBorder(borderRadius: round),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: round),
    ),
  ),
);
String priceText(RowData p) {
  final parts = (p['price'] as num).toStringAsFixed(2).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return "${p['price_usd'] == null ? '' : '≈ '}$whole,${parts.last} ₺";
}

String fitOf(RowData p) => p['fit'] ?? p['cut_type'] ?? '';
Widget brandLabel(String name) => Text(
  name.replaceAll('i', 'İ').toUpperCase(),
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.1,
    color: muted,
  ),
);
Widget portrait(RowData p, {bool large = false}) {
  final url = p['image_url'];
  const fallback = Center(
    child: Icon(Icons.image_not_supported_outlined, size: 28, color: muted),
  );
  return AspectRatio(
    aspectRatio: 3 / 4,
    child: ClipRRect(
      borderRadius: round,
      child: ColoredBox(
        color: mist,
        child: url == null
            ? fallback
            : Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: large ? 1080 : 540,
                headers: const {
                  'User-Agent':
                      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36',
                },
                frameBuilder: (_, child, frame, sync) => AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 240),
                  child: child,
                ),
                errorBuilder: (_, error, stack) => fallback,
              ),
      ),
    ),
  );
}

Widget heart(bool liked, VoidCallback toggle) => IconButton(
  tooltip: liked ? 'Favorilerden çıkar' : 'Favorilere ekle',
  style: IconButton.styleFrom(
    backgroundColor: const Color(0xe6ffffff),
    foregroundColor: ink,
  ),
  icon: Icon(liked ? Icons.favorite : Icons.favorite_border, size: 20),
  onPressed: toggle,
);

Widget compactHeart(bool liked, VoidCallback toggle, bool dense) => Tooltip(
  message: liked ? 'Favorilerden çıkar' : 'Favorilere ekle',
  child: Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: toggle,
      child: SizedBox.square(
        dimension: dense ? 24 : 40,
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: EdgeInsets.all(dense ? 2 : 4),
            child: CircleAvatar(
              backgroundColor: const Color(0xd9ffffff),
              radius: dense ? 8 : 12,
              child: Icon(
                liked ? Icons.favorite : Icons.favorite_border,
                color: ink,
                size: dense ? 11 : 15,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

class ProductGrid extends StatelessWidget {
  final List<RowData> rows;
  final double? shelfWidth;
  final int? columns;
  static double spacing(int? columns) => columns == 8
      ? 3
      : columns == 4
      ? 6
      : 12;
  static double rowGap(int? columns) => columns == 8 ? 3 : 16;
  static double tileWidth(double width, int columns) =>
      (width - 32 - (columns - 1) * spacing(columns)) / columns;

  static double cardHeight(BuildContext context, double width, int? columns) {
    if (columns == 8) return width * 4 / 3;
    final scale = MediaQuery.textScalerOf(context);
    return width * 4 / 3 +
        24 +
        scale.scale(11) * 1.5 +
        scale.scale(14) * 2.6 +
        scale.scale(15) * 1.5;
  }

  final Catalog catalog;
  final Set<String> favorites;
  final ValueChanged<RowData> onOpen, onFavorite;
  const ProductGrid({
    super.key,
    required this.rows,
    this.shelfWidth,
    this.columns,
    required this.catalog,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final horizontal = shelfWidth != null;
      final width = shelfWidth ?? tileWidth(constraints.maxWidth, columns ?? 2);
      final dense = columns == 8;
      final compact = columns == 4 || dense;
      return GridView.builder(
        key: key,
        scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: horizontal
            ? gutter
            : const EdgeInsets.fromLTRB(16, 12, 16, 30),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns ?? (horizontal ? 3 : 2),
          crossAxisSpacing: horizontal ? rowGap(columns) : spacing(columns),
          mainAxisSpacing: horizontal ? spacing(columns) : rowGap(columns),
          mainAxisExtent: horizontal
              ? width
              : cardHeight(context, width, columns),
        ),
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final p = rows[i];
          final fit = fitOf(p);
          return GestureDetector(
            key: ValueKey(p['id']),
            behavior: HitTestBehavior.opaque,
            onTap: () => onOpen(p),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    Semantics(
                      label: dense ? "${p['title']}, ${priceText(p)}" : null,
                      child: portrait(p),
                    ),
                    Positioned(
                      top: compact ? 0 : 5,
                      right: compact ? 0 : 5,
                      child: compact
                          ? compactHeart(
                              favorites.contains(p['id']),
                              () => onFavorite(p),
                              dense,
                            )
                          : heart(
                              favorites.contains(p['id']),
                              () => onFavorite(p),
                            ),
                    ),
                    if (!compact && (fit.isNotEmpty || !p['in_stock']))
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xefffffff),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            p['in_stock'] ? fit : 'Tükendi',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (!dense) ...[
                  const SizedBox(height: 9),
                  if (!compact)
                    brandLabel(
                      "${catalog.brand(p['brand'])['name']}${p['product_url'] == null ? ' · Örnek' : ''}",
                    ),
                  const SizedBox(height: 3),
                  Text(
                    p['title'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: compact ? 11 : 14, height: 1.25),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      priceText(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 12 : 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
    },
  );
}
