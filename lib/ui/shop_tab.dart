import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../models.dart';
import '../state.dart';
import 'budget_screen.dart';
import 'common.dart';
import 'pantry_screen.dart';

class ShopTab extends StatelessWidget {
  final VoidCallback onPlan;
  const ShopTab({super.key, required this.onPlan});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, lang = app.lang;
    final open = [
      for (final s in app.shopping)
        if (!s.done) s,
    ];
    final done = [
      for (final s in app.shopping)
        if (s.done) s,
    ];
    final planned = app.plannedRecipes(dayOf(DateTime.now()), 7).isNotEmpty;
    final total = open.fold<double>(0, (a, s) => a + s.cost);
    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: PageList(
              padding: const EdgeInsets.fromLTRB(gap, 14, gap, 24),
              bar: TopBar(
                context.tr('Shopping', 'కొనాల్సినవి'),
                actions: [
                if (open.isNotEmpty)
                  IconButton(
                    tooltip: context.tr('Send list', 'జాబితా పంపు'),
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text: [
                          trIn(lang, 'Shopping list', 'కొనాల్సినవి'),
                          for (final s in open) '• ${s.label(lang)}: ${fmtQty(s.qty, s.unit, lang)}',
                        ].join('\n'),
                      ),
                    ),
                  ),
                ],
              ),
              children: [
                if (open.isNotEmpty)
                  Text(
                    context.tr('{0} to buy, about {1}', '{0} కొనాలి, సుమారు {1}', [open.length, rupees(total)]),
                    style: t.bodyLarge?.copyWith(color: c.soft),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => sheet(context, (_) => const AddItemsSheet(shopping: true)),
                  icon: const Icon(Icons.add),
                  label: Text(context.tr('Add items', 'చేర్చు')),
                ),
                if (app.shopping.isEmpty)
                  Empty(
                    icon: Icons.shopping_basket_outlined,
                    says: context.tr('This bag is so light, I could fly it home.', 'ఈ సంచి ఎంత తేలికో, గాల్లో ఎగరేసుకుని వచ్చేస్తా!'),
                    title: context.tr('Your list is empty', 'జాబితా ఖాళీగా ఉంది'),
                    body: planned
                        ? context.tr('Your week is planned. List only what you do not have at home.', 'మీ వారం ప్లాన్ సిద్ధంగా ఉంది. ఇంట్లో లేనివి మాత్రమే జాబితాలో వస్తాయి.')
                        : context.tr('Plan your week and the app lists only what you do not have at home.', 'వారం ప్లాన్ చేస్తే, ఇంట్లో లేనివి మాత్రమే ఇక్కడ వస్తాయి.'),
                    actions: [
                      if (planned)
                        FilledButton(
                          onPressed: () {
                            if (context.appRead.shopForPlan() == 0) {
                              toast(
                                context,
                                trIn(lang, 'You have everything at home', 'అన్నీ ఇంట్లోనే ఉన్నాయి'),
                              );
                            }
                          },
                          child: Text(context.tr('List what my plan needs', 'ప్లాన్‌కి కావాల్సినవి చేర్చు')),
                        )
                      else
                        FilledButton(
                          onPressed: onPlan,
                          child: Text(context.tr('Plan my week', 'వారం ప్లాన్ చేయి')),
                        ),
                    ],
                  ),
                for (final k in FoodCat.values)
                  if (open.any((s) => s.cat == k)) ...[
                    Heading(context.tr(catName(k, long: true).$1, catName(k, long: true).$2)),
                    _group(context, [
                      for (final s in open)
                        if (s.cat == k) s,
                    ]),
                  ],
                if (done.isNotEmpty) ...[Heading(context.tr('Bought', 'కొన్నవి')), _group(context, done)],
                if (app.shopping.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.delete_sweep_outlined),
                      style: TextButton.styleFrom(foregroundColor: c.chilli),
                      label: Text(context.tr('Clear list', 'జాబితా ఖాళీ చేయి')),
                      onPressed: () {
                        final undo = context.appRead.clearShopping();
                        toast(
                          context,
                          trIn(lang, 'The list is empty now', 'జాబితా ఖాళీ అయింది'),
                          action: trIn(lang, 'Undo', 'వెనక్కి'),
                          onAction: undo,
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (done.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(gap, 8, gap, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.kitchen_outlined),
                  label: Text(
                    context.tr('Put {0} in the pantry', '{0} వంటింట్లో పెట్టు', [done.length]),
                  ),
                  onPressed: () async {
                    final a = context.appRead;
                    double? paid;
                    if (a.profile.budget > 0) {
                      paid = await askNumber(
                        context,
                        title: a.tr('How much did you pay?', 'ఎంత ఖర్చయింది?'),
                        start: done.fold<double>(0, (x, s) => x + s.cost).roundToDouble(),
                        prefix: '₹ ',
                        note: a.tr(
                          'The amount shown is a guess from usual prices.',
                          'చూపించినది సాధారణ ధరల నుండి వేసిన అంచనా.',
                        ),
                      );
                      if (paid == null || !context.mounted) return;
                    }
                    final n = a.putAwayShopping(paid: paid);
                    toast(
                      context,
                      a.tr('{0} items added with use-by dates', '{0} సరుకులు చేర్చి గడువు తేదీలు పెట్టాం', [n]),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _remove(BuildContext context, ShopItem s) {
    final lang = context.appRead.lang, undo = context.appRead.removeFromShopping(s);
    toast(
      context,
      trIn(lang, '{0} removed', '{0} తీసేశాం', [s.label(lang)]),
      action: trIn(lang, 'Undo', 'వెనక్కి'),
      onAction: undo,
    );
  }

  Widget _group(BuildContext context, List<ShopItem> items) {
    final t = Theme.of(context).textTheme, c = context.c, lang = context.app.lang;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, s) in items.indexed) ...[
            if (i > 0) const Divider(),
            Dismissible(
              key: ValueKey(s.id),
              background: Container(color: c.chilliTint),
              onDismissed: (_) => _remove(context, s),
              child: InkWell(
                onTap: () => context.appRead.updateShopping(s.copyWith(done: !s.done)),
                onLongPress: () => sheet(context, (_) => _EditSheet(s)),
                child: Row(
                  children: [
                    Checkbox(
                      value: s.done,
                      onChanged: (v) => context.appRead.updateShopping(s.copyWith(done: v)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.label(lang),
                            style: t.titleSmall?.copyWith(
                              decoration: s.done ? TextDecoration.lineThrough : null,
                              color: s.done ? c.soft : c.ink,
                            ),
                          ),
                          if (s.low && !s.done)
                            Text(context.tr('Running low at home', 'ఇంట్లో తగ్గింది'), style: t.bodySmall),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => sheet(context, (_) => _EditSheet(s)),
                      child: Text(fmtQty(s.qty, s.unit, lang)),
                    ),
                    IconButton(
                      tooltip: context.tr('Remove {0}', '{0} తీసేయి', [s.label(lang)]),
                      icon: Icon(Icons.delete_outline, color: c.chilli),
                      onPressed: () => _remove(context, s),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EditSheet extends StatefulWidget {
  final ShopItem item;
  const _EditSheet(this.item);
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final qty = TextEditingController(
    text: plainQty(widget.item.qty),
  );
  late String unit = widget.item.unit;
  @override
  void dispose() {
    qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = double.tryParse(qty.text.replaceAll(',', '.'));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.item.label(context.app.lang), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: qty,
                  autofocus: true,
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
            onPressed: q == null || q <= 0
                ? null
                : () {
                    context.appRead.updateShopping(widget.item.copyWith(qty: q, unit: unit));
                    Navigator.pop(context);
                  },
            child: Text(context.tr('Save', 'సేవ్')),
          ),
          TextButton(
            onPressed: () {
              context.appRead.removeFromShopping(widget.item);
              Navigator.pop(context);
            },
            child: Text(context.tr('Remove from list', 'జాబితా నుండి తీసేయి')),
          ),
        ],
      ),
    );
  }
}
