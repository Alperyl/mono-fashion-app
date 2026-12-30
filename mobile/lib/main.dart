import 'package:flutter/foundation.dart' show kIsWeb;
import 'widgets/editorial_splash_overlay.dart';
import 'services/app_icon_service.dart';
import 'display_mode.dart';
import 'scroll_controls.dart';
import 'discovery.dart';
import 'brand_rail.dart';
import 'results.dart';
import 'catalog_signals.dart';
import 'entry.dart';
import 'categories.dart';
import 'dart:convert';
import 'package:flutter/gestures.dart' as gestures;
import 'package:flutter/painting.dart' as painting;
import 'shop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'catalog_repository.dart';

import 'theme_controller.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle, rootBundle;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  gestures.GestureBinding.instance.resamplingEnabled = true;
  painting.PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 150 * 1024 * 1024
    ..maximumSize = 250;
  runApp(
    Kolekt(controller: ThemeController(await SharedPreferences.getInstance())),
  );
}

class Kolekt extends StatelessWidget {
  const Kolekt({super.key, required this.controller, this.initialCatalog});
  final ThemeController controller;
  final Catalog? initialCatalog;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: controller,
    child: Home(initialCatalog: initialCatalog, themeController: controller),
    builder: (_, mode, home) => MaterialApp(
      theme: KolektTheme.light(),
      darkTheme: KolektTheme.dark(),
      themeMode: mode,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: KolektTheme.bars(Theme.of(context).brightness),
        child: AppIconSync(child: child!),
      ),
      debugShowCheckedModeBanner: false,
      title: 'KOLEKT',
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}

const tabs = ['Keşfet', 'Kategoriler', 'Kombin', 'Favoriler'];
const icons = [
  Icons.explore,
  Icons.grid_view_rounded,
  Icons.layers,
  Icons.favorite,
];
const outlines = [
  Icons.explore_outlined,
  Icons.grid_view_outlined,
  Icons.layers_outlined,
  Icons.favorite_border,
];

class Home extends StatefulWidget {
  final Catalog? initialCatalog;
  final ThemeController? themeController;
  const Home({super.key, this.initialCatalog, this.themeController});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Catalog catalog;
  late SharedPreferences prefs;
  bool ready = false, offline = false;
  int tab = 0, fit = 1;
  double height = 175, weight = 72;

  late CatalogSignals signals;
  Set<String> get discounted => signals.discounts;
  final changes = <String, String>{};
  final favorites = <String>{};
  final studio = <String>[];
  final saved = <List<String>>[];
  final looks = <int, List<String>>{};
  @override
  void initState() {
    super.initState();
    init();
  }

  // The demo uses a versioned, bundled snapshot without Android file I/O.
  Future<Catalog> _browserCatalog() async {
    final files = await Future.wait(
      ['brands', 'products', 'outfits'].map((key) async {
        final data = await rootBundle.load('assets/$key.json');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      }),
    );
    return Catalog.fromBytes(files, null, false);
  }

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    final initial =
        widget.initialCatalog ?? (kIsWeb ? await _browserCatalog() : null);
    late final CatalogRepository repository;
    if (initial == null) {
      repository = await CatalogRepository.open();
      catalog = await repository.initial(
        previousSignals: prefs.getString(CatalogSignals.key),
      );
      if (!mounted) return;
      signals = catalog.signals..persist(prefs);
    } else {
      catalog = initial;
      signals = CatalogSignals()..compare(prefs, initial.products);
    }
    final preferred = prefs.getString('defaultGender');
    if (preferred == 'Erkek' || preferred == 'Kadın') {
      gender = preferred!;
      directoryGender = gender;
      entering = false;
    }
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
      final fresh = await repository.refresh(
        previousSignals: prefs.getString(CatalogSignals.key),
      );
      if (!mounted || fresh == null) return;
      setState(() {
        signals = fresh.signals..persist(prefs);
        for (final id in favorites) {
          final product = fresh.findItem(id);
          if (product == null) continue;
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

  int directoryTab = 0, favoriteTab = 0;
  int discoverColumns = 2, favoriteColumns = 2;
  bool useDiscoveryGrid = false;
  String directoryGender = 'Tümü', favoriteFilter = 'Tümü';
  final visited = {0};
  Selection initialFilters = {};

  void selectGender(String value) {
    prefs.setString('defaultGender', value);
    setState(() {
      if (gender != value || directoryGender != value) selectedType = null;
      gender = value;
      directoryGender = value;
      quick = 'Tümü';
    });
  }

  void navigate(int index) {
    FocusScope.of(context).unfocus();
    setState(() {
      visited.add(index);
      tab = index;
    });
  }

  Widget switcher(List<String> labels, int index, ValueChanged<int> onSelect) =>
      Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: index == i,
                button: true,
                child: InkWell(
                  onTap: () => onSelect(i),
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: index == i
                              ? context.kolektColors.accent
                              : context.kolektColors.border,
                          width: index == i ? 2 : 1,
                        ),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: index == i
                              ? context.kolektColors.textPrimary
                              : context.kolektColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );

  Widget profileButton() => IconButton(
    tooltip: 'Profil',
    icon: const Icon(Icons.person_outline),
    onPressed: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatefulBuilder(
          builder: (profileContext, update) => Scaffold(
            appBar: AppBar(title: title('PROFİL', 20), centerTitle: false),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: profile(profileContext, (fn) {
                  setState(fn);
                  update(() {});
                }),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    child: TextField(
      readOnly: true,
      canRequestFocus: false,
      showCursor: false,
      enableInteractiveSelection: false,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CatalogSearch(
            catalog: catalog,
            prefs: prefs,
            favorites: favorites,
            onOpen: detail,
            onFavorite: toggle,
          ),
        ),
      ),
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: searchHint,
        hintStyle: TextStyle(color: context.kolektColors.textSecondary),
        prefixIcon: Icon(
          Icons.search,
          color: context.kolektColors.textSecondary,
        ),
        filled: true,
        fillColor: context.kolektColors.surface,
        border: context.kolektColors.searchBorder,
        enabledBorder: context.kolektColors.searchBorder,
      ),
    ),
  );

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
      color: context.kolektColors.surface,
      shape: context.kolektColors.tileShape,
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
    final filled =
        selected &&
        (solid || context.isGallery) &&
        !(recommended && context.isGallery);
    final highlighted = selected || recommended;
    return ChoiceChip(
      shape: const StadiumBorder(),
      side: highlighted
          ? BorderSide(
              color: context.kolektColors.accent,
              width: recommended && context.isGallery ? 1.5 : 1,
            )
          : context.kolektColors.outline,
      showCheckmark: false,
      backgroundColor: context.kolektColors.surface,
      selectedColor: filled
          ? context.kolektColors.accent
          : context.kolektColors.surface,
      label: Text(
        recommended ? '$label · Önerilen' : label,
        style: TextStyle(
          color: filled
              ? context.kolektColors.onAccent
              : highlighted
              ? context.kolektColors.accent
              : context.kolektColors.textPrimary,
          fontSize: 13,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      selected: selected,
      onSelected: (_) => tap(),
    );
  }

  Widget rail(double height, List<Widget> cards, {Key? key}) => SizedBox(
    height: height,
    child: ListView.separated(
      key: key,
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

      prefs.remove("watch:${p['id']}");
    } else {
      favorites.add(p['id']);
      watch(p);
    }
  });

  Widget grid(
    List<RowData> rows,
    String id,
    int columns, {
    double topInset = 0,
    String empty = 'Eşleşen ürün bulunamadı.',
  }) => rows.isEmpty
      ? Center(
          child: Padding(
            padding: gutter,
            child: Text(
              empty,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.kolektColors.textSecondary),
            ),
          ),
        )
      : GridSlide(
          columns: columns,
          child: ProductGrid(
            key: PageStorageKey('$id-$columns'),
            topInset: topInset,
            columns: columns,
            discounts: discounted,
            updates: changes,
            lowStock: signals.fewerSizes,
            rows: rows,
            catalog: catalog,
            favorites: favorites,
            onOpen: detail,
            onFavorite: toggle,
          ),
        );
  @override
  Widget build(BuildContext context) => EditorialLaunch(
    ready: ready,
    child: !ready
        ? const SizedBox.expand()
        : Stack(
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
          ),
  );

  Widget storefront() {
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (tab == 1 && selectedType != null) {
            setState(() => selectedType = null);
          } else {
            navigate(0);
          }
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: context.kolektColors.background,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: tab,
            children: [
              for (int i = 0; i < tabs.length; i++)
                TickerMode(
                  enabled: tab == i,
                  child: visited.contains(i)
                      ? page(i)
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: context.kolektColors.background,
            border: Border(top: BorderSide(color: context.kolektColors.border)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (int i = 0; i < tabs.length; i++)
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
                            color: tab == i
                                ? context.kolektColors.accent
                                : context.kolektColors.textSecondary,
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

  Widget page(int index) => switch (index) {
    0 => discover(),
    1 =>
      selectedType == null
          ? categories()
          : Results(
              category: selectedType!,
              initial: initialFilters,
              onBack: () => setState(() => selectedType = null),
              catalog: catalog,
              rows: selectedType == allProducts
                  ? catalog.products
                  : catalog.products
                        .where((p) => p['category'] == selectedType)
                        .toList(),
              favorites: favorites,
              onOpen: detail,
              onFavorite: toggle,
            ),
    2 => Column(
      children: [
        Padding(
          padding: gutter,
          child: Row(
            children: [
              title('KOMBİN', 20),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: goSaved,
                    icon: const Icon(Icons.favorite_border, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Kaydedilen Kombinlere Git',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        switcher(
          ['Hazır Kombinler', 'Kendi Kombinin'],
          studioTab,
          selectStudio,
        ),
        Expanded(
          child: ListView(
            key: PageStorageKey(
              'studio-$studioTab-$baseId-${editing == null ? -1 : saved.indexOf(editing!)}',
            ),
            padding: const EdgeInsets.all(16),
            children: outfits(),
          ),
        ),
      ],
    ),
    _ => likedPage(),
  };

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
    var columns = 2;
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
                backgroundColor: context.kolektColors.background,
                surfaceTintColor: Colors.transparent,
              ),
              body: SafeArea(
                top: false,
                child: ScrollControls(
                  resultsKey: filter,
                  controlsHeight:
                      50 + MediaQuery.textScalerOf(context).scale(18) * 1.6,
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
                              style: TextStyle(
                                color: context.kolektColors.textSecondary,
                              ),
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
                  body: (topInset) => items.isEmpty
                      ? const Center(child: Text('Eşleşen ürün bulunamadı.'))
                      : GridSlide(
                          columns: columns,
                          child: ProductGrid(
                            topInset: topInset,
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
        .where((p) => matchesGender(p['gender'], gender))
        .toList();
    final items = switch (quick) {
      'Tümü' => rows,
      'New Drop' =>
        rows.where((p) => p['featured_kind'] == 'New Drop').toList(),
      _ =>
        catalog.products
            .where(
              (p) =>
                  matchesGender(p['gender'], gender) &&
                  (quick == 'İndirimdekiler'
                      ? discounted.contains(p['id'])
                      : quickMatch(p, quick)),
            )
            .toList(),
    };
    final filters = pills(
      [
        'Tümü',
        'New Drop',
        'İndirimdekiler',
        'Boxy',
        'Baggy',
        'Oversize',
        'Regular',
      ],
      quick,
      (v) => setState(() => quick = v),
    );
    return Discovery(
      header: Padding(
        padding: gutter,
        child: Row(
          children: [
            Text('KOLEKT', style: context.kolektColors.wordmark),
            const SizedBox(width: 6),
            Flexible(
              child: PopupMenuButton<String>(
                tooltip: 'Kategori değiştir',
                initialValue: gender,
                onSelected: selectGender,
                itemBuilder: (_) => [
                  for (final value in ['Kadın', 'Erkek'])
                    PopupMenuItem(value: value, child: Text(value)),
                ],
                child: SizedBox(
                  height: 46,
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          gender,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.isGallery
                                ? context.kolektColors.textPrimary
                                : context.kolektColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        Icons.expand_more,
                        size: 16,
                        color: context.isGallery
                            ? context.kolektColors.textPrimary
                            : context.kolektColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (offline)
              Icon(
                Icons.cloud_off_outlined,
                size: 18,
                color: context.kolektColors.textSecondary,
              ),
            profileButton(),
          ],
        ),
      ),
      key: ValueKey(gender),
      filters: quick,
      showShelves: () => setState(() {
        quick = 'Tümü';
        useDiscoveryGrid = false;
      }),
      filteredGrid: quick == 'Tümü' && !useDiscoveryGrid
          ? null
          : (topInset) => grid(
              items,
              'discover-$gender-$quick',
              discoverColumns,
              topInset: topInset,
              empty: quick == 'İndirimdekiler'
                  ? 'Henüz fiyatı düşen ürün gözlenmedi.'
                  : 'Eşleşen ürün bulunamadı.',
            ),
      onBrand: openBrand,
      catalog: catalog,
      rows: rows,
      favorites: favorites,
      onOpen: detail,
      onFavorite: toggle,
      controls: DisplayControls(
        filters: filters,
        columns: discoverColumns,
        onChange: (n) => setState(() {
          discoverColumns = n;
          useDiscoveryGrid = true;
        }),
      ),
    );
  }

  Widget categories() {
    final rows = catalog.products.where(
      (p) => matchesGender(p['gender'], directoryGender),
    );
    final categories = <String, int>{},
        brands = <int, int>{},
        fits = <String, int>{};
    var count = 0;
    for (final p in rows) {
      count++;
      categories.update(p['category'], (n) => n + 1, ifAbsent: () => 1);
      brands.update(p['brand'], (n) => n + 1, ifAbsent: () => 1);
      fits.update(fitOf(p), (n) => n + 1, ifAbsent: () => 1);
    }
    final ordered = catalog.brands.toList()
      ..sort((a, b) => normalize(a['name']).compareTo(normalize(b['name'])));
    Widget item(String name, int total, {RowData? brand, bool cut = false}) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: 62,
          leading: brand == null
              ? null
              : CircleAvatar(
                  backgroundColor: context.logoBackground,
                  child: brandMark(context, brand),
                ),
          title: Text(
            name,
            style: TextStyle(
              fontWeight: name == allProducts
                  ? FontWeight.bold
                  : FontWeight.w500,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$total ürün',
                style: TextStyle(color: context.kolektColors.textSecondary),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: context.kolektColors.textSecondary,
              ),
            ],
          ),
          onTap: () => setState(() {
            selectedType = brand == null && !cut ? name : allProducts;
            initialFilters = {
              if (directoryGender != 'Tümü') 'gender': {directoryGender},
              if (brand != null) 'brand': {brand['id']},
              if (cut) 'cut_type': {name},
            };
          }),
        );
    final items = [
      if (directoryTab == 0) ...[
        item(allProducts, count),
        for (final name in {
          ...types,
          'Takım',
          'Diğer',
          ...catalog.products.map((p) => p['category'] as String),
        })
          item(name, categories[name] ?? 0),
      ] else if (directoryTab == 1)
        for (final b in ordered) item(b['name'], brands[b['id']] ?? 0, brand: b)
      else
        for (final name in ['Baggy', 'Boxy', 'Oversize', 'Regular'])
          item(name, fits[name] ?? 0, cut: true),
    ];
    return Column(
      children: [
        searchBar(),
        pills(
          ['Tümü', 'Erkek', 'Kadın', 'Unisex'],
          directoryGender,
          (v) => setState(() => directoryGender = v),
        ),
        switcher(
          ['Kategoriler', 'Markalar', 'Kalıplar'],
          directoryTab,
          (i) => setState(() => directoryTab = i),
        ),
        Expanded(
          child: ListView.separated(
            key: PageStorageKey('directory-$directoryTab'),
            padding: gutter,
            itemCount: items.length,
            itemBuilder: (_, i) => items[i],
            separatorBuilder: (_, i) => const Divider(),
          ),
        ),
      ],
    );
  }

  void goSaved() {
    favoriteTab = 1;
    navigate(3);
  }

  Widget emptyState(
    IconData icon,
    String message,
    String action,
    VoidCallback tap,
  ) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 44, color: context.kolektColors.textSecondary),
        gap,
        title(message, 19),
        gap,
        FilledButton(onPressed: tap, child: Text(action)),
      ],
    ),
  );
  Widget likedPage() {
    final rows = catalog.products
        .where((p) => favorites.contains(p['id']))
        .toList();
    final shown = rows
        .where(
          (p) => switch (favoriteFilter) {
            'İndirime Girenler' => discounted.contains(p['id']),
            'Stoğu Azalanlar' =>
              signals.fewerSizes.contains(p['id']) || !p['in_stock'],
            _ => true,
          },
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: gutter,
          child: Row(
            children: [
              Expanded(child: title('FAVORİLER', 21)),
              profileButton(),
            ],
          ),
        ),
        switcher(
          ['Ürünler', 'Kombinler'],
          favoriteTab,
          (i) => setState(() => favoriteTab = i),
        ),
        if (favoriteTab == 0) ...[
          DisplayControls(
            filters: pills(
              ['Tümü', 'İndirime Girenler', 'Stoğu Azalanlar'],
              favoriteFilter,
              (v) => setState(() => favoriteFilter = v),
            ),
            columns: favoriteColumns,
            onChange: (n) => setState(() => favoriteColumns = n),
          ),
          Expanded(
            child: rows.isEmpty
                ? emptyState(
                    Icons.favorite_border,
                    'Henüz favorin yok',
                    "Keşfet'e Git",
                    () {
                      quick = 'Tümü';
                      favoriteFilter = 'Tümü';
                      navigate(0);
                    },
                  )
                : grid(
                    shown,
                    'liked-$favoriteFilter',
                    favoriteColumns,
                    empty: favoriteFilter == 'Stoğu Azalanlar'
                        ? 'Bedeni azalan veya tükenen favori ürünün yok.'
                        : 'Fiyatı düşen favori ürünün yok.',
                  ),
          ),
        ] else
          Expanded(
            child: saved.isEmpty
                ? emptyState(
                    Icons.checkroom,
                    'Henüz kaydedilen kombin yok',
                    'Kombin Oluştur',
                    () {
                      selectStudio(1);
                      navigate(2);
                    },
                  )
                : ListView.builder(
                    scrollCacheExtent: productCacheExtent,
                    key: const PageStorageKey('saved'),
                    padding: const EdgeInsets.all(16),
                    itemCount: saved.length,
                    itemBuilder: (_, i) => savedCard(i),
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
            final added = currentStudio.contains(p['id']);
            final suggested = size(p);
            return Scaffold(
              key: ValueKey("detail-${p['id']}"),
              backgroundColor: context.kolektColors.background,
              bottomNavigationBar: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    onPressed: () async {
                      try {
                        if (await launchUrl(
                          Uri.parse(p['product_url']),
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
                    label: const Text('MAĞAZADA GÖR'),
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
                        brandLabel(context, brandName(p)),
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
                            context,
                            p['color'],
                            dot: Color(colors[p['color']] ?? 0xff999999),
                          ),
                          if (fitOf(p).isNotEmpty) capsule(context, fitOf(p)),
                          if ((p['neckline'] ?? '').isNotEmpty)
                            capsule(context, p['neckline']),
                          if (p['fabric'] != 'Belirtilmemiş' ||
                              p['gsm'] != null)
                            capsule(
                              context,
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
                                currentStudio.remove(p['id']);
                                if (baseId == p['id']) baseId = null;
                              } else {
                                currentStudio.add(p['id']);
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
                        gap,
                        OutlinedButton.icon(
                          onPressed: () => combine(p),
                          icon: Icon(
                            Icons.layers_outlined,
                            color: context.kolektColors.accent,
                          ),
                          label: const Text('Bu Parçayla Kombinle'),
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
                              backgroundColor:
                                  context.kolektColors.overlayBadgeBg,
                              side: context.badgeEdge,
                              foregroundColor:
                                  context.kolektColors.overlayBadgeFg,
                            ),
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                          const Spacer(),
                          heart(context, favorites.contains(p['id']), () {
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
  String? baseId;
  List<String>? editing, draft;
  List<String> get currentStudio => draft ?? studio;
  void selectStudio(int index) => setState(() => studioTab = index);

  List<RowData> piecesFor(List<String> ids) =>
      ids.map(catalog.findItem).whereType<RowData>().toList();

  Widget savedCard(int index) {
    final ids = saved[index];
    final pieces = piecesFor(ids);
    return block(
      Column(
        children: [
          InkWell(
            onTap: () {
              editing = ids;
              draft = ids.toList();
              baseId = null;
              studioTab = 1;
              navigate(2);
            },
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: title(
                        'Kombin ${index + 1} · ${pieces.length} parça',
                        17,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: context.kolektColors.textSecondary,
                    ),
                  ],
                ),
                gap,
                if (pieces.isNotEmpty)
                  Row(
                    children: [
                      for (final p in pieces.take(4))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: portrait(p),
                          ),
                        ),
                      if (pieces.length == 1) const Spacer(),
                    ],
                  ),
                if (pieces.length != ids.length)
                  const Text('Bazı parçalar artık katalogda yok.'),
                totalPrice(pieces),
              ],
            ),
          ),
          const Divider(),
          TextButton.icon(
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: () => change(() {
              if (identical(editing, ids)) {
                editing = null;
                draft = null;
                baseId = null;
              }
              saved.remove(ids);
            }),
            label: const Text('Kombini sil'),
          ),
        ],
      ),
    );
  }

  void saveStudio() {
    change(() {
      if (editing != null) {
        editing!
          ..clear()
          ..addAll(currentStudio);
        editing = null;
        draft = null;
      } else {
        saved.add(studio.toList());
        studio.clear();
      }
      baseId = null;
    });
    goSaved();
  }

  void combine(RowData p) {
    change(() {
      baseId = p['id'];
      currentStudio.remove(baseId);
      currentStudio.insert(0, baseId!);
      studioTab = 1;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
    navigate(2);
  }

  Widget complements() {
    final selected = baseId!;
    final base = catalog.findItem(selected);
    if (base == null) return const SizedBox.shrink();
    // Only offer pairs already published together by the catalog.
    final suggestions = <String>{};
    for (final outfit in catalog.outfits) {
      final options = outfit['options'] as List;
      for (var side = 0; side < 2; side++) {
        if ((options[side] as List).contains(selected)) {
          suggestions.addAll((options[1 - side] as List).cast<String>());
        }
      }
    }
    suggestions.removeAll(currentStudio);
    final options = suggestions.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Baz parça · ${base['title']}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.kolektColors.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
        gap,
        title('Tamamlayıcı parçalar', 17),
        gap,
        if (suggestions.isEmpty)
          Text(
            'Bu parça için katalogda başka eşleşme yok. Parça ekleyerek kombinini tamamlayabilirsin.',
            style: TextStyle(color: context.kolektColors.textSecondary),
          )
        else
          SizedBox(
            height: 222 + MediaQuery.textScalerOf(context).scale(88),
            child: ListView.separated(
              scrollCacheExtent: productCacheExtent,
              key: PageStorageKey("complements-$selected"),
              scrollDirection: Axis.horizontal,
              itemCount: suggestions.length,
              separatorBuilder: (_, i) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final p = catalog.item(options[i]);
                return SizedBox(
                  width: 116,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: () => detail(p),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [portrait(p), pieceInfo(p)],
                        ),
                      ),
                      const Spacer(),
                      OutlinedButton(
                        onPressed: () =>
                            change(() => currentStudio.add(p['id'])),
                        child: const Text('Ekle'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        gap,
        const Divider(),
        gap,
      ],
    );
  }

  Widget pieceInfo(RowData p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      brandLabel(context, brandName(p)),
      const SizedBox(height: 3),
      Text(
        p['title'],
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          displayPrice(p),
          maxLines: 1,
          style: context.kolektColors.priceStyle,
        ),
      ),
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
        child: CustomScrollView(
          // The modal sizes to short outfits and is never nested in a list.
          shrinkWrap: true,
          slivers: [
            SliverPadding(
              padding: gutter,
              sliver: SliverList.builder(
                itemCount: pieces.length + 1,
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: title('Mağazalarda Gör', 20),
                    );
                  }
                  final p = pieces[i - 1];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    leading: SizedBox(width: 44, child: portrait(p)),
                    title: pieceInfo(p),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => detail(p),
                  );
                },
              ),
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
            style: TextStyle(color: context.kolektColors.textSecondary),
          ),
        ),
        Text(
          "${pieces.fold<num>(0, (sum, p) => sum + p['price']).toStringAsFixed(2).replaceAll('.', ',')} ₺",
          style: context.kolektColors.priceStyle,
        ),
      ],
    ),
  );

  Widget look(List<String> ids) {
    final pieces = piecesFor(ids);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in pieces)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 6),
            leading: SizedBox(width: 44, child: portrait(p)),
            title: pieceInfo(p),
            onTap: () => detail(p),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Başka markayla değiştir',
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: () {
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
                    change(() {
                      if (baseId == p['id']) baseId = next['id'];
                      ids[ids.indexOf(p['id'])] = next['id'];
                    });
                  },
                ),
                IconButton(
                  tooltip: 'Çıkar',
                  icon: const Icon(Icons.close),
                  onPressed: () => change(() {
                    ids.remove(p['id']);
                    if (baseId == p['id']) baseId = null;
                  }),
                ),
              ],
            ),
          ),
        if (pieces.length != ids.length)
          const Text('Bazı parçalar artık katalogda yok.'),
        if (pieces.isNotEmpty) ...[
          const Divider(),
          totalPrice(pieces),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: saveStudio,
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Kombini Kaydet'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: storeList(pieces)),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> outfits() => [
    if (studioTab == 0) ...[
      Text(
        'Alternatifleri görmek için parçaya dokun.',
        style: TextStyle(color: context.kolektColors.textSecondary),
      ),
      gap,
      for (final entry in catalog.outfits.asMap().entries)
        readyLook(entry.key, entry.value),
    ] else
      block(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editing != null)
              TextButton(
                onPressed: () {
                  editing = null;
                  draft = null;
                  baseId = null;
                  goSaved();
                },
                child: const Text('Düzenlemeyi iptal et'),
              ),
            if (baseId != null) complements(),
            if (currentStudio.isEmpty)
              const Text(
                'Ürün ayrıntısından parçalar ekle veya bir hazır kombini düzenle.',
              ),
            look(currentStudio),
            gap,
            OutlinedButton.icon(
              onPressed: () => navigate(0),
              icon: const Icon(Icons.add),
              label: const Text('Parça ekle'),
            ),
          ],
        ),
      ),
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
                color: selected
                    ? context.kolektColors.textPrimary
                    : context.kolektColors.textSecondary,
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
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: context.kolektColors.textPrimary,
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
                    ], key: PageStorageKey("alternatives-$index-$part")),
                  ],
                );
              },
            ),
          ],
          ExpansionTile(
            key: PageStorageKey("note-$index"),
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
                      () => currentStudio.addAll(
                        ids.where((id) => !currentStudio.contains(id)),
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

  String typicalSize(String department) {
    final counts = <String, int>{};
    for (final p in catalog.products) {
      if (p['department'] != department ||
          p['in_stock'] != true ||
          !matchesGender(p['gender'], gender))
        continue;
      final recommended = size(p);
      if (recommended.isNotEmpty && recommended != 'Belirtilmemiş') {
        counts.update(recommended, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    if (counts.isEmpty) return '—';
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  Widget sizeSummary() => block(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title('Senin İçin Önerilen Beden Özeti', 18),
        gap,
        for (final department in ['Üst Giyim', 'Alt Giyim'])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(child: Text(department)),
                capsule(context, typicalSize(department), highlight: true),
              ],
            ),
          ),
        Text(
          'Stoktaki ürünlerde en sık önerilen bedenler. Kesim ve markaya göre değişebilir.',
          style: TextStyle(
            color: context.kolektColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
  List<Widget> profile(BuildContext profileContext, StateSetter refresh) {
    // The profile is a separate route and must subscribe to theme changes itself.
    final palette = profileContext.kolektColors;
    return [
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
              onChanged: (v) => refresh(() => height = v),
              onChangeEnd: (v) => prefs.setDouble('height', v),
            ),
            title('Kilo • ${weight.round()} kg', 18),
            Slider(
              min: 40,
              max: 160,
              divisions: 120,
              value: weight,
              onChanged: (v) => refresh(() => weight = v),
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
                  refresh(() => fit = i);
                  prefs.setInt('fit', i);
                }),
              ),
            ),
          ],
        ),
      ),
      sizeSummary(),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Varsayılan Cinsiyet'),
        trailing: DropdownButton<String>(
          value: gender,
          items: [
            for (final g in ['Kadın', 'Erkek'])
              DropdownMenuItem(value: g, child: Text(g)),
          ],
          onChanged: (v) {
            if (v != null) {
              selectGender(v);
              refresh(() {});
            }
          },
        ),
      ),
      if (widget.themeController case final controller?)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            gap,
            title('Görünüm', 18),
            const SizedBox(height: 8),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: controller,
              builder: (_, mode, _) => Row(
                children: [
                  for (final option in const [
                    ThemeMode.system,
                    ThemeMode.dark,
                    ThemeMode.light,
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                          backgroundColor: palette.surface,
                          selectedColor: palette.accent,
                          side: BorderSide(
                            color: mode == option
                                ? palette.accent
                                : palette.border,
                          ),
                          label: Center(
                            child: Text(
                              switch (option) {
                                ThemeMode.system => 'Sistem',
                                ThemeMode.dark => 'Koyu',
                                ThemeMode.light => 'Açık',
                              },
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: mode == option
                                    ? palette.onAccent
                                    : palette.textPrimary,
                              ),
                            ),
                          ),
                          selected: mode == option,
                          onSelected: (_) => controller.select(option),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
    ];
  }
}
