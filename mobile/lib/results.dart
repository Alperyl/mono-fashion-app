import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'brand_rail.dart';
import 'catalog.dart';
import 'categories.dart';
import 'display_mode.dart';
import 'scroll_controls.dart';
import 'shop.dart';

const searchHint = 'Ürün, marka veya kalıp ara...';

class Results extends StatefulWidget {
  const Results({
    super.key,
    required this.catalog,
    required this.rows,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
    this.onBack,
    this.initial = const {},
    this.category = allProducts,
  });
  final Catalog catalog;
  final List<RowData> rows;
  final Set<String> favorites;
  final Future<void> Function(RowData) onOpen;
  final ValueChanged<RowData> onFavorite;
  final VoidCallback? onBack;
  final Selection initial;
  final String category;

  @override
  State<Results> createState() => _ResultsState();
}

class _ResultsState extends State<Results> {
  late Selection active = {
    for (final e in widget.initial.entries) e.key: {...e.value},
  };
  int columns = 2, sorting = 0;
  @override
  void didUpdateWidget(Results oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalog != widget.catalog) {
      final activeIds = widget.catalog.brands.map((b) => b['id']).toSet();
      active['brand']?.removeWhere((id) => !activeIds.contains(id));
    }
    if (widget.onBack == null && widget.category != oldWidget.category)
      active = {};
  }

  Future<void> sortMenu() async {
    final next = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Sırala',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            gap,
            for (final entry in [
              'Önerilen',
              'Artan Fiyat',
              'Azalan Fiyat',
            ].asMap().entries)
              ListTile(
                title: Text(entry.value),
                trailing: sorting == entry.key ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, entry.key),
              ),
          ],
        ),
      ),
    );
    if (mounted && next != null) setState(() => sorting = next);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = widget.catalog;
    final rows = widget.rows;
    final result = filtered(rows, active, sorting);
    final selection = active['brand'] ?? <dynamic>{};
    final others = {...active}..remove('brand');
    final ids = filtered(rows, others, 0).map((p) => p['brand']).toSet();
    final brands = catalog.brands
        .where((b) => ids.contains(b['id']) || selection.contains(b['id']))
        .toList();
    final chips = [
      for (final e in active.entries)
        for (final v in e.value)
          Center(
            child: InputChip(
              backgroundColor: context.kolektColors.surface,
              side: BorderSide(color: context.kolektColors.accent),
              labelStyle: TextStyle(color: context.kolektColors.accent),
              deleteIconColor: context.kolektColors.accent,
              shape: const StadiumBorder(),
              label: Text(label(catalog, e.key, v)),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => setState(() => e.value.remove(v)),
            ),
          ),
    ];
    final search = widget.onBack == null;
    var heading = widget.category;
    if (!search && heading == allProducts) {
      if (selection.length == 1) {
        heading = catalog.brand(selection.single)['name'];
      } else if (active['cut_type']?.length == 1) {
        heading = active['cut_type']!.single;
      }
    }
    final key = '${widget.category}-$sorting-$active';
    return Column(
      children: [
        Row(
          children: [
            if (!search)
              BackButton(onPressed: widget.onBack)
            else
              const SizedBox(width: 16),
            Expanded(
              child: Text(
                search ? 'Arama sonuçları' : heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: search ? 16 : 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Text(
                '${result.length} ürün',
                style: TextStyle(color: context.kolektColors.textSecondary),
              ),
            ),
          ],
        ),
        const Divider(),
        if (!search && brands.isNotEmpty)
          BrandRail(
            brands: brands,
            selected: selection.length == 1 ? selection.single as int : null,
            multiple: selection,
            onChanged: (id) => setState(() {
              if (id == null) {
                active.remove('brand');
              } else {
                active['brand'] = {id};
              }
            }),
          ),
        Expanded(
          child: ScrollControls(
            resultsKey: key,
            controlsHeight: chips.isEmpty ? 48 : 97,
            controls: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DisplayControls(
                  columns: columns,
                  onChange: (n) => setState(() => columns = n),
                  filters: Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () async {
                            FocusScope.of(context).unfocus();
                            final next = await showFilters(
                              context,
                              catalog,
                              rows,
                              active,
                            );
                            if (mounted && next != null)
                              setState(() => active = next);
                          },
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.tune, size: 19),
                                const SizedBox(width: 6),
                                const Text('Filtreler'),
                                if (chips.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: CircleAvatar(
                                      backgroundColor:
                                          context.kolektColors.accent,
                                      radius: 10,
                                      child: Text(
                                        '${chips.length}',
                                        style: TextStyle(
                                          color: context.kolektColors.onAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 22,
                        color: context.kolektColors.border,
                      ),
                      Expanded(
                        child: TextButton.icon(
                          onPressed: sortMenu,
                          icon: const Icon(Icons.swap_vert, size: 19),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              [
                                'Sırala',
                                'Artan Fiyat',
                                'Azalan Fiyat',
                              ][sorting],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (chips.isNotEmpty) const Divider(),
                if (chips.isNotEmpty)
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      padding: gutter,
                      scrollDirection: Axis.horizontal,
                      itemCount: chips.length,
                      itemBuilder: (_, i) => chips[i],
                      separatorBuilder: (_, i) => const SizedBox(width: 8),
                    ),
                  ),
              ],
            ),
            body: (topInset) => result.isEmpty
                ? Center(
                    child: Text(
                      'Eşleşen ürün bulunamadı.',
                      style: TextStyle(
                        color: context.kolektColors.textSecondary,
                      ),
                    ),
                  )
                : GridSlide(
                    columns: columns,
                    child: ProductGrid(
                      topInset: topInset,
                      key: PageStorageKey('list-$key-$columns'),
                      columns: columns,
                      rows: result,
                      catalog: catalog,
                      favorites: widget.favorites,
                      onOpen: (p) async {
                        await widget.onOpen(p);
                        if (mounted) setState(() {});
                      },
                      onFavorite: (p) {
                        widget.onFavorite(p);
                        setState(() {});
                      },
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class CatalogSearch extends StatefulWidget {
  const CatalogSearch({
    super.key,
    required this.catalog,
    required this.prefs,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
  });
  final Catalog catalog;
  final SharedPreferences prefs;
  final Set<String> favorites;
  final Future<void> Function(RowData) onOpen;
  final ValueChanged<RowData> onFavorite;
  @override
  State<CatalogSearch> createState() => _CatalogSearchState();
}

class _CatalogSearchState extends State<CatalogSearch> {
  final input = TextEditingController();
  late final history =
      widget.prefs.getStringList('recentSearches') ?? <String>[];
  List<RowData> results = [];
  String query = '';
  Timer? debounce;

  void scheduleSearch(String term) {
    debounce?.cancel();
    if (term.trim().isEmpty) {
      search('');
    } else {
      debounce = Timer(const Duration(milliseconds: 175), () => search(term));
    }
  }

  void search(String term) {
    debounce?.cancel();
    final next = term.trim();
    if (next == query) return;
    setState(() {
      query = next;
      results = query.isEmpty ? [] : widget.catalog.search(query);
    });
  }

  void save() {
    final query = input.text.trim();
    if (query.isEmpty) return;
    history.removeWhere((term) => normalize(term) == normalize(query));
    history.insert(0, query);
    if (history.length > 10) history.removeRange(10, history.length);
    widget.prefs.setStringList('recentSearches', history);
  }

  void pick(String term) {
    FocusScope.of(context).unfocus();
    input.text = term;
    search(term);
    save();
  }

  @override
  void dispose() {
    debounce?.cancel();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) {
        debounce?.cancel();
        save();
      }
    },
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 16, 8),
              child: Row(
                children: [
                  const BackButton(),
                  Expanded(
                    child: TextField(
                      controller: input,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: scheduleSearch,
                      onSubmitted: (term) {
                        search(term);
                        save();
                      },
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: searchHint,
                        hintStyle: TextStyle(
                          color: context.kolektColors.textSecondary,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: context.kolektColors.surface,
                        border: context.kolektColors.searchBorder,
                        enabledBorder: context.kolektColors.searchBorder,
                        focusedBorder: context.kolektColors.searchBorder,
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Aramayı temizle',
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  save();
                                  input.clear();
                                  search('');
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: query.isNotEmpty
                  ? Results(
                      catalog: widget.catalog,
                      rows: results,
                      category: query,
                      favorites: widget.favorites,
                      onFavorite: widget.onFavorite,
                      onOpen: (p) {
                        save();
                        FocusScope.of(context).unfocus();
                        return widget.onOpen(p);
                      },
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const Text(
                          'Popüler aramalar',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        gap,
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final term in [
                              'Baggy',
                              'Boxy',
                              'Oversize',
                              'Sweatshirt',
                              'Pantolon',
                            ])
                              ActionChip(
                                shape: const StadiumBorder(),
                                backgroundColor: context.kolektColors.surface,
                                side: context.kolektColors.outline,
                                label: Text(term),
                                onPressed: () => pick(term),
                              ),
                          ],
                        ),
                        if (history.isNotEmpty) ...[
                          gap,
                          const Divider(),
                          gap,
                          const Text(
                            'Son aramalar',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          for (final term in history)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.history,
                                color: context.kolektColors.textSecondary,
                              ),
                              title: Text(
                                term,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => pick(term),
                              trailing: IconButton(
                                tooltip: 'Aramayı sil',
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  setState(() => history.remove(term));
                                  widget.prefs.setStringList(
                                    'recentSearches',
                                    history,
                                  );
                                },
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
