import 'package:flutter_test/flutter_test.dart';
import 'package:mono_fashion/categories.dart';
import 'package:mono_fashion/catalog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final rows = <RowData>[
    {
      'brand': 1,
      'gender': 'Erkek',
      'price': 400,
      'color': 'Siyah',
      'sizes': ['S', 'M'],
      'cut_type': 'Baggy',
    },
    {
      'brand': 2,
      'gender': 'Unisex',
      'price': 100,
      'color': 'Beyaz',
      'sizes': ['M'],
      'cut_type': 'Regular',
    },
    {
      'brand': 1,
      'gender': 'Kadın',
      'price': 200,
      'color': 'Gri',
      'sizes': ['L'],
      'cut_type': 'Boxy',
    },
  ];
  test('Unisex iki bölümde de görünür ve tek başına seçilebilir', () {
    List<RowData> select(Set<String> values) =>
        filtered(rows, {'gender': values}, 0);
    expect(select({'Erkek'}), [rows[0], rows[1]]);
    expect(select({'Kadın'}), [rows[1], rows[2]]);
    expect(select({'Unisex'}), [rows[1]]);
    expect(select({'Kadın', 'Erkek'}), rows);
  });
  test('Grup içinde veya, gruplar arasında ve', () {
    final filters = <String, Set<dynamic>>{
      'gender': {'Unisex', 'Erkek'},
      'sizes': {'L', 'M'},
      'brand': {1, 2},
    };
    expect(filtered(rows, filters, 1), [rows[1], rows[0]]);
    expect(filtered(rows, filters, 2), [rows[0], rows[1]]);
    filters['color'] = {'Gri'};
    expect(filtered(rows, filters, 0), isEmpty);
    expect(filtered(rows, {}, 0), rows);
  });
  testWidgets('Sayı seçim ve temizleme ile değişir', (tester) async {
    final c = Catalog(
      [
        {'id': 1, 'name': 'Bir'},
        {'id': 2, 'name': 'İki'},
      ],
      rows,
      [],
    );
    Selection? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                result = await showFilters(ctx, c, rows, {});
              },
              child: const Text('Aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erkek'));
    await tester.pumpAndSettle();
    expect(find.text('Filtreleri Uygula (2 Ürün)'), findsOneWidget);
    await tester.tap(find.text('Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filtreleri Uygula (3 Ürün)'));
    await tester.pumpAndSettle();
    expect(result!['gender'], isEmpty);
  });
}
