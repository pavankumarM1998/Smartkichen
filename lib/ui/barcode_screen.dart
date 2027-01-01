import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../services/products.dart';
import '../state.dart';
import 'common.dart';
import 'family_screen.dart';
import 'pantry_screen.dart';

/// Scans packet after packet. What a packet is gets remembered, so the second
/// time it needs no internet and no typing.
class BarcodeScreen extends StatefulWidget {
  /// Put the packets on the shopping list instead of in the pantry.
  final bool shopping;
  const BarcodeScreen({super.key, this.shopping = false});
  @override
  State<BarcodeScreen> createState() => _BarcodeScreenState();
}

class _BarcodeScreenState extends State<BarcodeScreen> {
  final camera = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE],
  );
  final added = <String>[];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    // Browsers without a scanner of their own get ours, kept beside the app.
    if (kIsWeb) MobileScannerPlatform.instance.setBarcodeLibraryScriptUrl('/zxing/reader.js');
  }

  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  Future<void> _found(String code) async {
    if (busy) return;
    setState(() => busy = true);
    HapticFeedback.mediumImpact();
    final app = context.appRead;
    var p = app.products[code];
    var note = '';
    if (p == null) {
      try {
        p = await lookUpBarcode(code);
        if (p == null) note = app.tr('This packet is not listed yet. Name it once and the app remembers.', 'ఈ ప్యాకెట్ జాబితాలో లేదు. ఒకసారి పేరు రాస్తే యాప్ గుర్తు పెట్టుకుంటుంది.');
      } catch (e) {
        debugPrint('Barcode: $e');
        note = app.tr('Could not look it up. Write the name yourself.', 'వివరాలు దొరకలేదు. పేరు మీరే రాయండి.');
      }
    }
    if (!mounted) return;
    final done = await sheet<Product>(context, (_) => ProductSheet(product: p, note: note));
    if (!mounted) return;
    if (done != null) {
      app.rememberProduct(code, done);
      final item = Parsed(done.ingId, done.name, done.qty, done.unit);
      widget.shopping ? app.addParsedToShopping([item]) : app.addToPantry([item]);
      added.add(ingredients[done.ingId]?.name(app.lang) ?? done.name);
    }
    setState(() => busy = false);
  }

  Future<void> _type() async {
    final code = await sheet<String>(context, (_) => const _CodeSheet());
    if (code != null && mounted) _found(code);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, c = context.c;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Scan a barcode', 'బార్‌కోడ్ స్కాన్'))),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(
                  controller: camera,
                  onDetect: (b) {
                    final code = b.barcodes.firstOrNull?.rawValue;
                    if (code != null) _found(code);
                  },
                  errorBuilder: (context, _) => Empty(
                    icon: Icons.no_photography_outlined,
                    title: context.tr('The camera is not available', 'కెమెరా అందుబాటులో లేదు'),
                    body: kIsWeb
                        ? context.tr('Allow the camera for this site in the browser, or type the number under the barcode.', 'బ్రౌజర్‌లో ఈ సైట్‌కు కెమెరా అనుమతి ఇవ్వండి, లేదా బార్‌కోడ్ కింది నంబర్ టైప్ చేయండి.')
                        : context.tr(
                      'Allow the camera for CookGenie in phone settings, or type the number under the barcode.',
                      'ఫోన్ సెట్టింగ్స్‌లో CookGenie కి కెమెరా అనుమతి ఇవ్వండి, లేదా బార్‌కోడ్ కింది నంబర్ టైప్ చేయండి.',
                    ),
                  ),
                ),
                if (busy) const CircularProgressIndicator(),
              ],
            ),
          ),
          BottomBar(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  added.isEmpty
                      ? context.tr('Hold the barcode in front of the camera', 'బార్‌కోడ్‌ను కెమెరా ముందు పెట్టండి')
                      : context.tr('Added: {0}', 'చేర్చాం: {0}', [added.join(', ')]),
                  style: t.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  kIsWeb
                      ? context.tr('The number is looked up on Open Food Facts, a free public list. The picture stays on this device.', 'నంబర్‌ను Open Food Facts అనే ఉచిత జాబితాలో వెతుకుతాం. ఫోటో ఈ పరికరంలోనే ఉంటుంది.')
                      : context.tr(
                    'The number is looked up on Open Food Facts, a free public list. The picture stays on this phone. The scanner is made by Google and sends it technical data, such as the phone model and errors.',
                    'నంబర్‌ను Open Food Facts అనే ఉచిత జాబితాలో వెతుకుతాం. ఫోటో ఈ ఫోన్‌లోనే ఉంటుంది. స్కానర్ Google తయారుచేసింది; ఫోన్ మోడల్, లోపాల వంటి సాంకేతిక వివరాలు Google కి వెళ్తాయి.',
                  ),
                  style: t.bodySmall?.copyWith(color: c.soft),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : _type,
                        child: Text(context.tr('Type the number', 'నంబర్ రాయండి')),
                      ),
                    ),
                    if (added.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(context.tr('Done', 'సరే')),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeSheet extends StatefulWidget {
  const _CodeSheet();
  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final text = TextEditingController();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('Number under the barcode', 'బార్‌కోడ్ కింది నంబర్'),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: text,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) => v.length < 8 ? null : Navigator.pop(context, v),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: text.text.length < 8 ? null : () => Navigator.pop(context, text.text),
          child: Text(context.tr('Look it up', 'వెతుకు')),
        ),
      ],
    ),
  );
}

/// Check or fill in what a packet is.
class ProductSheet extends StatefulWidget {
  final Product? product;
  final String note;
  const ProductSheet({super.key, this.product, this.note = ''});
  @override
  State<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<ProductSheet> {
  late final name = TextEditingController(text: widget.product?.name ?? '');
  late final qty = TextEditingController(text: plainQty(widget.product?.qty ?? 1));
  late String unit = widget.product?.unit ?? 'pc';
  late String? ingId = widget.product?.ingId;

  @override
  void dispose() {
    name.dispose();
    qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, lang = context.app.lang;
    final q = double.tryParse(qty.text.replaceAll(',', '.'));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('What is this packet?', 'ఈ ప్యాకెట్ ఏమిటి?'), style: t.headlineMedium),
          if (widget.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(widget.note, style: t.bodyMedium?.copyWith(color: context.c.soft)),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: name,
            autofocus: widget.product == null,
            onChanged: (v) => setState(() => ingId = findIngredient(v)),
            decoration: InputDecoration(labelText: context.tr('Name', 'పేరు')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: Icon(ingId == null ? Icons.search : Icons.check),
            label: Text(
              ingId == null
                  ? context.tr('Not linked to an ingredient', 'ఏ పదార్థమో చెప్పండి')
                  : context.tr('Used in recipes as {0}', 'వంటల్లో: {0}', [ingredients[ingId]!.name(lang)]),
            ),
            onPressed: () async {
              final i = await pickIngredient(context);
              if (i != null && mounted) setState(() => ingId = i.id);
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: qty,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.tr('Amount', 'ఎంత')),
                ),
              ),
              const SizedBox(width: 10),
              UnitMenu(value: unit, onChanged: (u) => setState(() => unit = u)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: name.text.trim().isEmpty || q == null || q <= 0
                ? null
                : () => Navigator.pop(context, Product(ingId, name.text.trim(), q, unit)),
            child: Text(context.tr('Add', 'చేర్చు')),
          ),
        ],
      ),
    );
  }
}
