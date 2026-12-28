import 'package:flutter_test/flutter_test.dart' hide matches;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mono_fashion/brand_rail.dart';
import 'package:mono_fashion/catalog.dart';
import 'package:mono_fashion/main.dart';
import 'package:mono_fashion/categories.dart';
import 'package:mono_fashion/shop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async {
    catalog = await Catalog.load();
  });
  test('Görsel çözünürlüğü ekran yoğunluğu ve kart genişliğine uyar', () {
    expect(decodeWidth(40, 3, large: false), 160);
    expect(decodeWidth(90, 2.5, large: false), 225);
    expect(decodeWidth(720, 2, large: false), 1080);
    expect(decodeWidth(170, 3, large: true), 600);
    expect(decodeWidth(350, 3, large: true), 1050);
    expect(decodeWidth(500, 4, large: true), 1440);
  });
  test('Arama dizini Türkçe sorgularda sonuçları ve sırayı korur', () {
    expect(normalize('İiIı'), 'iiii');
    expect(catalog.searchIndex.length, catalog.products.length);
    for (final term in ['TİŞÖRT', 'siyah', 'bol kesim', 'Flaw Wear']) {
      final expected = catalog.products.where(
        (p) => matches(p, catalog.brand(p['brand'])['name'], term),
      );
      expect(catalog.search(term), orderedEquals(expected));
    }
    expect(catalog.search('TİŞÖRT'), isNotEmpty);
    expect(catalog.search('TİŞÖRT'), catalog.search('tisort'));
  });
  test('Altı filtre grubunun 64 birleşimi ve iki fiyat yönü', () {
    final p = catalog.featured.firstWhere((r) => fitOf(r).isNotEmpty);
    final amount = (p['price'] as num).toDouble();
    final fields = ['gender', 'brand', 'color', 'sizes', 'cut_type', 'price'];
    final values = [
      p['gender'],
      p['brand'],
      p['color'],
      p['sizes'].first,
      fitOf(p),
      RangeValues(amount, amount),
    ];
    for (int mask = 0; mask < 64; mask++) {
      final selected = <String, Set<dynamic>>{
        for (int i = 0; i < 6; i++)
          if ((mask & (1 << i)) != 0) fields[i]: {values[i]},
      };
      final rows = filtered(catalog.products, selected, 1);
      expect(rows, contains(p));
      for (final q in rows) {
        if (mask & 1 != 0) expect(q['gender'], anyOf(p['gender'], 'Unisex'));
        if (mask & 2 != 0) expect(q['brand'], p['brand']);
        if (mask & 4 != 0) expect(q['color'], p['color']);
        if (mask & 8 != 0) expect(q['sizes'], contains(values[3]));
        if (mask & 16 != 0) expect(fitOf(q), values[4]);
        if (mask & 32 != 0) expect(q['price'], amount);
      }
      final prices = rows.map((r) => r['price']).toList();
      expect(prices, orderedEquals(prices.toList()..sort()));
      expect(
        filtered(catalog.products, selected, 2).map((r) => r['price']),
        orderedEquals(prices.reversed),
      );
    }
    expect(priceText({'price': 1234.5}), '1.234,50 ₺');
  });
  Future<void> open(WidgetTester tester, {bool enter = true}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: shopTheme,
        home: Home(initialCatalog: catalog),
      ),
    );
    await tester.pumpAndSettle();
    if (!enter) return;
    await tester.tap(find.text('ERKEK'));
    await tester.pumpAndSettle();
  }

  Future<void> dragList(WidgetTester t, double dy) async {
    await t.timedDragFrom(
      const Offset(190, 510),
      Offset(0, dy),
      const Duration(milliseconds: 600),
    );
    await t.pumpAndSettle();
  }

  testWidgets('Keşfet aramasız açılır, yalnızca dikey hareket başlığı gizler', (
    t,
  ) async {
    await open(t);
    final mark = find.byKey(const ValueKey('brand-all'));
    final start = t.getCenter(mark);
    for (final tab in tabs) {
      expect(find.text(tab), findsNothing);
      expect(t.getSize(find.byTooltip(tab)).height, 48);
    }
    expect(find.byType(TextField), findsNothing);
    final quick = find.text('Tümü').hitTestable();
    expect(quick, findsOneWidget);
    await t.dragFrom(const Offset(240, 510), const Offset(-110, 0));
    await t.pumpAndSettle();
    expect(quick, findsOneWidget);
    await dragList(t, -180);
    expect(quick, findsNothing);
    expect(t.getCenter(mark).dy, lessThan(start.dy));
    expect(find.text('KOLEKT').hitTestable(), findsNothing);
    await dragList(t, 30);
    expect(quick, findsNothing);
    await dragList(t, 80);
    expect(quick, findsOneWidget);
    expect(find.text('KOLEKT').hitTestable(), findsOneWidget);
    expect(t.getCenter(mark), start);
  });

  for (final category in [false, true]) {
    testWidgets('Üst bar animasyonu ürünü itmez (kategori=$category)', (
      t,
    ) async {
      await open(t);
      if (category) {
        await t.tap(find.byTooltip('Kategoriler'));
        await t.pumpAndSettle();
        await t.tap(find.text('Tüm Ürünler'));
        await t.pumpAndSettle();
      }
      final grid = find.byType(ProductGrid).first;
      final first = t.widget<ProductGrid>(grid).rows.first;
      final card = find.byKey(ValueKey(first['id'])).first;
      final title = find.text(category ? 'Filtreler' : 'KOLEKT').hitTestable();
      final gesture = await t.startGesture(const Offset(190, 510));
      await gesture.moveBy(const Offset(0, -40));
      await t.pump();
      for (final dy in [-140.0, 60.0]) {
        await gesture.moveBy(Offset(0, dy));
        await t.pump();
        final rect = t.getRect(card);
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(milliseconds: 80));
          expect(t.getRect(card), rect);
        }
        expect(title, dy < 0 ? findsNothing : findsOneWidget);
      }
      await gesture.up();
      await t.pumpAndSettle();
    });
  }

  testWidgets('Gizli başlıkta marka hedefi amblemlerin altında kalır', (
    t,
  ) async {
    await open(t);
    await dragList(t, -200);
    final railWidget = t.widget<BrandRail>(find.byType(BrandRail));
    final id = railWidget.brands[1]['id'];
    await t.tap(find.byKey(ValueKey('brand-$id')));
    await t.pumpAndSettle();
    final target = find.byKey(ValueKey('section-$id'));
    expect(target.hitTestable(), findsOneWidget);
    final rail = find.byKey(const ValueKey('brand-all'));
    expect(t.getCenter(target).dy - t.getCenter(rail).dy, closeTo(68, 1));
  });

  testWidgets('Kategori filtre çubuğu ve aktif etiketler geri gelir', (
    t,
  ) async {
    await open(t);
    await t.tap(find.byTooltip('Kategoriler'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tüm Ürünler'));
    await t.pumpAndSettle();
    final mark = find.byKey(const ValueKey('brand-all'));
    final start = t.getCenter(mark);
    final filters = find.text('Filtreler').hitTestable();
    final chip = find.byType(InputChip).hitTestable();
    expect(chip, findsOneWidget);
    await dragList(t, -200);
    expect(filters, findsNothing);
    expect(chip, findsNothing);
    expect(t.getCenter(mark), start);
    expect(find.byType(BackButton).hitTestable(), findsOneWidget);
    await dragList(t, 85);
    expect(filters, findsOneWidget);
    expect(chip, findsOneWidget);
    expect(t.getCenter(mark), start);
  });

  testWidgets(
    'Kadın ve erkek panelleri ayrılır, marka ve karma seçimleri çalışır',
    (t) async {
      await open(t, enter: false);
      final women = find.text('KADIN');
      final men = find.text('ERKEK');
      final top = t.getCenter(women).dy;
      final bottom = t.getCenter(men).dy;
      expect(top, lessThan(422));
      expect(bottom, greaterThan(422));
      await t.tap(women);
      await t.pump();
      await t.pump(const Duration(milliseconds: 270));
      expect(t.getCenter(women.first).dy, lessThan(top));
      expect(t.getCenter(men).dy, greaterThan(bottom));
      await t.pumpAndSettle();
      List<RowData> results() => t
          .widget<ProductGrid>(
            find.byType(ProductGrid).hitTestable(at: Alignment.topLeft).first,
          )
          .rows;
      expect(results(), isNotEmpty);
      expect(results().every((p) => p['gender'] != 'Erkek'), isTrue);
      final mixed = results();
      expect(mixed.every((p) => p['featured_kind'] != null), isTrue);
      final firstTop = t
          .getTopLeft(find.byKey(ValueKey("section-${mixed.first['brand']}")))
          .dy;
      await t.tap(find.byKey(const ValueKey('brand-9')));
      await t.pumpAndSettle();
      expect(
        results().every((p) => p['brand'] == 9 && p['gender'] != 'Erkek'),
        isTrue,
      );
      expect(
        t.getTopLeft(find.byKey(const ValueKey('section-9'))).dy,
        closeTo(firstTop, 1),
      );
      await t.tap(find.byKey(const ValueKey('brand-all')));
      await t.pumpAndSettle();
      expect(results(), mixed);
      await t.tap(find.byTooltip('Profil'));
      await t.pumpAndSettle();
      expect(t.getCenter(find.byType(BackButton)).dx, lessThan(70));
      expect(find.text('Markalara göre öneriler'), findsNothing);
      expect(find.byType(Slider), findsNWidgets(2));
    },
  );

  testWidgets('Marka şeridi sağdaki amblemlere kaydırılır', (t) async {
    await open(t);
    await t.fling(find.byType(PageView), const Offset(-260, 0), 900);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('brand-9')));
    await t.pumpAndSettle();
    final rows = t
        .widget<ProductGrid>(
          find.byType(ProductGrid).hitTestable(at: Alignment.topLeft).first,
        )
        .rows;
    expect(
      rows.every((p) => p['brand'] == 9 && p['gender'] != 'Kadın'),
      isTrue,
    );
  });

  testWidgets('Vitrin oku sadece markanın seçkisini açar ve geri döner', (
    t,
  ) async {
    await open(t);
    final arrow = find.byKey(const ValueKey('open-brand-3'));
    final start = t.getCenter(arrow);
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(find.text('Öne çıkanlar'), findsOneWidget);
    final rows = t.widget<ProductGrid>(find.byType(ProductGrid)).rows;
    expect(rows, isNotEmpty);
    expect(
      rows,
      catalog.featured
          .where((p) => p['brand'] == 3 && p['gender'] != 'Kadın')
          .toList(),
    );
    final item = find.byKey(ValueKey(rows.first['id']));
    await t.tap(item);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Favorilere ekle'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Geri'));
    await t.pumpAndSettle();
    expect(
      find.descendant(of: item, matching: find.byTooltip('Favorilerden çıkar')),
      findsOneWidget,
    );
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(t.getCenter(arrow), start);
  });

  testWidgets('Tümü vitrinleri ızgaraya geçer ve filtreler yoğunluğu korur', (
    t,
  ) async {
    await open(t);
    final button = find.byKey(const ValueKey('display-mode'));
    expect(
      t.widget<GridView>(find.byType(GridView).first).scrollDirection,
      Axis.horizontal,
    );
    ProductGrid grid() => t.widget<ProductGrid>(find.byType(ProductGrid));
    for (final columns in [4, 8, 1, 2]) {
      await t.tap(button);
      await t.pumpAndSettle();
      expect(grid().columns, columns);
      expect(
        grid().rows,
        orderedEquals(catalog.featured.where((p) => p['gender'] != 'Kadın')),
      );
      await t.tap(find.text('New Drop'));
      await t.pumpAndSettle();
      expect(grid().columns, columns);
      await t.tap(find.text('Tümü'));
      await t.pumpAndSettle();
      expect(grid().columns, columns);
    }
    await t.tap(find.byKey(const ValueKey('brand-all')));
    await t.pumpAndSettle();
    expect(
      t.widget<GridView>(find.byType(GridView).first).scrollDirection,
      Axis.horizontal,
    );
    expect(button.hitTestable(), findsOneWidget);
  });

  testWidgets('Keşfet ve marka sayfasında düzen sağdan değişir', (t) async {
    await open(t);
    final button = find.byKey(const ValueKey('display-mode'));
    expect(button.hitTestable(), findsOneWidget);
    await t.tap(find.text('New Drop'));
    await t.pumpAndSettle();
    expect(
      t
          .widget<ProductGrid>(find.byType(ProductGrid))
          .rows
          .every((p) => p['featured_kind'] == 'New Drop'),
      isTrue,
    );
    expect(t.getCenter(button).dx, greaterThan(325));
    expect(
      t.getCenter(button).dy,
      closeTo(t.getCenter(find.text('New Drop')).dy, 3),
    );
    Future<void> change(int count, Axis axis) async {
      await t.tap(button);
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      final slide = t.widget<FractionalTranslation>(
        find
            .ancestor(
              of: find.byType(ProductGrid).first,
              matching: find.byType(FractionalTranslation),
            )
            .first,
      );
      expect(slide.translation.dx, greaterThan(0));
      await t.pumpAndSettle();
      final view = t.widget<GridView>(find.byType(GridView).first);
      expect(view.scrollDirection, axis);
      expect(
        (view.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        count,
      );
    }

    for (final n in [4, 8, 1, 2]) {
      await change(n, Axis.vertical);
      if (n == 4 || n == 8) {
        final favorite = find.byTooltip('Favorilere ekle').first;
        expect(t.getSize(favorite).width, lessThanOrEqualTo(n == 8 ? 24 : 40));
        await t.tap(favorite);
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Favorilerden çıkar').first);
        await t.pumpAndSettle();
      }
    }
    await t.tap(find.byKey(const ValueKey('brand-all')));
    await t.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('open-brand-3')));
    await t.pumpAndSettle();
    for (final n in [4, 8, 1, 2]) {
      await change(n, Axis.vertical);
    }
    await t.tap(find.text('Pantolon'));
    await t.pumpAndSettle();
    final items = t.widget<ProductGrid>(find.byType(ProductGrid)).rows;
    expect(
      items.every((p) => p['category'] == 'Pantolon' && p['brand'] == 3),
      isTrue,
    );
  });
  testWidgets('Vitrin üç sıra halinde yatay kayar', (t) async {
    await open(t);
    final grid = find.byType(GridView).first;
    final view = t.widget<GridView>(grid);
    expect(view.scrollDirection, Axis.horizontal);
    expect(
      (view.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      3,
    );
    final rows = t
        .widget<ProductGrid>(
          find.byType(ProductGrid).hitTestable(at: Alignment.topLeft).first,
        )
        .rows;
    final item = find.byKey(ValueKey(rows[3]['id']));
    final before = t.getTopLeft(item).dx;
    await t.drag(find.byKey(ValueKey(rows.first['id'])), const Offset(-130, 0));
    await t.pumpAndSettle();
    expect(t.getTopLeft(item).dx, lessThan(before));
  });

  testWidgets('Benzer üründen önceki ürünün aynı konumuna dönülür', (t) async {
    SharedPreferences.setMockInitialValues({});
    final first = catalog.featured.firstWhere((p) => p['gender'] != 'Kadın');
    final second = <String, dynamic>{
      ...first,
      'id': 'related',
      'title': 'Alternatif',
      'brand': first['brand'] == 3 ? 4 : 3,
      'featured_source': null,
    };
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final sample = Catalog(catalog.brands, [first, second], []);
    await t.pumpWidget(MaterialApp(home: Home(initialCatalog: sample)));
    await t.pumpAndSettle();
    await t.tap(find.text('ERKEK'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(ValueKey(first['id'])));
    await t.pumpAndSettle();
    final link = find.byKey(const ValueKey('similar-related'));
    await t.scrollUntilVisible(
      link,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    final position = t.getTopLeft(link);
    await t.tap(link);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-related')), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(t.getTopLeft(link), position);
    await t.tap(find.byTooltip('Geri'));
    await t.pumpAndSettle();
    expect(find.byType(ProductGrid), findsOneWidget);
  });

  testWidgets('Keşfet, arama, ürün detayı ve kalıcı favoriler', (t) async {
    await open(t);
    await t.tap(find.byTooltip('Kategoriler'));
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    expect(find.text('Popüler aramalar'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'bag');
    await t.pump(const Duration(milliseconds: 120));
    await t.enterText(find.byType(TextField), 'baggy');
    await t.pump(const Duration(milliseconds: 174));
    expect(find.text('Sırala'), findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    await t.pumpAndSettle();
    expect(
      t.widget<ProductGrid>(find.byType(ProductGrid).first).rows,
      isNotEmpty,
    );
    expect(find.text('Sırala'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Keşfet'));
    await t.pumpAndSettle();
    final p = t
        .widget<ProductGrid>(
          find.byType(ProductGrid).hitTestable(at: Alignment.topLeft).first,
        )
        .rows
        .first;
    await t.tap(find.byKey(ValueKey(p['id'])));
    await t.pumpAndSettle();
    expect(find.text('MAĞAZADA GÖR'), findsOneWidget);
    expect(t.getCenter(find.byTooltip('Geri')).dx, lessThan(70));
    expect(t.getCenter(find.byTooltip('Favorilere ekle')).dx, greaterThan(320));
    await t.tap(find.byTooltip('Favorilere ekle'));
    await t.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getStringList('favorites'),
      contains(p['id']),
    );
    await t.tap(find.byTooltip('Geri'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Favoriler'));
    await t.pumpAndSettle();
    expect(find.text(p['title']), findsOneWidget);
    await t.tap(find.byTooltip('Favorilerden çıkar'));
    await t.pumpAndSettle();
    await t.tap(find.text("Keşfet'e Git"));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('KOLEKT'), findsOneWidget);
  });
  testWidgets('Kategori, aktif etiket ve sıralama', (t) async {
    await open(t);
    await t.tap(find.byTooltip('Kategoriler'));
    await t.pumpAndSettle();
    for (final name in ['Erkek', 'Tüm Ürünler', 'Sırala', 'Artan Fiyat']) {
      await t.tap(find.text(name));
      await t.pumpAndSettle();
    }
    final rows = t.widget<ProductGrid>(find.byType(ProductGrid).first).rows;
    expect(t.getCenter(find.byType(BackButton)).dx, lessThan(70));
    expect(rows.any((p) => p['gender'] == 'Kadın'), isFalse);
    expect(rows.any((p) => p['gender'] == 'Unisex'), isTrue);
    expect(rows.first['price'], lessThanOrEqualTo(rows.last['price']));
    await t.tap(find.byKey(const ValueKey('brand-3')));
    await t.pumpAndSettle();
    final narrowed = t.widget<ProductGrid>(find.byType(ProductGrid)).rows;
    expect(narrowed, isNotEmpty);
    expect(
      narrowed.every((p) => p['brand'] == 3 && p['gender'] != 'Kadın'),
      isTrue,
    );
    await t.tap(find.byKey(const ValueKey('brand-all')));
    await t.pumpAndSettle();
    expect(t.widget<ProductGrid>(find.byType(ProductGrid)).rows, rows);
    await t.tap(find.byIcon(Icons.close));
    await t.pumpAndSettle();
    expect(
      t.widget<ProductGrid>(find.byType(ProductGrid).first).rows.length,
      catalog.products.length,
    );
    await t.tap(find.text('Filtreler'));
    await t.pumpAndSettle();
    await t.tap(find.text('Erkek'));
    await t.pumpAndSettle();
    await t.tap(find.text('Filtreleri Uygula (${rows.length} Ürün)'));
    await t.pumpAndSettle();
    expect(find.byType(InputChip), findsOneWidget);
  });

  testWidgets('Cinsiyet değişince açık kategori eski filtreyle kalmaz', (
    t,
  ) async {
    await open(t);
    Future<void> tap(Finder target) async {
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(find.byTooltip('Kategoriler'));
    await tap(find.text('Tüm Ürünler'));
    await tap(find.byTooltip('Keşfet'));
    await tap(find.byTooltip('Kategori değiştir'));
    await tap(find.text('Kadın'));
    await tap(find.byTooltip('Kategoriler'));
    await tap(find.text('Tüm Ürünler'));
    final rows = t.widget<ProductGrid>(find.byType(ProductGrid)).rows;
    expect(rows, isNotEmpty);
    expect(rows.every((p) => p['gender'] != 'Erkek'), isTrue);
  });

  testWidgets('Tercih sonraki açılışta ve menüden değiştirilince korunur', (
    t,
  ) async {
    await open(t);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('defaultGender'), 'Erkek');
    await t.tap(find.byTooltip('Kategori değiştir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kadın'));
    await t.pumpAndSettle();
    expect(prefs.getString('defaultGender'), 'Kadın');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(
      MaterialApp(
        theme: shopTheme,
        home: Home(initialCatalog: catalog),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('KADIN'), findsNothing);
    expect(find.text('Kadın'), findsOneWidget);
    expect(find.text('KOLEKT'), findsOneWidget);
  });
  testWidgets('Dört sekmede kategori konumu ve görünümü korunur', (t) async {
    await open(t);
    expect(tabs, ['Keşfet', 'Kategoriler', 'Kombin', 'Favoriler']);
    Future<void> tab(String label) async {
      await t.tap(find.byTooltip(label));
      await t.pumpAndSettle();
    }

    await tab('Kategoriler');
    await t.tap(find.text('Kalıplar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Baggy'));
    await t.pumpAndSettle();
    final grid = find.byType(ProductGrid);
    expect(
      t.widget<ProductGrid>(grid).rows.every((p) => fitOf(p) == 'Baggy'),
      isTrue,
    );
    await t.tap(find.byKey(const ValueKey('display-mode')));
    await t.pumpAndSettle();
    await dragList(t, -240);
    final scroll = find
        .descendant(of: grid, matching: find.byType(Scrollable))
        .first;
    final offset = t.state<ScrollableState>(scroll).position.pixels;
    expect(offset, greaterThan(0));
    await tab('Kombin');
    await tab('Favoriler');
    await tab('Keşfet');
    await tab('Kategoriler');
    expect(t.widget<ProductGrid>(grid).columns, 4);
    expect(t.state<ScrollableState>(scroll).position.pixels, offset);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.text('Markalar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Flaw Wear'));
    await t.pumpAndSettle();
    final rows = t.widget<ProductGrid>(grid).rows;
    expect(
      rows,
      catalog.products
          .where((p) => p['brand'] == 3 && p['gender'] != 'Kadın')
          .toList(),
    );
  });
  testWidgets('Arama tüm kataloğu tarar ve geçmiş silinebilir', (t) async {
    await open(t);
    await t.tap(find.byTooltip('Kategoriler'));
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    await t.tap(find.text('Pantolon'));
    await t.pumpAndSettle();
    final rows = t.widget<ProductGrid>(find.byType(ProductGrid)).rows;
    expect(rows.any((p) => p['featured_kind'] == null), isTrue);
    expect(
      rows,
      catalog.products
          .where(
            (p) => matches(p, catalog.brand(p['brand'])['name'], 'Pantolon'),
          )
          .toList(),
    );
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Aramayı sil'));
    await t.pumpAndSettle();
    expect(find.text('Son aramalar'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getStringList('recentSearches'),
      isEmpty,
    );
  });
}
