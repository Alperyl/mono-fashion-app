import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mono_fashion/image_url_optimizer.dart';
import 'package:mono_fashion/shop.dart';

void main() {
  const original = 'https://cdn.shopify.com/s/files/1/photo.jpg?v=12';
  test('Shopify width follows layout and keeps query values', () {
    for (final mode in {1: 1080, 2: 540, 4: 320, 8: 320}.entries) {
      final uri = Uri.parse(optimizedImageUrl(
        '$original&width=111&width=222#image',
        columns: mode.key,
      ));
      expect(uri.queryParametersAll['width'], ['${mode.value}']);
      expect(uri.queryParameters['v'], '12');
      expect(uri.fragment, 'image');
    }
    expect(optimizedImageUrl(original), '$original&width=540');
    expect(optimizedImageUrl(original, detail: true), '$original&width=1080');
    const shop = 'https://store.myshopify.com/cdn/shop/files/p.webp';
    expect(optimizedImageUrl(shop), '$shop?width=540');
  });

  test('Unknown, signed and non-Shopify images are unchanged', () {
    for (final url in [
      'https://cdn.myikas.com/image_1080.webp',
      'https://static.ticimax.cloud/uploads/a.jpg',
      'https://voidtr.com/images/image_1080.webp',
      'https://cdn.aksesuarix.com/image.webp?width=10',
      'https://cdn.shopify.com.other.org/s/files/file.jpg',
      'https://other.org/cdn/shop/files/file.jpg',
      '$original&signature=protected',
      'not a URL',
    ]) {
      expect(optimizedImageUrl(url, columns: 8), url);
    }
  });

  testWidgets('Image failure retries the original once then uses the placeholder',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Center(child: portrait({'image_url': original}, columns: 8)),
    ));
    final finder = find.byType(Image).first;
    final context = tester.element(finder);
    final resized = tester.widget<Image>(finder);
    String url(Image image) =>
        ((image.image as ResizeImage).imageProvider as NetworkImage).url;
    expect(url(resized), '$original&width=320');
    final retry = resized.errorBuilder!(context, Exception('404'), null) as Image;
    expect(url(retry), original);
    expect(retry.errorBuilder!(context, Exception('404'), null), isA<Center>());
    await tester.pumpAndSettle();
  });
}
