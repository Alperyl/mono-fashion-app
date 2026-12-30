import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'catalog.dart';
import 'image_url_optimizer.dart';

import 'kolekt_theme.dart';
export 'kolekt_theme.dart';

String priceText(RowData p) {
  final parts = (p['price'] as num).toStringAsFixed(2).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return "${p['price_usd'] == null ? '' : '≈ '}$whole,${parts.last} ₺";
}

String fitOf(RowData p) => p['fit'] ?? p['cut_type'] ?? '';
Widget brandLabel(BuildContext context, String name) => Text(
  caps(name),
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: context.kolektColors.brandStyle,
);

Widget capsule(
  BuildContext context,
  String label, {
  Color? dot,
  bool highlight = false,
}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: context.kolektColors.surface,
    borderRadius: BorderRadius.circular(99),
    border: Border.all(
      color: highlight
          ? context.kolektColors.accent
          : context.kolektColors.border,
    ),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (dot != null) ...[
        CircleAvatar(radius: 5, backgroundColor: dot),
        const SizedBox(width: 6),
      ],
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: highlight
                ? context.kolektColors.accent
                : context.kolektColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  ),
);

const productCacheExtent = ScrollCacheExtent.pixels(600);

int decodeWidth(double logicalWidth, double pixelRatio, {required bool large}) {
  final pixels = (logicalWidth * pixelRatio).round();
  return large ? pixels.clamp(600, 1440) : pixels.clamp(160, 1080);
}

Widget portrait(RowData p, {bool large = false, int? columns}) {
  return Builder(
    builder: (context) {
      final url = p['image_url'];
      final fallback = Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 28,
          color: context.kolektColors.textSecondary,
        ),
      );
      final detailed = large && columns == null;
      final sharp = large || columns == 1 || columns == 2;
      final optimized = url == null
          ? null
          : optimizedImageUrl(url, columns: columns, detail: detailed);

      return AspectRatio(
        aspectRatio: 3 / 4,
        child: ClipRRect(
          borderRadius: round,
          child: ColoredBox(
            color: context.kolektColors.shimmerBase,
            child: optimized == null
                ? fallback
                : LayoutBuilder(
                    builder: (context, bounds) {
                      final width = decodeWidth(
                        bounds.maxWidth,
                        MediaQuery.devicePixelRatioOf(context),
                        large: sharp,
                      );
                      Widget request(String source) => Image.network(
                        source,
                        fit: BoxFit.cover,
                        cacheWidth: width,
                        filterQuality: sharp
                            ? FilterQuality.medium
                            : FilterQuality.low,
                        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                        headers: kIsWeb
                            ? null
                            : const {
                                'Accept-Encoding': 'gzip',
                                'User-Agent':
                                    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36',
                              },
                        frameBuilder: (_, child, frame, sync) => sync
                            ? child
                            : AnimatedOpacity(
                                opacity: frame == null ? 0 : 1,
                                duration: const Duration(milliseconds: 135),
                                child: child,
                              ),
                        errorBuilder: (_, error, stack) =>
                            source == url ? fallback : request(url),
                      );
                      return request(optimized);
                    },
                  ),
          ),
        ),
      );
    },
  );
}

Widget heart(BuildContext context, bool liked, VoidCallback toggle) =>
    IconButton(
      tooltip: liked ? 'Favorilerden çıkar' : 'Favorilere ekle',
      style: IconButton.styleFrom(
        backgroundColor: context.kolektColors.overlayBadgeBg,
        side: context.badgeEdge,
        foregroundColor: liked
            ? context.kolektColors.favoriteActive
            : context.kolektColors.overlayBadgeFg,
      ),
      icon: Icon(liked ? Icons.favorite : Icons.favorite_border, size: 20),
      onPressed: toggle,
    );

Widget compactHeart(
  BuildContext context,
  bool liked,
  VoidCallback toggle,
  bool dense,
) => Tooltip(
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
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: context.isGallery
                    ? Border.fromBorderSide(context.kolektColors.outline)
                    : null,
              ),
              child: CircleAvatar(
                backgroundColor: context.kolektColors.overlayBadgeBg,
                radius: dense ? 8 : 12,
                child: Icon(
                  liked ? Icons.favorite : Icons.favorite_border,
                  color: liked
                      ? context.kolektColors.favoriteActive
                      : context.kolektColors.overlayBadgeFg,
                  size: dense ? 11 : 15,
                ),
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
  final Set<String> discounts, lowStock;
  final Map<String, String> updates;
  final double? shelfWidth;
  final double topInset;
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
    this.discounts = const {},
    this.lowStock = const {},
    this.updates = const {},
    this.shelfWidth,
    this.topInset = 0,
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
        scrollCacheExtent: productCacheExtent,
        // Flutter's sliver delegate wraps each card in a RepaintBoundary.
        addRepaintBoundaries: true,
        key: key,
        scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: horizontal
            ? gutter
            : EdgeInsets.fromLTRB(16, topInset + 12, 16, 30),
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
          final discounted = discounts.contains(p['id']);
          final stock = updates[p['id']]?.contains('Tekrar stokta') == true
              ? 'Tekrar stokta'
              : !p['in_stock']
              ? 'Tükendi'
              : lowStock.contains(p['id'])
              ? 'Beden azaldı'
              : null;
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
                      child: portrait(p, columns: columns ?? 2),
                    ),
                    Positioned(
                      top: compact ? 0 : 5,
                      right: compact ? 0 : 5,
                      child: compact
                          ? compactHeart(
                              context,
                              favorites.contains(p['id']),
                              () => onFavorite(p),
                              dense,
                            )
                          : heart(
                              context,
                              favorites.contains(p['id']),
                              () => onFavorite(p),
                            ),
                    ),
                    if (!compact &&
                        (fit.isNotEmpty || stock != null || discounted))
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: context.kolektColors.overlayBadgeBg,
                            border: context.isGallery
                                ? Border.fromBorderSide(
                                    context.kolektColors.outline,
                                  )
                                : null,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            stock ?? (discounted ? '↓ İndirim' : fit),
                            style: TextStyle(
                              color: stock != null
                                  ? context.kolektColors.textSecondary
                                  : discounted
                                  ? context.kolektColors.accent
                                  : context.kolektColors.overlayBadgeFg,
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
                    brandLabel(context, catalog.brand(p['brand'])['name']),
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
                      style: context.kolektColors.priceStyle.copyWith(
                        fontSize: compact ? 12 : 15,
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
