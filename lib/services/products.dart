import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/ingredients.dart';
import '../logic/quick_add.dart';
import '../models.dart';

/// Looks a barcode up in Open Food Facts, a free public list of packets. Only
/// the number on the packet is sent. Returns null when it isn't listed.
Future<Product?> lookUpBarcode(String code, {http.Client? client}) async {
  if (!RegExp(r'^\d{8,14}$').hasMatch(code)) return null;
  final c = client ?? http.Client();
  try {
    final r = await c
        .get(
          Uri.https('world.openfoodfacts.org', '/api/v2/product/$code.json', {
            'fields': 'product_name,product_name_en,brands,quantity,categories_tags',
          }),
          headers: kIsWeb ? null : const {'User-Agent': 'CookGenie/1.1 (kitchen app)'},
        )
        .timeout(const Duration(seconds: 12));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
    return productFrom(jsonDecode(utf8.decode(r.bodyBytes)));
  } finally {
    if (client == null) c.close();
  }
}

/// The list is written by volunteers, so any field can be missing or odd.
Product? productFrom(dynamic j) {
  final p = j is Map ? j['product'] : null;
  if (p is! Map) return null;
  String text(String k) => p[k] is String ? (p[k] as String).trim() : '';
  final title = text('product_name_en').isNotEmpty ? text('product_name_en') : text('product_name');
  final brand = text('brands').split(',').first.trim();
  if (title.isEmpty && brand.isEmpty) return null;
  final name = brand.isEmpty || title.toLowerCase().contains(brand.toLowerCase())
      ? title
      : '$brand $title'.trim();
  final id = _plainFood(title, p['categories_tags']);
  final (qty, unit) = packSize(text('quantity')) ?? (1.0, id == null ? 'pc' : ingredients[id]!.unit);
  return Product(id, name.length > 60 ? name.substring(0, 60) : name, _sane(qty, unit, id), unit);
}

double _sane(double q, String unit, String? id) =>
    id != null && q == 1 && (unit == 'g' || unit == 'ml') ? usualQty(ingredients[id]!) : q;

/// Only a packet of the plain thing counts as an ingredient: "Toned milk" is
/// milk, "Milk chocolate biscuits" is not.
String? _plainFood(String title, dynamic tags) {
  const made = [
    'biscuit', 'cookie', 'chocolate', 'chips', 'flavour', 'flavor', 'drink', 'juice', 'snack', 'namkeen', 'cake', //
    'noodle', 'masala', 'mix', 'sauce', 'ketchup', 'pickle', 'soup', 'candy', 'ice cream', 'shake', 'spread',
    'cracker', 'wafer', 'papad', 'ready', 'instant', 'bar',
  ];
  final n = title.toLowerCase();
  final exact = findIngredient(n);
  if (exact == null) return null;
  final own = ingredients[exact]!.en.toLowerCase();
  if (made.any((w) => n.contains(w) && !own.contains(w))) return null;
  return exact;
}

/// "500 g", "1 kg", "1L", "2 x 250 g", "6 pcs" → amount and unit.
(double, String)? packSize(String s) {
  final m = RegExp(
    r'(?:(\d+)\s*[x×*]\s*)?(\d+(?:[.,]\d+)?)\s*(kg|g|gm|gms|gram|grams|ml|cl|l|ltr|litre|litres|liter|pcs?|pieces?|n)\b',
  ).firstMatch(s.toLowerCase());
  if (m == null) return null;
  final q = double.parse(m[2]!.replaceAll(',', '.')) * double.parse(m[1] ?? '1');
  if (q <= 0) return null;
  return switch (m[3]!) {
    'kg' => (q, 'kg'),
    'ml' => (q, 'ml'),
    'cl' => (q * 10, 'ml'),
    'l' || 'ltr' || 'litre' || 'litres' || 'liter' => (q, 'l'),
    'n' || 'pc' || 'pcs' || 'piece' || 'pieces' => (q, 'pc'),
    _ => (q, 'g'),
  };
}
