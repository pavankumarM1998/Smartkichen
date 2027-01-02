import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../logic/quick_add.dart';
import '../services/ai_service.dart';
import '../state.dart';
import 'ai_setup.dart';
import 'common.dart';

/// Photo → list of items → the person checks it → pantry.
Future<void> startScan(BuildContext context) async {
  if (!await ensureAi(context) || !context.mounted) return;
  final pick = await sheet<(bool, ImageSource)>(context, (c) {
    Widget row(IconData i, String t, bool bill, ImageSource s) => ListTile(
      leading: Icon(i, color: c.c.leaf),
      title: Text(t),
      onTap: () => Navigator.pop(c, (bill, s)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row(
            Icons.kitchen_outlined,
            c.tr('Photo of the fridge or shelf', 'ఫ్రిజ్ లేదా అల్మారా ఫోటో'),
            false,
            ImageSource.camera,
          ),
          row(
            Icons.receipt_long_outlined,
            c.tr('Photo of a grocery bill', 'సరుకుల బిల్లు ఫోటో'),
            true,
            ImageSource.camera,
          ),
          row(
            Icons.photo_library_outlined,
            c.tr('Fridge photo from gallery', 'గ్యాలరీ నుండి ఫ్రిజ్ ఫోటో'),
            false,
            ImageSource.gallery,
          ),
          row(
            Icons.image_outlined,
            c.tr('Bill photo from gallery', 'గ్యాలరీ నుండి బిల్లు ఫోటో'),
            true,
            ImageSource.gallery,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(
              c.tr('The photo is sent to the AI service to be read. It is not saved in the app.', 'ఫోటోను చదవడానికి AI సేవకు పంపుతాం. యాప్‌లో సేవ్ చేయము.'),
              style: Theme.of(c).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  });
  if (pick == null || !context.mounted) return;
  final Uint8List bytes;
  try {
    final f = await ImagePicker().pickImage(
      source: pick.$2,
      maxWidth: 1568,
      maxHeight: 1568,
      imageQuality: 82,
    );
    if (f == null) return;
    bytes = await f.readAsBytes();
  } catch (e) {
    debugPrint('Camera: $e');
    if (context.mounted) {
      toast(
        context,
        trIn(context.appRead.lang, 'Could not open the camera or photos', 'కెమెరా తెరవలేకపోయాం'),
      );
    }
    return;
  }
  if (!context.mounted) return;
  final app = context.appRead;
  final items = await withGenie(
    context,
    trIn(app.lang, 'Looking at your photo…', 'ఫోటో చూస్తున్నాం…'),
    () => app.ai.scanPhoto(profile: app.profile, bytes: bytes, bill: pick.$1),
  );
  if (items == null || !context.mounted) return;
  if (items.isEmpty) {
    toast(context, trIn(app.lang, 'No food found in that photo', 'ఫోటోలో ఆహార పదార్థాలు కనిపించలేదు'));
    return;
  }
  go(context, ScanReview(items));
}

class ScanReview extends StatefulWidget {
  final List<ScannedItem> items;
  const ScanReview(this.items, {super.key});
  @override
  State<ScanReview> createState() => _ScanReviewState();
}

class _ScanReviewState extends State<ScanReview> {
  late final keep = [for (final i in widget.items) i.sure];
  late final qty = [for (final i in widget.items) i.item.qty];

  double _step(int i) => switch (widget.items[i].item.unit) {
    'g' || 'ml' => 50,
    'kg' || 'l' => .5,
    _ => 1,
  };

  @override
  Widget build(BuildContext context) {
    final lang = context.app.lang, t = Theme.of(context).textTheme, c = context.c;
    final n = keep.where((k) => k).length;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Check the list', 'జాబితా సరిచూడండి'))),
      body: PageList(
        children: [
          Text(
            context.tr('Tick what is right and fix the amounts. Unclear items are left unticked.', 'సరైనవి టిక్ చేసి, కొలతలు సరిచేయండి. స్పష్టంగా లేనివి టిక్ చేయలేదు.'),
            style: t.bodyMedium?.copyWith(color: c.soft),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, s) in widget.items.indexed) ...[
                  if (i > 0) const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: const EdgeInsets.only(left: 4),
                          value: keep[i],
                          onChanged: (v) => setState(() => keep[i] = v!),
                          title: Text(s.item.ing?.name(lang) ?? s.item.name, style: t.titleSmall),
                          subtitle: Text(
                            s.sure
                                ? fmtQty(qty[i], s.item.unit, lang)
                                : '${fmtQty(qty[i], s.item.unit, lang)}  ·  ${context.tr('not sure', 'ఖచ్చితం కాదు')}',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr('Less', 'తగ్గించు'),
                        onPressed: qty[i] > _step(i) ? () => setState(() => qty[i] -= _step(i)) : null,
                        icon: const Icon(Icons.remove),
                      ),
                      IconButton(
                        tooltip: context.tr('More', 'పెంచు'),
                        onPressed: () => setState(() => qty[i] += _step(i)),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: FilledButton(
          onPressed: n == 0
              ? null
              : () {
                  final app = context.appRead;
                  app.addToPantry([
                    for (final (i, s) in widget.items.indexed)
                      if (keep[i]) Parsed(s.item.ingId, s.item.name, qty[i], s.item.unit),
                  ]);
                  final outer = Navigator.of(context).context;
                  Navigator.pop(context);
                  toast(outer, trIn(app.lang, '{0} items added to your pantry', '{0} సరుకులు చేర్చాం', [n]));
                },
          child: Text(context.tr('Add {0} to pantry', '{0} సరుకులు చేర్చు', [n])),
        ),
      ),
    );
  }
}
