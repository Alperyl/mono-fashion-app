import 'package:material_ui/material_ui.dart';
import 'catalog.dart';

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

List<RowData> filtered(List<RowData> rows, Selection filters, int order) {
  final result = rows
      .where(
        (p) => filters.entries.every(
          (e) =>
              e.value.isEmpty ||
              (e.key == 'sizes'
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
  'cut_type' => cuts[value] ?? value,
  _ => value,
};

Future<Selection?> showFilters(
  BuildContext context,
  Catalog catalog,
  List<RowData> rows,
  Selection active,
) {
  final draft = <String, Set<dynamic>>{
    for (final key in groups.keys) key: {...?active[key]},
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
    'cut_type': rows
        .map((p) => p['cut_type'])
        .where((v) => v != '')
        .toSet()
        .toList(),
  };
  return showModalBottomSheet<Selection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .88,
      child: StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: Column(
            children: [
              const Text(
                'Filtreler',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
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
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => update(() {
                        for (final set in draft.values) {
                          set.clear();
                        }
                      }),
                      child: const Text('Temizle'),
                    ),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, draft),
                        child: Text(
                          'Uygula (${filtered(rows, draft, 0).length} ürün göster)',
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
