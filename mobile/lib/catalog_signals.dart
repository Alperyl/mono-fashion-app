import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Compare successive catalog observations locally. The feed has no unit counts.
class CatalogSignals {
  final discounts = <String>{};
  final fewerSizes = <String>{};
  static const key = 'catalogSignals';

  void compare(
    SharedPreferences prefs,
    List<Map<String, dynamic>> products, {
    bool fresh = false,
  }) {
    evaluate(prefs.getString(key), products, fresh: fresh);
    persist(prefs);
  }

  String? _snapshot;

  void persist(SharedPreferences prefs) {
    final snapshot = _snapshot;
    if (snapshot != null) prefs.setString(key, snapshot);
    _snapshot = null;
  }

  // Pure computation so the catalog isolate can also process the previous prices.
  void evaluate(
    String? raw,
    List<Map<String, dynamic>> products, {
    required bool fresh,
  }) {
    Map<String, dynamic> prior = {};
    if (raw != null) {
      try {
        prior = jsonDecode(raw) as Map<String, dynamic>;
      } on FormatException {
        prior = {};
      }
    }
    final next = fresh || raw == null ? <String, List<num>>{} : null;
    for (final p in products) {
      final String id = p['id'];
      final num price = p['price'];
      final sizes = p['in_stock'] == true
          ? (p['sizes'] as List).where((s) => s != 'Belirtilmemiş').length
          : 0;
      final last = prior[id];
      if (last is List && last.length == 4) {
        final previousPrice = last[0] as num;
        final previousCount = last[1] as int;
        if ((fresh && price < previousPrice) ||
            ((!fresh || price == previousPrice) && last[2] == 1))
          discounts.add(id);
        if ((fresh && sizes < previousCount) ||
            ((!fresh || sizes == previousCount) && last[3] == 1))
          fewerSizes.add(id);
      }
      next?[id] = [
        price,
        sizes,
        discounts.contains(id) ? 1 : 0,
        fewerSizes.contains(id) ? 1 : 0,
      ];
    }
    if (next != null) _snapshot = jsonEncode(next);
  }
}
