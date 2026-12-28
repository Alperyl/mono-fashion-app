import 'package:material_ui/material_ui.dart';
import 'catalog.dart';
import 'shop.dart';

const allProducts = 'Tüm Ürünler';
const types = [
  'Tişört',
  'Pantolon',
  'Sweatshirt',
  'Kazak / Triko',
  'Gömlek',
  'Ceket / Mont',
  'Eşofman',
  'Şort',
  'Aksesuar',
];
const groups = {
  'gender': 'Cinsiyet',
  'brand': 'Marka',
  'color': 'Renk',
  'sizes': 'Beden',
  'cut_type': 'Kalıp',
};
typedef Selection = Map<String, Set<dynamic>>;

bool matchesGender(String product, String selected) =>
    selected == 'Tümü' ||
    product == selected ||
    (product == 'Unisex' && (selected == 'Erkek' || selected == 'Kadın'));

bool inRange(num price, RangeValues range) =>
    price >= range.start && price <= range.end;
String rangeLabel(RangeValues r) => '${r.start.round()} ₺ – ${r.end.round()} ₺';

List<RowData> filtered(List<RowData> rows, Selection filters, int order) {
  final result = rows
      .where(
        (p) => filters.entries.every(
          (e) =>
              e.value.isEmpty ||
              (e.key == 'gender'
                  ? e.value.any((g) => matchesGender(p['gender'], g))
                  : e.key == 'price'
                  ? inRange(p['price'], e.value.single)
                  : e.key == 'cut_type'
                  ? e.value.contains(fitOf(p))
                  : e.key == 'sizes'
                  ? (p['sizes'] as List).any(e.value.contains)
                  : e.value.contains(p[e.key])),
        ),
      )
      .toList();
  if (order != 0)
    result.sort(
      (a, b) => order == 1
          ? a['price'].compareTo(b['price'])
          : b['price'].compareTo(a['price']),
    );
  return result;
}

String label(Catalog c, String key, dynamic value) => switch (key) {
  'brand' => c.brand(value)['name'],
  'price' => rangeLabel(value),
  _ => value,
};

Future<Selection?> showFilters(
  BuildContext context,
  Catalog catalog,
  List<RowData> rows,
  Selection active,
) {
  final draft = <String, Set<dynamic>>{
    for (final key in [...groups.keys, 'price']) key: {...?active[key]},
  };
  const scale = ['XXS', 'XS', 'S', 'M', 'L', 'XL', 'XXL', 'XXXL', '4XL', '5XL'];
  int rank(dynamic value) {
    final index = scale.indexOf(value);
    return index < 0 ? 100 + (int.tryParse(value) ?? 999) : index;
  }

  final options = <String, List<dynamic>>{
    'gender': ['Erkek', 'Kadın', 'Unisex'],
    'brand': catalog.brands.map((b) => b['id']).toList(),
    'color': rows.map((p) => p['color']).toSet().toList(),
    'sizes': rows.expand((p) => p['sizes'] as List).toSet().toList()
      ..sort((a, b) => rank(a).compareTo(rank(b))),
    'cut_type': rows.map(fitOf).where((v) => v != '').toSet().toList(),
  };
  final prices = rows.map((p) => (p['price'] as num).toDouble()).toList()
    ..sort();
  final bounds = prices.isEmpty
      ? const RangeValues(0, 0)
      : RangeValues(prices.first.floorToDouble(), prices.last.ceilToDouble());
  RangeValues range() {
    final RangeValues saved = draft['price']!.firstOrNull ?? bounds;
    return RangeValues(
      saved.start.clamp(bounds.start, bounds.end).toDouble(),
      saved.end.clamp(bounds.start, bounds.end).toDouble(),
    );
  }

  return showModalBottomSheet<Selection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .94,
      child: StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: Column(
            children: [
              Padding(
                padding: gutter,
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filtrele',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kapat',
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(
                        Icons.close,
                        color: ctx.kolektColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    for (final e in groups.entries)
                      if (options[e.key]!.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            e.value,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final v in options[e.key]!)
                              FilterChip(
                                shape: const StadiumBorder(),
                                showCheckmark: false,
                                selectedColor: ctx.isGallery
                                    ? ctx.kolektColors.accent
                                    : ctx.kolektColors.surface,
                                backgroundColor: ctx.kolektColors.surface,
                                side: draft[e.key]!.contains(v)
                                    ? BorderSide(color: ctx.kolektColors.accent)
                                    : ctx.kolektColors.outline,
                                labelStyle: TextStyle(
                                  color: draft[e.key]!.contains(v)
                                      ? (ctx.isGallery
                                            ? ctx.kolektColors.onAccent
                                            : ctx.kolektColors.accent)
                                      : ctx.kolektColors.textPrimary,
                                ),
                                selected: draft[e.key]!.contains(v),
                                avatar: e.key == 'color'
                                    ? CircleAvatar(
                                        backgroundColor: Color(
                                          colors[v] ?? 0xff999999,
                                        ),
                                      )
                                    : null,
                                label: Text(label(catalog, e.key, v)),
                                onSelected: (on) => update(() {
                                  if (on) {
                                    draft[e.key]!.add(v);
                                  } else {
                                    draft[e.key]!.remove(v);
                                  }
                                }),
                              ),
                          ],
                        ),
                      ],
                    if (prices.isNotEmpty) ...[
                      gap,
                      const Text(
                        'Fiyat Aralığı',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      gap,
                      Text(rangeLabel(range())),
                      RangeSlider(
                        values: range(),
                        min: bounds.start,
                        max: bounds.end,
                        onChanged: (v) => update(() {
                          final next = RangeValues(
                            v.start.roundToDouble(),
                            v.end.roundToDouble(),
                          );
                          draft['price'] = next == bounds
                              ? <dynamic>{}
                              : <dynamic>{next};
                        }),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => update(() {
                        for (final set in draft.values) {
                          set.clear();
                        }
                      }),
                      child: const Text('Temizle'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, draft),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Filtreleri Uygula (${filtered(rows, draft, 0).length} Ürün)',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
