import 'categories.dart';
import 'dart:convert';
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'art.dart';

void main() => runApp(const Mono());

class Mono extends StatelessWidget {
  const Mono({super.key});
  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'MONO',
    locale: Locale('tr'),
    supportedLocales: [Locale('tr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Home(),
  );
}

const tabs = ['Keşfet', 'Kategoriler', 'Ara', 'Kombin', 'Favoriler', 'Profil'];
const icons = [
  Icons.explore_outlined,
  Icons.grid_view_rounded,
  Icons.search,
  Icons.auto_awesome_outlined,
  Icons.favorite_border,
  Icons.person_outline,
];
const coffee = Color(0xff38261f);
const mint = Color(0xffe8d2af);
const gap = SizedBox(height: 14);
final round = BorderRadius.circular(28);

class Home extends StatefulWidget {
  final Catalog? initialCatalog;
  const Home({super.key, this.initialCatalog});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Catalog catalog;
  late SharedPreferences prefs;
  bool ready = false, offline = false, stock = false;
  int tab = 0, fit = 1;
  double height = 175, weight = 72;
  RowData? store;
  String query = '', category = 'Tümü';
  final filters = <String, dynamic>{};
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
            final message = compareProduct(jsonDecode(previous), product);
            if (message.isNotEmpty) changes[id] = message;
          }
          watch(product);
        }
        filters.clear();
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
  Selection active = {};
  int sorting = 0;
  void openType(String? value) {
    scroll.jumpTo(0);
    setState(() {
      selectedType = value;
      active = {};
      sorting = 0;
    });
  }

  List<Widget> categories() {
    final products = catalog.products;
    final names = {
      allProducts,
      ...types,
      ...products.map((p) => p['category'] as String),
    };
    int count(String name) => name == allProducts
        ? products.length
        : products.where((p) => p['category'] == name).length;
    if (selectedType == null)
      return [
        title('Kategoriler', 30),
        gap,
        for (final name in names)
          block(
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: name == allProducts ? mint : paper,
                child: Icon(
                  name == allProducts ? Icons.apps : Icons.checkroom,
                  color: Colors.black87,
                ),
              ),
              title: Text(name),
              subtitle: Text('${count(name)} ürün'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openType(name),
            ),
          ),
      ];
    final rows = products
        .where(
          (p) => selectedType == allProducts || p['category'] == selectedType,
        )
        .toList();
    final result = filtered(rows, active, sorting);
    final total = active.values.fold<int>(0, (n, v) => n + v.length);
    return [
      Row(
        children: [
          IconButton(
            onPressed: () => openType(null),
            icon: const Icon(Icons.arrow_back),
          ),
          Expanded(child: title(selectedType!)),
        ],
      ),
      gap,
      Row(
        children: [
          FilledButton.icon(
            icon: const Icon(Icons.tune),
            label: Text(total == 0 ? 'Filtreler' : 'Filtreler ($total)'),
            onPressed: () async {
              final next = await showFilters(context, catalog, rows, active);
              if (mounted && next != null) setState(() => active = next);
            },
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButton<int>(
              isExpanded: true,
              value: sorting,
              items: [
                for (final e in [
                  'Varsayılan',
                  'Artan Fiyat',
                  'Azalan Fiyat',
                ].asMap().entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => sorting = v!),
            ),
          ),
        ],
      ),
      gap,
      flow([
        for (final e in active.entries)
          for (final v in e.value)
            InputChip(
              shape: const StadiumBorder(),
              label: Text(label(catalog, e.key, v)),
              onDeleted: () => setState(() => e.value.remove(v)),
            ),
      ]),
      Text('${result.length} ürün'),
      gap,
      ...grid(result),
    ];
  }

  void navigate(int index, [RowData? brand]) {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      tab = index;
      selectedType = null;
      store = brand;
      category = 'Tümü';
    });
  }

  String get style => store?['theme'] ?? 'home';
  bool get dark => style == 'lab' || style == 'zine';
  Color get paper => switch (style) {
    'editorial' => const Color(0xfffffefa),
    'poster' => const Color(0xffe7deff),
    'stone' => const Color(0xffeee5d7),
    'lab' => const Color(0xff0b1111),
    'zine' => const Color(0xff19191b),
    _ => const Color(0xfffcf9f5),
  };
  Widget title(String text, [double size = 23]) => Text(
    text,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: -.7,
    ),
  );
  Widget block(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      borderRadius: round,
      clipBehavior: Clip.antiAlias,
      color: dark ? Colors.white10 : Colors.white,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );
  Widget flow(Iterable<Widget> children) =>
      Wrap(spacing: 7, runSpacing: 5, children: children.toList());
  Widget choice(String label, bool selected, VoidCallback tap) => ChoiceChip(
    shape: const StadiumBorder(),
    showCheckmark: false,
    label: Text(label),
    selected: selected,
    onSelected: (_) => tap(),
  );
  Widget nav() => ClipRRect(
    borderRadius: BorderRadius.circular(45),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: ColoredBox(
        color: const Color(0xfafffcf8),
        child: Row(
          children: List.generate(
            tabs.length,
            (i) => Expanded(
              child: InkWell(
                onTap: () => navigate(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  margin: const EdgeInsets.all(5),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: i == tab
                        ? const Color(0xfff3e9dc)
                        : Colors.transparent,
                    borderRadius: round,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icons[i],
                        color: i == tab ? const Color(0xff94612b) : coffee,
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        child: Text(
                          tabs[i],
                          style: TextStyle(
                            fontSize: 11,
                            color: i == tab ? const Color(0xff94612b) : coffee,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!ready)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff573a2e),
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      fontFamily: switch (style) {
        'editorial' => 'serif',
        'zine' || 'lab' => 'monospace',
        'stone' => 'sans-serif-light',
        _ => 'sans-serif',
      },
    );
    return PopScope(
      canPop: store == null && tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (tab == 1 && selectedType != null) {
            openType(null);
          } else {
            navigate(0);
          }
        }
      },
      child: AnimatedTheme(
        data: theme,
        duration: const Duration(milliseconds: 350),
        child: Scaffold(
          backgroundColor: paper,
          body: SafeArea(
            child: Stack(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: ListView(
                    key: ValueKey('$tab-$style-${store?['id']}'),
                    controller: scroll,
                    primary: false,
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 116),
                    children: [
                      Row(
                        children: [
                          if (store != null)
                            IconButton(
                              onPressed: () => navigate(0),
                              icon: const Icon(Icons.arrow_back),
                            ),
                          Text(
                            'MONO',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 31,
                              letterSpacing: 2,
                              color: dark ? Colors.white : coffee,
                            ),
                          ),
                          const Spacer(),
                          if (offline)
                            const Icon(Icons.cloud_off_outlined, size: 18),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: coffee,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => navigate(3),
                            icon: const Icon(Icons.auto_awesome, size: 18),
                          ),
                          ActionChip(
                            shape: const StadiumBorder(),
                            avatar: const Icon(
                              Icons.favorite_outline,
                              size: 17,
                            ),
                            label: Text('${favorites.length}'),
                            onPressed: () => navigate(4),
                          ),
                        ],
                      ),
                      gap,
                      ...switch (tab) {
                        0 => store == null ? discover() : window(),
                        1 => categories(),
                        2 => find(),
                        3 => outfits(),
                        4 => [
                          title('Favorilerim', 30),
                          gap,
                          ...grid(
                            catalog.products
                                .where((p) => favorites.contains(p['id']))
                                .toList(),
                          ),
                        ],
                        _ => profile(),
                      },
                    ],
                  ),
                ),
                Positioned(bottom: 12, left: 12, right: 12, child: nav()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget section(String name, VoidCallback action) => Row(
    children: [
      Expanded(child: title(name, 18)),
      TextButton(onPressed: action, child: const Text('Tümü ↗')),
    ],
  );
  Widget rail(double height, List<Widget> cards) => SizedBox(
    height: height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
      separatorBuilder: (_, i) => const SizedBox(width: 12),
    ),
  );
  List<Widget> discover() {
    final featured = catalog.featured;
    final covers = <String, RowData>{};
    for (final p in featured) {
      covers.putIfAbsent(p['category'], () => p);
    }
    return [
      GestureDetector(
        onTap: () => navigate(2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: BoxDecoration(
            color: const Color(0xfff0ebe6),
            borderRadius: round,
          ),
          child: const Row(
            children: [
              Expanded(
                child: Text(
                  'Marka, ürün veya stil ara',
                  style: TextStyle(color: Color(0xff766960)),
                ),
              ),
              Icon(Icons.search, size: 22),
            ],
          ),
        ),
      ),
      gap,
      section(
        'Markalar',
        () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final b in catalog.brands)
                  ListTile(
                    title: Text(b['name']),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {
                      Navigator.pop(ctx);
                      navigate(0, b);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
      rail(95, [
        for (final b in catalog.brands)
          GestureDetector(
            onTap: () => navigate(0, b),
            child: SizedBox(
              width: 72,
              child: Column(
                children: [
                  Container(
                    height: 64,
                    width: 64,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: b['id'] == 0 ? coffee : Colors.white,
                      border: Border.all(color: const Color(0xffe9e1d9)),
                    ),
                    child: FittedBox(
                      child: Text(
                        (b['name'] as String).split(' ').first.toUpperCase(),
                        style: TextStyle(
                          color: b['id'] == 0 ? Colors.white : coffee,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          fontFamily: [0, 4, 6].contains(b['id'])
                              ? 'serif'
                              : 'sans-serif',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    b['name'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
      ]),
      if (featured.isEmpty)
        const Text(
          'Şu anda vitrinde ürün yok. Mağazalardan tüm ürünlere ulaşabilirsin.',
        ),
      if (featured.isNotEmpty) ...[
        section('Kategoriler', () => navigate(1)),
        rail(132, [
          for (final e in covers.entries)
            GestureDetector(
              onTap: () {
                navigate(1);
                openType(e.key);
              },
              child: SizedBox(
                width: 88,
                child: Column(
                  children: [
                    art(e.value, 104),
                    const SizedBox(height: 6),
                    Text(
                      e.key,
                      style: const TextStyle(fontSize: 12),
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
        ]),
        gap,
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: round,
            color: const Color(0xffeee3d9),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.all(17),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '✦  MONO',
                        style: TextStyle(
                          letterSpacing: 2,
                          fontSize: 11,
                          color: Color(0xff90673c),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Kombin\nstüdyosu',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 26,
                          height: 1.07,
                          color: coffee,
                        ),
                      ),
                      gap,
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: coffee),
                        onPressed: () => navigate(3),
                        child: const Text('İncele  →'),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () => detail(featured.first),
                  child: art(featured.first, 202),
                ),
              ),
            ],
          ),
        ),
        gap,
        title('Mağaza seçkileri', 23),
        gap,
        ...grid(featured),
      ],
    ];
  }

  List<Widget> window() {
    final name = store!['name'] as String;
    final rows = catalog.products
        .where(
          (p) =>
              p['brand'] == store!['id'] &&
              (category == 'Tümü' || category == p['department']),
        )
        .toList();
    return [
      if (dark)
        Text(
          'KOLEKSİYON  /  ${rows.length} PARÇA',
          style: const TextStyle(color: mint),
        ),
      Container(
        padding: EdgeInsets.symmetric(
          vertical: style == 'editorial' ? 40 : 16,
          horizontal: 10,
        ),
        decoration: BoxDecoration(
          borderRadius: round,
          color: style == 'poster' ? mint : null,
        ),
        child: Text(
          style == 'poster' ? name.toUpperCase() : name,
          textAlign: style == 'editorial' ? TextAlign.center : TextAlign.left,
          style: TextStyle(
            fontSize: style == 'stone' ? 36 : 45,
            height: 1,
            fontWeight: style == 'poster' ? FontWeight.w900 : FontWeight.w400,
            fontStyle: style == 'poster' ? FontStyle.italic : FontStyle.normal,
            letterSpacing: style == 'editorial' ? 5 : -2,
          ),
        ),
      ),
      if (style == 'lab')
        flow(
          ['Tümü', 'Üst Giyim', 'Alt Giyim', 'Dış Giyim', 'Aksesuar'].map(
            (c) => choice(c, category == c, () => setState(() => category = c)),
          ),
        ),
      gap,
      ...grid(rows),
    ];
  }

  Widget art(RowData p, double h) {
    final url = p['image_url'];
    final fallback = ColoredBox(
      color: const Color(0xffe8e6df),
      child: CustomPaint(painter: Garment(p)),
    );
    return SizedBox(
      height: h,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: round,
        child: url == null
            ? fallback
            : Image.network(
                url,
                fit: h == 320 ? BoxFit.contain : BoxFit.cover,
                cacheWidth: h > 175 ? 960 : 480,
                headers: const {
                  'User-Agent':
                      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36',
                },
                frameBuilder: (context, child, frame, sync) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: frame == null
                      ? const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : child,
                ),
                errorBuilder: (context, error, stack) => fallback,
              ),
      ),
    );
  }

  String displayPrice(RowData p) {
    final amount = (p['price'] as num).toStringAsFixed(2).replaceAll('.', ',');
    return p['price_usd'] == null
        ? '$amount ₺'
        : "${p['price_usd']} USD • ≈ $amount ₺";
  }

  String brandName(RowData p) => catalog.brand(p['brand'])['name'];
  String size(RowData p) =>
      suggest(p, catalog.brand(p['brand']), height, weight, fit);
  Widget tile(RowData p, {bool wide = false}) {
    final liked = favorites.contains(p['id']);
    return GestureDetector(
      onTap: () => detail(p),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white10
              : style == 'editorial'
              ? const Color(0xfff4f3ef)
              : Colors.white,
          borderRadius: round,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                art(p, wide ? 290 : 202),
                Positioned(
                  right: 0,
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white70,
                      foregroundColor: coffee,
                    ),
                    tooltip: 'Favori',
                    onPressed: () => change(() {
                      if (liked) {
                        favorites.remove(p['id']);
                        changes.remove(p['id']);
                        prefs.remove("watch:${p['id']}");
                      } else {
                        favorites.add(p['id']);
                        watch(p);
                      }
                    }),
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      color: liked ? Colors.red : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              p['product_url'] == null
                  ? "${brandName(p)} • Örnek"
                  : brandName(p),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            Text(p['title']),
            if (changes.containsKey(p['id'])) Text(changes[p['id']]!),
            Text(
              "${displayPrice(p)}${p['in_stock'] ? '' : ' • Tükendi'}",
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> grid(List<RowData> rows) {
    if (rows.isEmpty) return [const Text('Burada henüz ürün yok.')];
    final result = <Widget>[];
    for (int i = 0; i < rows.length;) {
      final wide = style == 'stone' || style == 'poster' && i % 3 == 0;
      final asymmetric = style == 'editorial';
      final first = i++;
      result.add(
        wide
            ? tile(rows[first], wide: true)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: asymmetric && first % 4 == 0 ? 3 : 2,
                    child: tile(
                      rows[first],
                      wide: asymmetric && first % 4 == 0,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: asymmetric && first % 4 != 0 ? 3 : 2,
                    child: i < rows.length
                        ? tile(rows[i++], wide: asymmetric && first % 4 != 0)
                        : const SizedBox(),
                  ),
                ],
              ),
      );
      result.add(gap);
    }
    return result;
  }

  void detail(RowData p) {
    final related = catalog.similar(p);
    final added = studio.contains(p['id']);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: round),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .88,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            art(p, 320),
            title(p['title']),
            Text(
              "${brandName(p)} • ${displayPrice(p)} • ${p['in_stock'] ? 'Stokta' : 'Tükendi'}",
            ),
            gap,
            Text(
              "${p['color']} • ${cuts[p['cut_type']] ?? p['category']}\n${p['fabric']} • ${p['gsm'] == null ? 'Gramaj belirtilmemiş' : "${p['gsm']} g/m²"}\nBedenler: ${p['sizes'].join(' · ')}",
            ),
            gap,
            title('Önerilen beden: ${size(p)}', 18),
            gap,
            FilledButton(
              onPressed: () async {
                try {
                  if (await launchUrl(
                    Uri.parse(
                      p['product_url'] ?? catalog.brand(p['brand'])['url'],
                    ),
                    mode: LaunchMode.externalApplication,
                  ))
                    return;
                } catch (_) {}
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Mağaza açılamadı.')),
                  );
                }
              },
              child: Text(
                p['product_url'] == null ? 'Mağazayı aç' : 'Mağazada Gör',
              ),
            ),
            OutlinedButton(
              onPressed: () {
                change(() {
                  if (added) {
                    studio.remove(p['id']);
                  } else {
                    studio.add(p['id']);
                  }
                });
                Navigator.pop(ctx);
              },
              child: Text(added ? 'Stüdyodan çıkar' : 'Stüdyoya ekle'),
            ),
            gap,
            title('Diğer markalarda benzerleri', 19),
            if (related.isEmpty) const Text('Stokta eşleşme yok.'),
            for (final q in related)
              ListTile(
                title: Text(brandName(q)),
                subtitle: Text(q['title']),
                trailing: Text(displayPrice(q)),
                onTap: () {
                  Navigator.pop(ctx);
                  detail(q);
                },
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> find() {
    final rows = catalog.products
        .where(
          (p) =>
              matches(p, brandName(p), query) &&
              (!stock || p['in_stock']) &&
              filters.entries.every(
                (e) => switch (e.key) {
                  'sizes' => (p['sizes'] as List).contains(e.value),
                  'min' => p['price'] >= e.value,
                  'max' => p['price'] <= e.value,
                  _ => p[e.key] == e.value,
                },
              ),
        )
        .toList();
    return [
      title('Birlikte ara', 30),
      gap,
      TextField(
        controller: search,
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
          hintText: 'Marka, ürün veya kesim',
          prefixIcon: const Icon(Icons.search),
          border: OutlineInputBorder(borderRadius: round),
        ),
      ),
      gap,
      flow(
        cuts.entries.map(
          (e) => choice(
            e.value,
            filters['cut_type'] == e.key,
            () => setState(() {
              if (filters['cut_type'] == e.key) {
                filters.remove('cut_type');
              } else {
                filters['cut_type'] = e.key;
              }
            }),
          ),
        ),
      ),
      gap,
      block(
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text(
            'Ayrıntılı filtreler (${filters.length + (stock ? 1 : 0)})',
          ),
          children: [
            for (final e in {
              'brand': 'Marka',
              'sizes': 'Beden',
              'color': 'Renk',
              'fabric': 'Kumaş',
              'gsm': 'Gramaj (g/m²)',
              'min': 'En düşük fiyat (₺)',
              'max': 'En yüksek fiyat (₺)',
            }.entries)
              DropdownButton<dynamic>(
                isExpanded: true,
                hint: Text(e.value),
                value: filters[e.key],
                items: [
                  DropdownMenuItem<dynamic>(
                    value: null,
                    child: Text('${e.value} • Tümü'),
                  ),
                  for (final value in options(e.key))
                    DropdownMenuItem<dynamic>(
                      value: value,
                      child: Text(
                        "${e.value} • ${e.key == 'brand' ? catalog.brand(value)['name'] : value}",
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() {
                  if (v == null) {
                    filters.remove(e.key);
                  } else {
                    filters[e.key] = v;
                  }
                }),
              ),
            SwitchListTile(
              title: const Text('Yalnızca stoktakiler'),
              value: stock,
              onChanged: (v) => setState(() => stock = v),
            ),
            TextButton(
              onPressed: () => setState(() {
                filters.clear();
                stock = false;
                query = '';
                search.clear();
              }),
              child: const Text('Tümünü temizle'),
            ),
          ],
        ),
      ),
      title('${rows.length} ürün', 18),
      gap,
      ...grid(rows),
    ];
  }

  List<dynamic> options(String key) {
    if (key == 'sizes')
      return catalog.products
          .expand((p) => p['sizes'] as List)
          .toSet()
          .toList();
    final field = ['min', 'max'].contains(key) ? 'price' : key;
    return catalog.products
        .map((p) => p[field])
        .where((v) => v != null)
        .toSet()
        .toList()
      ..sort();
  }

  Widget look(List<String> ids, {bool editable = false}) {
    final pieces = ids
        .map((id) => catalog.products.where((p) => p['id'] == id).firstOrNull)
        .whereType<RowData>()
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        flow(
          pieces.map(
            (p) => Chip(
              shape: const StadiumBorder(),
              avatar: CircleAvatar(
                backgroundColor: Color(colors[p['color']] ?? 0xff777777),
              ),
              label: Text(p['color']),
            ),
          ),
        ),
        for (final p in pieces)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SizedBox(width: 45, child: art(p, 55)),
            title: Text(p['title']),
            subtitle: Text("${brandName(p)} • ${displayPrice(p)}"),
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
        if (pieces.isNotEmpty)
          Text(
            "${pieces.any((p) => p['price_usd'] != null) ? 'Yaklaşık toplam' : 'Toplam'} ${pieces.fold<num>(0, (sum, p) => sum + p['price']).toStringAsFixed(2).replaceAll('.', ',')} ₺",
          ),
      ],
    );
  }

  List<Widget> outfits() => [
    title('Kombin stüdyosu', 28),
    gap,
    block(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (studio.isEmpty)
            const Text(
              'Ürün ayrıntısından parçalar ekle veya bir hazır kombini düzenle.',
            ),
          look(studio, editable: true),
          gap,
          flow([
            OutlinedButton(
              onPressed: () => navigate(2),
              child: const Text('Parça ekle'),
            ),
            FilledButton(
              onPressed: studio.isEmpty
                  ? null
                  : () => change(() {
                      saved.add(studio.toList());
                      studio.clear();
                    }),
              child: const Text('Kaydet'),
            ),
          ]),
        ],
      ),
    ),
    if (saved.isNotEmpty) title('Kombinlerim'),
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
    title('Hazır kombinler · ${catalog.outfits.length}'),
    const Text('Alternatifleri görmek için parçaya dokun.'),
    gap,
    for (final entry in catalog.outfits.asMap().entries)
      readyLook(entry.key, entry.value),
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
      return Expanded(
        child: GestureDetector(
          key: ValueKey('outfit-$index-$i'),
          onTap: () => setState(() {
            if (selected) {
              expandedParts.remove(index);
            } else {
              expandedParts[index] = i;
            }
          }),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  art(p, 192),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: selected ? coffee : Colors.white,
                      child: Icon(
                        selected ? Icons.expand_less : Icons.expand_more,
                        color: selected ? Colors.white : coffee,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                brandName(p),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Text(p['title'], maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(
                '${options[i].length - 1} alternatif',
                style: const TextStyle(
                  color: Color(0xff855c39),
                  fontWeight: FontWeight.bold,
                ),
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
              fontSize: 25,
              fontFamily: 'serif',
              color: coffee,
            ),
          ),
          gap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [piece(0), const SizedBox(width: 10), piece(1)],
          ),
          gap,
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
                    rail(264, [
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
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: coffee),
              icon: const Icon(Icons.add),
              label: const Text('Stüdyoya ekle'),
              onPressed: () {
                change(
                  () => studio.addAll(ids.where((id) => !studio.contains(id))),
                );
                scroll.jumpTo(0);
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> profile() => [
    title('Akıllı beden', 30),
    gap,
    block(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          ),
        ],
      ),
    ),
    title('Markalara göre öneriler', 21),
    gap,
    for (final b in catalog.brands)
      block(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title(b['name'], 18),
            gap,
            flow(
              catalog.products
                  .where(
                    (p) =>
                        p['brand'] == b['id'] &&
                        cuts.containsKey(p['cut_type']),
                  )
                  .map((p) => Text("${cuts[p['cut_type']]} · ${size(p)}  ")),
            ),
          ],
        ),
      ),
  ];
}
