import 'display_mode.dart';
import 'scroll_controls.dart';
import 'package:material_ui/material_ui.dart';
import 'brand_rail.dart';
import 'catalog.dart';
import 'shop.dart';

class Discovery extends StatefulWidget {
  const Discovery({
    super.key,
    required this.filters,
    required this.columns,
    required this.onBrand,
    required this.catalog,
    required this.rows,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
    required this.controls,
  });
  final String filters;
  final int? columns;
  final ValueChanged<RowData> onBrand;
  final Catalog catalog;
  final List<RowData> rows;
  final Set<String> favorites;
  final ValueChanged<RowData> onOpen, onFavorite;
  final Widget controls;

  @override
  State<Discovery> createState() => _DiscoveryState();
}

class _DiscoveryState extends State<Discovery> {
  final scroll = ScrollController();
  int? highlighted;
  double lastExtent = 0;

  @override
  void didUpdateWidget(Discovery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filters != widget.filters) {
      highlighted = null;
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = <int, List<RowData>>{};
    for (final p in widget.rows) {
      (groups[p['brand']] ??= []).add(p);
    }
    final brands = widget.catalog.brands
        .where((b) => groups.containsKey(b['id']))
        .toList();
    final columns = widget.columns;
    final width = columns != null
        ? ProductGrid.tileWidth(MediaQuery.sizeOf(context).width, columns)
        : ((MediaQuery.sizeOf(context).width - 40) / 2.25)
              .clamp(126.0, 205.0)
              .toDouble();
    final depth = columns ?? 3;
    final height =
        depth * ProductGrid.cardHeight(context, width) + (depth - 1) * 16;
    final extent = height + 76;
    if (lastExtent != 0 && extent != lastExtent && scroll.hasClients) {
      final offset = scroll.offset / lastExtent * extent;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients) {
          scroll.jumpTo(
            offset.clamp(0.0, scroll.position.maxScrollExtent).toDouble(),
          );
        }
      });
    }
    lastExtent = extent;
    return Column(
      children: [
        if (brands.isNotEmpty)
          BrandRail(
            brands: brands,
            selected: highlighted,
            jumpMode: true,
            onChanged: (id) {
              FocusScope.of(context).unfocus();
              final index = id == null
                  ? 0
                  : brands.indexWhere((b) => b['id'] == id);
              setState(() => highlighted = id);
              scroll.animateTo(
                (index * extent)
                    .clamp(0.0, scroll.position.maxScrollExtent)
                    .toDouble(),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
              );
            },
          ),
        Expanded(
          child: ScrollControls(
            controls: widget.controls,
            resultsKey: widget.filters,
            body: brands.isEmpty
                ? const Center(
                    child: Text(
                      'Eşleşen vitrin ürünü bulunamadı.',
                      style: TextStyle(color: muted),
                    ),
                  )
                : NotificationListener<ScrollStartNotification>(
                    onNotification: (event) {
                      if (event.depth == 0 &&
                          event.dragDetails != null &&
                          highlighted != null) {
                        setState(() => highlighted = null);
                      }
                      return false;
                    },
                    child: ListView.builder(
                      key: PageStorageKey(
                        'shelves-${widget.key}-${widget.filters}',
                      ),
                      controller: scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: brands.length,
                      itemExtent: extent,
                      itemBuilder: (context, i) {
                        final brand = brands[i];
                        final id = brand['id'];
                        final products = groups[id]!;
                        final labels = products
                            .map((p) => p['featured_kind'])
                            .toSet()
                            .join(' · ');
                        return Column(
                          children: [
                            SizedBox(
                              height: 60,
                              child: Padding(
                                padding: gutter,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        brand['name'],
                                        key: ValueKey('section-$id'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -.5,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        labels,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      key: ValueKey('open-brand-$id'),
                                      tooltip: "${brand['name']} öne çıkanları",
                                      onPressed: () => widget.onBrand(brand),
                                      icon: const Icon(Icons.east, size: 21),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(
                              height: height,
                              child: GridSlide(
                                columns: columns,
                                child: ProductGrid(
                                  columns: columns,
                                  key: PageStorageKey(
                                    'shelf-${widget.key}-${widget.filters}-$id-$columns',
                                  ),
                                  shelfWidth: width,
                                  rows: products,
                                  catalog: widget.catalog,
                                  favorites: widget.favorites,
                                  onOpen: widget.onOpen,
                                  onFavorite: widget.onFavorite,
                                ),
                              ),
                            ),
                            const SizedBox(height: 15),
                            const Divider(height: 1),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
