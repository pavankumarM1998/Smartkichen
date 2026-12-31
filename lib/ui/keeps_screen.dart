import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'family_screen.dart';
import 'pantry_screen.dart';

/// Things that should never run out. Below the minimum they go on the list.
class KeepsScreen extends StatelessWidget {
  const KeepsScreen({super.key});

  /// A sensible first minimum for a family of four.
  static const suggested = [
    Keep('rice', 2, 'kg'), Keep('oil', 1, 'l'), Keep('toor', 500, 'g'), Keep('atta', 1, 'kg'), //
    Keep('salt', 500, 'g'), Keep('sugar', 500, 'g'), Keep('milk', 500, 'ml'), Keep('onion', 500, 'g'),
    Keep('urad', 500, 'g'), Keep('moong', 250, 'g'), Keep('tea', 100, 'g'), Keep('egg', 4, 'pc'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, lang = app.lang;
    final st = stock(app.pantry);
    final low = {for (final k in runningLow(app.keeps, app.pantry)) k.ingId};
    final more = [
      for (final k in suggested)
        if (app.keepOf(k.ingId) == null && !dietBlocks(ingredients[k.ingId], app.profile)) k,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Always at home', 'ఎప్పుడూ ఉండాల్సినవి'))),
      body: PageList(
        children: [
          Text(
            context.tr(
              'Set the least you want to have. When something falls below it, it goes on your shopping list by itself.',
              'కనీసం ఎంత ఉండాలో పెట్టండి. అంతకన్నా తగ్గితే దానంతటదే కొనాల్సిన జాబితాలో చేరుతుంది.',
            ),
            style: t.bodyLarge?.copyWith(color: c.soft),
          ),
          const SizedBox(height: 14),
          if (app.keeps.isNotEmpty)
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, k) in app.keeps.indexed) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      title: Text(ingredients[k.ingId]!.name(lang), style: t.titleSmall),
                      subtitle: Text(
                        low.contains(k.ingId)
                            ? context.tr('Low: {0} at home', 'తక్కువ: ఇంట్లో {0}', [
                                fmtQty(fromGrams(st[k.ingId] ?? 0, k.unit, ingredients[k.ingId]), k.unit, lang),
                              ])
                            : context.tr('{0} at home', 'ఇంట్లో {0}', [
                                fmtQty(fromGrams(st[k.ingId] ?? 0, k.unit, ingredients[k.ingId]), k.unit, lang),
                              ]),
                        style: t.bodySmall?.copyWith(color: low.contains(k.ingId) ? c.chilli : c.soft),
                      ),
                      trailing: Text(
                        context.tr('Keep {0}', 'కనీసం {0}', [fmtQty(k.qty, k.unit, lang)]),
                        style: t.titleSmall,
                      ),
                      onTap: () => editKeep(context, k),
                    ),
                  ],
                ],
              ),
            ),
          if (more.isNotEmpty) ...[
            Heading(context.tr('Tap to add', 'చేర్చడానికి నొక్కండి')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final k in more)
                  ActionChip(
                    label: Text('${ingredients[k.ingId]!.name(lang)}  ${fmtQty(k.qty, k.unit, lang)}'),
                    onPressed: () => context.appRead.setKeep(k),
                  ),
                ActionChip(
                  avatar: Icon(Icons.search, size: 18, color: c.leaf),
                  label: Text(context.tr('Something else', 'వేరేది')),
                  onPressed: () async {
                    final i = await pickIngredient(context);
                    if (i == null || !context.mounted) return;
                    editKeep(context, Keep(i.id, i.unit == 'pc' ? 2 : 250, i.unit));
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> editKeep(BuildContext context, Keep k) => sheet(context, (_) => _KeepSheet(k));

class _KeepSheet extends StatefulWidget {
  final Keep keep;
  const _KeepSheet(this.keep);
  @override
  State<_KeepSheet> createState() => _KeepSheetState();
}

class _KeepSheetState extends State<_KeepSheet> {
  late final qty = TextEditingController(text: plainQty(widget.keep.qty));
  late String unit = widget.keep.unit;
  @override
  void dispose() {
    qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, q = double.tryParse(qty.text.replaceAll(',', '.'));
    final ing = ingredients[widget.keep.ingId]!;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(ing.name(app.lang), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: qty,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.tr('Never less than', 'కనీసం ఉండాల్సింది')),
                ),
              ),
              const SizedBox(width: 10),
              UnitMenu(value: unit, onChanged: (u) => setState(() => unit = u)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: q == null || q <= 0
                ? null
                : () {
                    context.appRead.setKeep(Keep(widget.keep.ingId, q, unit));
                    Navigator.pop(context);
                  },
            child: Text(context.tr('Save', 'సేవ్')),
          ),
          if (app.keepOf(widget.keep.ingId) != null)
            TextButton(
              onPressed: () {
                context.appRead.setKeep(Keep(widget.keep.ingId, 0, unit));
                Navigator.pop(context);
              },
              child: Text(context.tr('Stop watching this', 'ఇది వద్దు')),
            ),
        ],
      ),
    );
  }
}
