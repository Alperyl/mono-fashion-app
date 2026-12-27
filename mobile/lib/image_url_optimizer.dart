/// Only resize recognized Shopify image routes; leave other CDNs untouched.
String optimizedImageUrl(String original, {int? columns, bool detail = false}) {
  final uri = Uri.tryParse(original);
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
    return original;
  }
  final shopify = uri.host == 'cdn.shopify.com' &&
      (uri.path.startsWith('/s/files/') || uri.path.startsWith('/cdn/shop/'));
  final storefront = uri.host.endsWith('.myshopify.com') &&
      uri.path.startsWith('/cdn/shop/');
  if (!shopify && !storefront) return original;
  final query = uri.queryParametersAll;
  if (query.keys.any((k) => const {
    'signature', 'sig', 'token', 'hmac', 'x-amz-signature',
  }.contains(k.toLowerCase()))) return original;

  final width = detail || columns == 1
      ? 1080
      : columns == 4 || columns == 8
          ? 320
          : 540;
  return uri.replace(queryParameters: {
    ...query,
    'width': [width.toString()],
  }).toString();
}
