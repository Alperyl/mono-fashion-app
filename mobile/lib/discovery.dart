import 'scroll_controls.dart';
import 'package:material_ui/material_ui.dart';
import 'brand_rail.dart';
import 'catalog.dart';
import 'shop.dart';

class Discovery extends StatefulWidget {
  const Discovery({
    super.key,
    required this.filters,
    this.filteredGrid,
    required this.showShelves,
    required this.onBrand,
    required this.catalog,
    required this.rows,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
    required this.controls,
    required this.header,
  });
  final String filters;
  final Widget Function(double topInset)? filteredGrid;
  final VoidCallback showShelves;
  final ValueChanged<RowData> onBrand;
  final Catalog catalog;
  final List<RowData> rows;
  final Set<String> favorites;
  final ValueChanged<RowData> onOpen, onFavorite;
  final Widget header, controls;

  @override
  State<Discovery> createState() => _DiscoveryState();
}

class _DiscoveryState extends State<Discovery> {
  final scroll = ScrollController();
  final highlighted = ValueNotifier<int?>(null);
  double lastExtent = 0;

  @override
  void didUpdateWidget(Discovery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filters != widget.filters ||
        (oldWidget.filteredGrid == null && widget.filteredGrid != null) ||
        (highlighted.value != null &&
            !widget.rows.any((p) => p['brand'] == highlighted.value))) {
      highlighted.value = null;
    }
  }

  @override
  void dispose() {
    highlighted.dispose();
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
    const int? columns = null;
    final width = ((MediaQuery.sizeOf(context).width - 40) / 2.25)
        .clamp(126.0, 205.0)
        .toDouble();
    const depth = 3;
    final height =
        depth * ProductGrid.cardHeight(context, width, columns) +
        (depth - 1) * ProductGrid.rowGap(columns);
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
    return ScrollControls(
      header: widget.header,
      pinned: brands.isEmpty
          ? null
          : (hiddenHeight) => ValueListenableBuilder<int?>(
              valueListenable: highlighted,
              builder: (_, selected, _) => BrandRail(
                brands: brands,
                selected: selected,
                jumpMode: true,
                onChanged: (id) {
                  FocusScope.of(context).unfocus();
                  final index = id == null
                      ? 0
                      : brands.indexWhere((b) => b['id'] == id);
                  if (index < 0) return;
                  highlighted.value = id;
                  void jump() {
                    if (!mounted || !scroll.hasClients) return;
                    scroll.animateTo(
                      (id == null ? 0.0 : index * extent + hiddenHeight)
                          .clamp(0.0, scroll.position.maxScrollExtent)
                          .toDouble(),
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                    );
                  }

                  if (widget.filteredGrid != null) {
                    widget.showShelves();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        highlighted.value = id;
                        jump();
                      }
                    });
                  } else {
                    jump();
                  }
                },
              ),
            ),
      controls: widget.controls,
      resultsKey: widget.filters,
      body: (topInset) =>
          widget.filteredGrid?.call(topInset) ??
          (brands.isEmpty
              ? Center(
                  child: Text(
                    'Eşleşen vitrin ürünü bulunamadı.',
                    style: TextStyle(color: context.kolektColors.textSecondary),
                  ),
                )
              : NotificationListener<ScrollStartNotification>(
                  onNotification: (event) {
                    if (event.depth == 0 &&
                        event.dragDetails != null &&
                        highlighted.value != null) {
                      highlighted.value = null;
                    }
                    return false;
                  },
                  child: ListView.builder(
                    padding: EdgeInsets.only(top: topInset),
                    scrollCacheExtent: productCacheExtent,
                    // One RepaintBoundary per shelf, provided by the delegate.
                    addRepaintBoundaries: true,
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
                                      caps(brand['name']),
                                      key: ValueKey('section-$id'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -.5,
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      labels,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color:
                                            context.kolektColors.textSecondary,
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
                                    icon: Icon(
                                      Icons.east,
                                      size: 19,
                                      color: context.kolektColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            height: height,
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
                          const SizedBox(height: 15),
                          const Divider(height: 1),
                        ],
                      );
                    },
                  ),
                )),
    );
  }
}
