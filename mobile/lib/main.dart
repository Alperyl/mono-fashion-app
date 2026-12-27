import 'display_mode.dart';
import 'scroll_controls.dart';
import 'discovery.dart';
import 'brand_rail.dart';
import 'entry.dart';
import 'categories.dart';
import 'dart:convert';
import 'shop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';

void main() => runApp(const Kolekt());

class Kolekt extends StatelessWidget {
  const Kolekt({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: shopTheme,
    debugShowCheckedModeBanner: false,
    title: 'KOLEKT',
    locale: const Locale('tr'),
    supportedLocales: const [Locale('tr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const Home(),
  );
}

const tabs = ['Keşfet', 'Kategoriler', 'Favoriler'];
const icons = [Icons.explore, Icons.grid_view_rounded, Icons.favorite];
const outlines = [
  Icons.explore_outlined,
  Icons.grid_view_outlined,
  Icons.favorite_border,
];

class Home extends StatefulWidget {
  final Catalog? initialCatalog;
  const Home({super.key, this.initialCatalog});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Catalog catalog;
  late SharedPreferences prefs;
  bool ready = false, offline = false;
  int tab = 0, fit = 1;
  double height = 175, weight = 72;

  String query = '';

  final discounted = <String>{};
  final changes = <String, String>{};
  final favorites = <String>{};
  final studio = <String>[];
  final saved = <List<String>>[];
  final looks = <int, List<String>>{};
  final search = TextEditingController();
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    init();
  }

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    catalog = widget.initialCatalog ?? await Catalog.load();
    favorites.addAll(prefs.getStringList('favorites') ?? []);
    studio.addAll(prefs.getStringList('studio') ?? []);
    for (final entry in prefs.getStringList('looks') ?? []) {
      saved.add(List<String>.from(jsonDecode(entry)));
    }
    height = prefs.getDouble('height') ?? height;
    weight = prefs.getDouble('weight') ?? weight;
    fit = prefs.getInt('fit') ?? fit;
    if (!mounted) return;
    setState(() => ready = true);
    if (widget.initialCatalog != null) return;
    try {
      final fresh = await Catalog.load(online: true);
      if (!mounted) return;
      setState(() {
        for (final product in fresh.products) {
          final id = product['id'] as String;
          if (!favorites.contains(id)) continue;
          final previous = prefs.getString('watch:$id');
          if (previous != null) {
            final last = jsonDecode(previous);
            final message = compareProduct(last, product);
            if (last['price'] is num && last['price'] > product['price'])
              discounted.add(id);
            if (message.isNotEmpty) changes[id] = message;
          }
          watch(product);
        }

        catalog = fresh;
        looks.clear();
        expandedParts.clear();
      });
    } catch (_) {
      if (mounted) setState(() => offline = true);
    }
  }

  void watch(RowData product) {
    prefs.setString(
      "watch:${product['id']}",
      jsonEncode({'price': product['price'], 'in_stock': product['in_stock']}),
    );
  }

  void change(VoidCallback action) {
    setState(action);
    prefs.setStringList('favorites', favorites.toList());
    prefs.setStringList('studio', studio.toList());
    prefs.setStringList('looks', saved.map((ids) => jsonEncode(ids)).toList());
  }

  String? selectedType;
  String gender = 'Tümü', quick = 'Tümü';
  bool entering = true;

  void selectGender(String value) {
    setState(() {
      gender = value;

      query = '';
      search.clear();
      quick = 'Tümü';
    });
  }

  Selection active = {};
  int sorting = 0;

  void navigate(int index) {
    FocusScope.of(context).unfocus();
    setState(() {
      tab = index;
      selectedType = null;
    });
  }

  Widget title(String text, [double size = 23]) => Text(
    text,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: -.6,
    ),
  );
  Widget block(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: mist,
      shape: tileShape,
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    ),
  );
  Widget flow(Iterable<Widget> children) =>
      Wrap(spacing: 7, runSpacing: 5, children: children.toList());
  Widget choice(
    String label,
    bool selected,
    VoidCallback tap, {
    bool recommended = false,
    bool solid = true,
  }) {
    final filled = selected && solid;
    final highlighted = selected || recommended;
    return ChoiceChip(
      shape: const StadiumBorder(),
      side: highlighted ? const BorderSide(color: lime) : outline,
      showCheckmark: false,
      backgroundColor: mist,
      selectedColor: filled ? lime : mist,
      label: Text(
        recommended ? '$label · Önerilen' : label,
        style: TextStyle(
          color: filled
              ? canvas
              : highlighted
              ? lime
              : ink,
          fontSize: 13,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      selected: selected,
      onSelected: (_) => tap(),
    );
  }

  Widget rail(double height, List<Widget> cards) => SizedBox(
    height: height,
    child: ListView.separated(
      padding: gutter,
      scrollDirection: Axis.horizontal,
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
      separatorBuilder: (_, i) => const SizedBox(width: 8),
    ),
  );
  Widget pills(
    List<String> values,
    String selected,
    ValueChanged<String> pick,
  ) => rail(50, [
    for (final v in values)
      Center(
        child: choice(
          v,
          selected == v,
          () => pick(v),
          solid: values != quickFilters,
        ),
      ),
  ]);
  Widget art(RowData p, double h) => SizedBox(
    height: h,
    child: Center(child: portrait(p)),
  );
  String brandName(RowData p) => catalog.brand(p['brand'])['name'];
  String displayPrice(RowData p) => priceText(p);
  String size(RowData p) =>
      suggest(p, catalog.brand(p['brand']), height, weight, fit);

  void toggle(RowData p) => change(() {
    if (favorites.remove(p['id'])) {
      changes.remove(p['id']);
      discounted.remove(p['id']);
      prefs.remove("watch:${p['id']}");
    } else {
      favorites.add(p['id']);
      watch(p);
    }
  });

  Widget grid(List<RowData> rows, String id) => rows.isEmpty
      ? const Center(
          child: Text(
            'Eşleşen ürün bulunamadı.',
            style: TextStyle(color: muted),
          ),
        )
      : ProductGrid(
          key: PageStorageKey(id),
          discounts: id == 'liked' ? discounted : const {},
          updates: id == 'liked' ? changes : const {},
          rows: rows,
          catalog: catalog,
          favorites: favorites,
          onOpen: detail,
          onFavorite: toggle,
        );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (!entering || gender != 'Tümü')
        ExcludeSemantics(
          excluding: entering,
          child: IgnorePointer(ignoring: entering, child: storefront()),
        ),
      if (entering)
        EntryPanels(
          onPick: selectGender,
          onOpened: () => setState(() => entering = false),
        ),
    ],
  );

  Widget storefront() {
    if (!ready)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (selectedType != null) {
            setState(() => selectedType = null);
          } else {
            navigate(0);
          }
        }
      },
      child: Scaffold(
        backgroundColor: canvas,
        body: SafeArea(
          bottom: false,
          child: switch (tab) {
            0 => discover(),
            1 => selectedType == null ? categories() : listing(),
            2 => likedPage(),
            _ => Column(
              children: [
                Row(
                  children: [
                    BackButton(onPressed: () => navigate(0)),
                    if (tab == 3) ...[
                      title('KOMBİN', 20),
                      const Spacer(),
                      const Icon(Icons.checkroom_outlined, size: 18),
                      const SizedBox(width: 6),
                      const Text(
                        'Stüdyo',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 16),
                    ],
                  ],
                ),
                if (tab == 3) studioTabs(),
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    children: tab == 3 ? outfits() : profile(),
                  ),
                ),
              ],
            ),
          },
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            color: canvas,
            border: Border(top: BorderSide(color: line)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (int i = 0; i < 3; i++)
                  Expanded(
                    child: Semantics(
                      selected: tab == i,
                      child: SizedBox(
                        height: 48,
                        child: IconButton(
                          tooltip: tabs[i],
                          onPressed: () => navigate(i),
                          icon: Icon(
                            tab == i ? icons[i] : outlines[i],
                            size: 23,
                            color: tab == i ? lime : muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int? displayColumns;

  bool quickMatch(RowData p, String filter) =>
      filter == 'Tümü' || p['category'] == filter || fitOf(p).contains(filter);

  Widget displayControls(
    String filter,
    ValueChanged<String> pick,
    int? columns,
    ValueChanged<int> changeLayout,
  ) => DisplayControls(
    filters: pills(quickFilters, filter, pick),
    columns: columns,
    onChange: changeLayout,
  );

  void openBrand(RowData brand) {
    FocusScope.of(context).unfocus();
    final products = catalog.featured
        .where(
          (p) =>
              p['brand'] == brand['id'] && matchesGender(p['gender'], gender),
        )
        .toList();
    var filter = 'Tümü';
    var columns = displayColumns ?? 2;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => StatefulBuilder(
          builder: (context, update) {
            final items = products.where((p) => quickMatch(p, filter)).toList();
            return Scaffold(
              appBar: AppBar(
                leading: const BackButton(),
                title: Text(
                  caps(brand['name']),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                centerTitle: false,
                backgroundColor: canvas,
                surfaceTintColor: Colors.transparent,
              ),
              body: SafeArea(
                top: false,
                child: ScrollControls(
                  resultsKey: filter,
                  controls: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: gutter,
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Öne çıkanlar',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${items.length} ürün',
                              style: const TextStyle(color: muted),
                            ),
                          ],
                        ),
                      ),
                      displayControls(
                        filter,
                        (v) => update(() => filter = v),
                        columns,
                        (v) => update(() => columns = v),
                      ),
                    ],
                  ),
                  body: items.isEmpty
                      ? const Center(child: Text('Eşleşen ürün bulunamadı.'))
                      : GridSlide(
                          columns: columns,
                          child: ProductGrid(
                            key: PageStorageKey(
                              'featured-${brand['id']}-$filter-$columns',
                            ),
                            columns: columns,
                            rows: items,
                            catalog: catalog,
                            favorites: favorites,
                            onOpen: (p) async {
                              await detail(p);
                              if (context.mounted) update(() {});
                            },
                            onFavorite: (p) {
                              toggle(p);
                              update(() {});
                            },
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

  Widget discover() {
    final rows = catalog.featured
        .where(
          (p) =>
              matchesGender(p['gender'], gender) &&
              quickMatch(p, quick) &&
              (query.trim().isEmpty || matches(p, brandName(p), query)),
        )
        .toList();
    return Discovery(
      header: Padding(
        padding: gutter,
        child: Row(
          children: [
            const Text('KOLEKT', style: wordmark),
            const SizedBox(width: 6),
            Flexible(
              child: PopupMenuButton<String>(
                tooltip: 'Kategori değiştir',
                initialValue: gender,
                onSelected: selectGender,
                itemBuilder: (_) => [
                  for (final value in ['Kadın', 'Erkek', 'Unisex', 'Tümü'])
                    PopupMenuItem(value: value, child: Text(value)),
                ],
                child: SizedBox(
                  height: 46,
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          gender,
                          style: const TextStyle(fontSize: 12, color: muted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 16, color: muted),
                    ],
                  ),
                ),
              ),
            ),
            if (offline)
              const Icon(Icons.cloud_off_outlined, size: 18, color: muted),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(64, 34),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => navigate(3),
              icon: const Icon(Icons.checkroom_outlined, size: 17),
              label: const Text('Kombin'),
            ),
            IconButton(
              tooltip: 'Profil',
              onPressed: () => navigate(4),
              icon: const Icon(Icons.person_outline),
            ),
          ],
        ),
      ),
      key: ValueKey(gender),
      filters: '$quick-$query',
      columns: displayColumns,
      onBrand: openBrand,
      catalog: catalog,
      rows: rows,
      favorites: favorites,
      onOpen: detail,
      onFavorite: toggle,
      controls: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: TextField(
              controller: search,
              onChanged: (v) => setState(() => query = v),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Ürün, marka veya kalıp ara...',
                hintStyle: const TextStyle(color: muted),
                prefixIcon: const Icon(Icons.search, color: muted),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () => setState(() {
                          search.clear();
                          query = '';
                        }),
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: mist,
                border: searchBorder,
                enabledBorder: searchBorder,
                focusedBorder: searchBorder.copyWith(
                  borderSide: const BorderSide(color: muted),
                ),
              ),
            ),
          ),
          displayControls(
            quick,
            (v) => setState(() => quick = v),
            displayColumns,
            (v) => setState(() => displayColumns = v),
          ),
        ],
      ),
    );
  }

  Widget header(String text) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
    alignment: Alignment.centerLeft,
    child: title(caps(text), 22),
  );
  Widget categories() {
    final rows = catalog.products
        .where((p) => matchesGender(p['gender'], gender))
        .toList();
    final names = {
      allProducts,
      ...types,
      ...catalog.products.map((p) => p['category'] as String),
    }.toList();
    return Column(
      children: [
        header('Kategoriler'),
        pills(['Tümü', 'Erkek', 'Kadın', 'Unisex'], gender, selectGender),
        Expanded(
          child: ListView.separated(
            padding: gutter,
            itemCount: names.length,
            separatorBuilder: (_, i) => const Divider(),
            itemBuilder: (_, i) {
              final name = names[i];
              final count = i == 0
                  ? rows.length
                  : rows.where((p) => p['category'] == name).length;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 62,
                title: Text(
                  name,
                  style: TextStyle(
                    fontWeight: i == 0 ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$count ürün', style: const TextStyle(color: muted)),
                    const SizedBox(width: 10),
                    const Icon(Icons.chevron_right, size: 20, color: muted),
                  ],
                ),
                onTap: () => setState(() {
                  selectedType = name;
                  sorting = 0;
                  active = {
                    if (gender != 'Tümü') 'gender': <dynamic>{gender},
                  };
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> sortMenu() async {
    final next = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            title('Sırala'),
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

  Widget listing() {
    final rows = catalog.products
        .where(
          (p) => selectedType == allProducts || selectedType == p['category'],
        )
        .toList();
    final result = filtered(rows, active, sorting);
    final selection = active['brand'] ?? <dynamic>{};
    final others = {...active}..remove('brand');
    final ids = filtered(
      rows,
      others,
      0,
    ).where((p) => p['product_url'] != null).map((p) => p['brand']).toSet();
    final brands = catalog.brands
        .where(
          (b) =>
              brandMarks.containsKey(b['id']) &&
              (ids.contains(b['id']) || selection.contains(b['id'])),
        )
        .toList();

    final chips = [
      for (final e in active.entries)
        for (final v in e.value)
          Center(
            child: InputChip(
              backgroundColor: mist,
              side: const BorderSide(color: lime),
              labelStyle: const TextStyle(color: lime),
              deleteIconColor: lime,
              shape: const StadiumBorder(),
              label: Text(label(catalog, e.key, v)),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => setState(() => e.value.remove(v)),
            ),
          ),
    ];
    return Column(
      children: [
        Row(
          children: [
            BackButton(onPressed: () => setState(() => selectedType = null)),
            Expanded(child: title(selectedType!, 21)),
            Text('${result.length} ürün', style: const TextStyle(color: muted)),
            const SizedBox(width: 16),
          ],
        ),
        const Divider(),
        if (brands.isNotEmpty)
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
            resultsKey: '$selectedType-$sorting-$active',
            controls: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final next = await showFilters(
                            context,
                            catalog,
                            rows,
                            active,
                          );
                          if (mounted && next != null)
                            setState(() => active = next);
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.tune, size: 19),
                              const SizedBox(width: 6),
                              const Text('Filtreler'),
                              if (chips.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: CircleAvatar(
                                    backgroundColor: lime,
                                    radius: 10,
                                    child: Text(
                                      '${chips.length}',
                                      style: const TextStyle(
                                        color: canvas,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(width: 1, height: 22, color: line),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: sortMenu,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        icon: const Icon(Icons.swap_vert, size: 19),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            ['Sırala', 'Artan Fiyat', 'Azalan Fiyat'][sorting],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                if (chips.isNotEmpty) rail(48, chips),
              ],
            ),
            body: grid(result, 'list-$selectedType-$sorting-$active'),
          ),
        ),
      ],
    );
  }

  Widget likedPage() {
    final rows = catalog.products
        .where((p) => favorites.contains(p['id']))
        .toList();
    return Column(
      children: [
        header('Favoriler (${rows.length})'),
        Expanded(
          child: rows.isNotEmpty
              ? grid(rows, 'liked')
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.favorite_border, size: 44, color: muted),
                      gap,
                      title('Henüz favorin yok', 20),
                      gap,
                      FilledButton(
                        onPressed: () {
                          search.clear();
                          query = '';
                          quick = 'Tümü';
                          navigate(0);
                        },
                        child: const Text("Keşfet'e Git"),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> detail(RowData p) async {
    String? selected;
    final related = catalog.similar(p);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            final added = studio.contains(p['id']);
            final suggested = size(p);
            return Scaffold(
              key: ValueKey("detail-${p['id']}"),
              backgroundColor: canvas,
              bottomNavigationBar: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    onPressed: () async {
                      try {
                        if (await launchUrl(
                          Uri.parse(
                            p['product_url'] ??
                                catalog.brand(p['brand'])['url'],
                          ),
                          mode: LaunchMode.externalApplication,
                        ))
                          return;
                      } catch (_) {}
                      if (ctx.mounted)
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Mağaza açılamadı.')),
                        );
                    },
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: Text(
                      p['product_url'] == null ? 'MAĞAZAYI AÇ' : 'MAĞAZADA GÖR',
                    ),
                  ),
                ),
              ),
              body: SafeArea(
                bottom: false,
                child: Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      children: [
                        portrait(p, large: true),
                        gap,
                        brandLabel(brandName(p)),
                        const SizedBox(height: 5),
                        title(p['title'], 21),
                        gap,
                        title(displayPrice(p), 24),
                        if (p['price_usd'] != null)
                          Text("Mağaza fiyatı: ${p['price_usd']} USD"),
                        if (changes.containsKey(p['id']))
                          Text(changes[p['id']]!),
                        gap,
                        flow([
                          capsule(
                            p['color'],
                            dot: Color(colors[p['color']] ?? 0xff999999),
                          ),
                          if (fitOf(p).isNotEmpty) capsule(fitOf(p)),
                          if ((p['neckline'] ?? '').isNotEmpty)
                            capsule(p['neckline']),
                          if (p['fabric'] != 'Belirtilmemiş' ||
                              p['gsm'] != null)
                            capsule(
                              [
                                if (p['fabric'] != 'Belirtilmemiş') p['fabric'],
                                if (p['gsm'] != null) "${p['gsm']} g/m²",
                              ].join(' · '),
                            ),
                        ]),
                        gap,
                        const Divider(),
                        gap,
                        title(p['in_stock'] ? 'Beden Seç' : 'Tükendi', 16),
                        flow(
                          (p['sizes'] as List).cast<String>().map(
                            (s) => choice(
                              s,
                              s == selected,
                              () => update(
                                () => selected = selected == s ? null : s,
                              ),
                              recommended:
                                  s == suggested &&
                                  s != 'Belirtilmemiş' &&
                                  p['in_stock'],
                            ),
                          ),
                        ),
                        gap,
                        OutlinedButton.icon(
                          icon: const Icon(Icons.checkroom_outlined, size: 18),
                          onPressed: () {
                            change(() {
                              if (added) {
                                studio.remove(p['id']);
                              } else {
                                studio.add(p['id']);
                              }
                            });
                            update(() {});
                          },
                          label: Text(
                            added
                                ? 'Stüdyodan çıkar'
                                : 'Kombin Stüdyosuna Ekle',
                          ),
                        ),
                        if (related.isNotEmpty) ...[
                          gap,
                          title('Benzer ürünler', 18),
                          for (final q in related)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(brandName(q)),
                              subtitle: Text(q['title']),
                              trailing: Text(displayPrice(q)),
                              key: ValueKey("similar-${q['id']}"),
                              onTap: () async {
                                await detail(q);
                                if (ctx.mounted) update(() {});
                              },
                            ),
                        ],
                      ],
                    ),
                    Positioned(
                      top: 16,
                      left: 22,
                      right: 22,
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Geri',
                            style: IconButton.styleFrom(
                              backgroundColor: glass,
                              foregroundColor: ink,
                            ),
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                          const Spacer(),
                          heart(favorites.contains(p['id']), () {
                            toggle(p);
                            update(() {});
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  int studioTab = 0;
  void selectStudio(int index) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => studioTab = index);
  }

  Widget studioTabs() {
    const labels = ['Hazır Kombinler', 'Kendi Kombinin', 'Kaydedilenler'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: studioTab == i,
              button: true,
              child: InkWell(
                onTap: () => selectStudio(i),
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: studioTab == i ? lime : line,
                        width: studioTab == i ? 2 : 1,
                      ),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: studioTab == i ? ink : muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget pieceInfo(RowData p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      brandLabel(brandName(p)),
      const SizedBox(height: 3),
      Text(
        p['title'],
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      Text(displayPrice(p), style: priceStyle),
    ],
  );

  Widget storeList(List<RowData> pieces) => FilledButton(
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: gutter,
          children: [
            title('Mağazalarda Gör', 20),
            gap,
            for (final p in pieces)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                leading: SizedBox(width: 44, child: portrait(p)),
                title: pieceInfo(p),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => detail(p),
              ),
          ],
        ),
      ),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text('Mağazalarda Gör (${pieces.length})'),
    ),
  );

  Widget totalPrice(List<RowData> pieces) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            pieces.any((p) => p['price_usd'] != null)
                ? 'Yaklaşık toplam'
                : 'Kombin toplamı',
            style: const TextStyle(color: muted),
          ),
        ),
        Text(
          "${pieces.fold<num>(0, (sum, p) => sum + p['price']).toStringAsFixed(2).replaceAll('.', ',')} ₺",
          style: priceStyle,
        ),
      ],
    ),
  );

  Widget look(List<String> ids, {bool editable = false}) {
    final pieces = ids
        .map((id) => catalog.products.where((p) => p['id'] == id).firstOrNull)
        .whereType<RowData>()
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in pieces)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 6),
            leading: SizedBox(width: 44, child: portrait(p)),
            title: pieceInfo(p),
            onTap: () => detail(p),
            trailing: IconButton(
              tooltip: editable ? 'Çıkar' : 'Başka markayla değiştir',
              icon: Icon(editable ? Icons.close : Icons.swap_horiz),
              onPressed: () {
                if (editable) {
                  change(() => ids.remove(p['id']));
                  return;
                }
                final alternatives = catalog.similar(p)
                  ..sort((a, b) => a['brand'].compareTo(b['brand']));
                if (alternatives.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Stokta eşleşme yok.')),
                  );
                  return;
                }
                final next =
                    alternatives
                        .where((q) => q['brand'] > p['brand'])
                        .firstOrNull ??
                    alternatives.first;
                setState(() => ids[ids.indexOf(p['id'])] = next['id']);
              },
            ),
          ),
        if (pieces.length != ids.length)
          const Text('Bazı parçalar artık katalogda yok.'),
        if (pieces.isNotEmpty) ...[
          const Divider(),
          totalPrice(pieces),
          Row(
            children: [
              if (editable) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => change(() {
                      saved.add(studio.toList());
                      studio.clear();
                      selectStudio(2);
                    }),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Kombini Kaydet'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(child: storeList(pieces)),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> outfits() => [
    if (studioTab == 0) ...[
      const Text(
        'Alternatifleri görmek için parçaya dokun.',
        style: TextStyle(color: muted),
      ),
      gap,
      for (final entry in catalog.outfits.asMap().entries)
        readyLook(entry.key, entry.value),
    ] else if (studioTab == 1)
      block(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (studio.isEmpty)
              const Text(
                'Ürün ayrıntısından parçalar ekle veya bir hazır kombini düzenle.',
              ),
            look(studio, editable: true),
            gap,
            OutlinedButton.icon(
              onPressed: () => navigate(0),
              icon: const Icon(Icons.add),
              label: const Text('Parça ekle'),
            ),
          ],
        ),
      )
    else ...[
      if (saved.isEmpty)
        const Center(
          child: Text(
            'Henüz kaydedilen kombin yok.',
            style: TextStyle(color: muted),
          ),
        ),
      for (final ids in saved)
        block(
          Column(
            children: [
              look(ids),
              TextButton(
                onPressed: () => change(() => saved.remove(ids)),
                child: const Text('Kombini sil'),
              ),
            ],
          ),
        ),
    ],
  ];
  final expandedParts = <int, int>{};
  Widget readyLook(int index, RowData data) {
    final ids = looks.putIfAbsent(
      index,
      () => List<String>.from(data['items']),
    );
    final part = expandedParts[index];
    final options = (data['options'] as List)
        .map((v) => List<String>.from(v))
        .toList();
    Widget piece(int i) {
      final p = catalog.item(ids[i]);
      final selected = part == i;
      return InkWell(
        key: ValueKey('outfit-$index-$i'),
        onTap: () => setState(() {
          if (selected) {
            expandedParts.remove(index);
          } else {
            expandedParts[index] = i;
          }
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(width: 66, child: portrait(p)),
              const SizedBox(width: 12),
              Expanded(child: pieceInfo(p)),
              const SizedBox(width: 6),
              Icon(
                selected ? Icons.expand_less : Icons.swap_horiz,
                color: selected ? ink : muted,
              ),
            ],
          ),
        ),
      );
    }

    return block(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data['title'],
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
          gap,
          piece(0),
          const Divider(),
          piece(1),
          const Divider(),
          totalPrice(ids.map(catalog.item).toList()),
          if (part != null) ...[
            Builder(
              builder: (context) {
                final p = catalog.item(ids[part]);
                final alternatives = options[part]
                    .where((id) => id != p['id'])
                    .map(catalog.item)
                    .toList();
                final features = [
                  p['category'],
                  cuts[p['fit']] ??
                      const {
                        'Slim': 'Dar kalıp',
                        'Wide': 'Geniş paça',
                        'Cropped': 'Kısa kesim',
                        'Boyfriend': 'Bol kesim',
                      }[p['fit']],
                  p['neckline'],
                  p['detail'],
                ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      features,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new, size: 16),
                      onPressed: () => detail(p),
                      label: Text('Ürünü incele • ${displayPrice(p)}'),
                    ),
                    title('Alternatif parçalar', 16),
                    gap,
                    rail(276, [
                      for (final q in alternatives)
                        SizedBox(
                          width: 135,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () => detail(q),
                                child: art(q, 116),
                              ),
                              Text(
                                brandName(q),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                q['title'],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                displayPrice(q),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    setState(() => ids[part] = q['id']),
                                child: const Text('Değiştir'),
                              ),
                            ],
                          ),
                        ),
                    ]),
                  ],
                );
              },
            ),
          ],
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: const Text(
              'Neden bu kombin çalışıyor?',
              style: TextStyle(fontSize: 14),
            ),
            children: [Text(data['note'])],
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Stüdyoya ekle'),
                  onPressed: () {
                    change(
                      () => studio.addAll(
                        ids.where((id) => !studio.contains(id)),
                      ),
                    );
                    selectStudio(1);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: storeList(ids.map(catalog.item).toList())),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> profile() => [
    title('PROFİL', 22),
    gap,
    block(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('Ölçülerim', 20),
          gap,
          title('Boy • ${height.round()} cm', 18),
          Slider(
            min: 140,
            max: 215,
            divisions: 75,
            value: height,
            onChanged: (v) => setState(() => height = v),
            onChangeEnd: (v) => prefs.setDouble('height', v),
          ),
          title('Kilo • ${weight.round()} kg', 18),
          Slider(
            min: 40,
            max: 160,
            divisions: 120,
            value: weight,
            onChanged: (v) => setState(() => weight = v),
            onChangeEnd: (v) => prefs.setDouble('weight', v),
          ),
        ],
      ),
    ),
    block(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('Giyim tercihi', 18),
          gap,
          flow(
            List.generate(
              3,
              (i) => choice(fits[i], fit == i, () {
                setState(() => fit = i);
                prefs.setInt('fit', i);
              }),
            ),
          ),
          gap,
          const Text(
            'Öneriler örnek ölçülerden tahmin edilir. Satın almadan önce mağazanın beden tablosunu kontrol et.',
            style: TextStyle(color: muted),
          ),
        ],
      ),
    ),
  ];
}
