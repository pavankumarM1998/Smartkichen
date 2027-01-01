import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../logic/kitchen.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../state.dart';
import 'barcode_screen.dart';
import 'common.dart';
import 'keeps_screen.dart';
import 'mic.dart';
import 'scan_screen.dart';

class PantryScreen extends StatefulWidget {
  final FoodCat? cat;
  const PantryScreen({super.key, this.cat});
  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  late FoodCat? cat = widget.cat;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final items = [
      for (final p in app.pantry)
        if (cat == null || p.cat == cat) p,
    ]..sort((a, b) => (a.expiry ?? DateTime(9999)).compareTo(b.expiry ?? DateTime(9999)));
    final soon = [
      for (final p in items)
        if ((p.daysLeft() ?? 99) <= 3) p,
    ];
    final rest = [
      for (final p in items)
        if ((p.daysLeft() ?? 99) > 3) p,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Pantry', 'వంటింటి సరుకులు'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => sheet(context, (_) => const AddItemsSheet()),
        icon: const Icon(Icons.add),
        label: Text(context.tr('Add items', 'సరుకులు చేర్చు')),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: Sideways(child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: gap) + context.sides(),
              children: [
                for (final x in [null, ...FoodCat.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        x == null
                            ? context.tr('All', 'అన్నీ')
                            : context.tr(catName(x, long: true).$1, catName(x, long: true).$2),
                      ),
                      selected: cat == x,
                      onSelected: (_) => setState(() => cat = x),
                    ),
                  ),
              ],
            )),
          ),
          Expanded(
            child: PageList(
              padding: const EdgeInsets.fromLTRB(gap, 4, gap, 110),
              children: [
                if (items.isEmpty)
                  Empty(
                    icon: Icons.kitchen_outlined,
                    says: context.tr('I looked behind the rice drum too. Nothing!', 'బియ్యం డబ్బా వెనక కూడా చూశా. ఏమీ లేదు!'),
                    title: context.tr('Nothing here yet', 'ఇంకా ఏమీ లేవు'),
                    body: context.tr('Add what you have at home. The app works out what you can cook and reminds you before food goes bad.', 'ఇంట్లో ఉన్నవి చేర్చండి. ఏం వండవచ్చో చెప్పి, పాడయ్యే ముందు గుర్తు చేస్తుంది.'),
                  ),
                if (soon.isNotEmpty) ...[
                  Heading(context.tr('Use these first', 'ఇవి ముందు వాడండి')),
                  _group(soon),
                ],
                if (rest.isNotEmpty) ...[
                  if (soon.isNotEmpty)
                    Heading(context.tr('Everything else', 'మిగతావి'))
                  else
                    const SizedBox(height: 8),
                  _group(rest),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<PantryItem> items) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, p) in items.indexed) ...[if (i > 0) const Divider(), PantryRow(p)],
      ],
    ),
  );
}

class PantryRow extends StatelessWidget {
  final PantryItem item;
  const PantryRow(this.item, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme, lang = context.app.lang;
    final d = item.daysLeft();
    return InkWell(
      onTap: () => sheet(context, (_) => ItemSheet(item)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: catColor(item.cat),
                shape: BoxShape.circle,
                border: Border.all(color: c.line),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.label(lang), style: t.titleSmall),
                  if (d != null)
                    Text(
                      daysText(context, d),
                      style: t.bodySmall?.copyWith(color: d <= 3 ? c.chilli : c.soft),
                    ),
                ],
              ),
            ),
            Text(fmtQty(item.qty, item.unit, lang), style: t.titleSmall),
            Icon(Icons.chevron_right, color: c.soft),
          ],
        ),
      ),
    );
  }
}

/// Change the amount or the date, or say what happened to the food.
class ItemSheet extends StatefulWidget {
  final PantryItem item;
  const ItemSheet(this.item, {super.key});
  @override
  State<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<ItemSheet> {
  late final qty = TextEditingController(
    text: plainQty(widget.item.qty),
  );
  late String unit = widget.item.unit;
  late DateTime? expiry = widget.item.expiry;

  @override
  void dispose() {
    qty.dispose();
    super.dispose();
  }

  void _gone(LogKind? why, String said) {
    final app = context.appRead;
    final undo = app.removeFromPantry(widget.item, why: why);
    final outer = Navigator.of(context).context;
    Navigator.pop(context);
    toast(outer, said, action: trIn(app.lang, 'Undo', 'వెనక్కి'), onAction: undo);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final name = widget.item.label(app.lang), keep = app.keepOf(widget.item.ingId);
    final q = double.tryParse(qty.text.replaceAll(',', '.'));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: t.headlineMedium),
          const SizedBox(height: 16),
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
          const SizedBox(height: 14),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_outlined),
            label: Text(
              expiry == null
                  ? context.tr('Set a use-by date', 'గడువు తేదీ పెట్టండి')
                  : '${MaterialLocalizations.of(context).formatMediumDate(expiry!)}  ·  ${daysText(context, daysBetween(DateTime.now(), expiry!))}',
            ),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: expiry ?? DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 60)),
                lastDate: DateTime.now().add(const Duration(days: 1500)),
              );
              if (d != null) setState(() => expiry = d);
            },
          ),
          if (widget.item.ing != null && !widget.item.leftover)
            TextButton.icon(
              icon: const Icon(Icons.notifications_active_outlined, size: 20),
              label: Text(
                keep == null
                    ? context.tr('Tell me when this runs low', 'తగ్గినప్పుడు చెప్పు')
                    : context.tr('Always keep {0} at home', 'ఎప్పుడూ కనీసం {0} ఉండాలి', [
                        fmtQty(keep.qty, keep.unit, app.lang),
                      ]),
              ),
              onPressed: () {
                final i = widget.item.ing!;
                editKeep(context, keep ?? Keep(i.id, i.unit == 'pc' ? 2 : 250, i.unit));
              },
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: q == null || q <= 0
                ? null
                : () {
                    context.appRead.updatePantry(widget.item.copyWith(qty: q, unit: unit, expiry: expiry));
                    Navigator.pop(context);
                  },
            child: Text(context.tr('Save', 'సేవ్')),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _gone(
                    (widget.item.daysLeft() ?? 99) <= 2 ? LogKind.used : null,
                    trIn(app.lang, '{0} used up', '{0} అయిపోయింది', [name]),
                  ),
                  child: Text(context.tr('Used up', 'అయిపోయింది')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: c.chilli),
                  onPressed: () => _gone(
                    LogKind.wasted,
                    trIn(app.lang, '{0} marked as thrown away', '{0} పారేసినట్లు రాశాం', [name]),
                  ),
                  child: Text(context.tr('Thrown away', 'పారేశాం')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class UnitMenu extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const UnitMenu({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: context.c.raised,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.c.line),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        borderRadius: BorderRadius.circular(14),
        items: [
          for (final u in {...buyUnits, value})
            DropdownMenuItem(value: u, child: Text(unitName(u, context.app.lang))),
        ],
        onChanged: (u) => onChanged(u!),
      ),
    ),
  );
}

/// Type or speak a whole list at once: "2 kg onions, milk 1L, 6 eggs".
/// Used for the pantry and for the shopping list.
class AddItemsSheet extends StatefulWidget {
  final bool shopping;
  const AddItemsSheet({super.key, this.shopping = false});
  @override
  State<AddItemsSheet> createState() => _AddItemsSheetState();
}

class _AddItemsSheetState extends State<AddItemsSheet> {
  final text = TextEditingController();

  /// The text as it was when the person began to speak.
  String? _before;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void _append(Ing i, String lang) {
    // Finishes the word being typed, or adds a new entry.
    final parts = text.text.split(',');
    final last = parts.last.trim();
    final typing = last.isNotEmpty && findIngredient(last) != i.id;
    if (typing || last.isEmpty) parts.removeLast();
    final q = usualQty(i);
    parts.add(' ${i.name(lang).replaceAll(RegExp(r' \(.*\)'), '')} ${q % 1 == 0 ? q.toInt() : q} ${i.unit}');
    text.text = '${parts.join(',').trim()}, ';
    text.selection = TextSelection.collapsed(offset: text.text.length);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, t = Theme.of(context).textTheme, lang = app.lang;
    final parsed = parseQuickAdd(text.text);
    final typed = text.text
        .split(RegExp(r'[,\n]'))
        .last
        .replaceAll(RegExp(r'[\d.]+\s*(kg|g|ml|l|pc)?\b'), '')
        .trim();
    final month = DateTime.now().month;
    final hints = typed.length >= 2
        ? searchIngredients(typed).take(6).toList()
        : [
                for (final id in ['onion', 'tomato', 'milk', 'curd', 'egg', 'rice', 'toor', 'potato'])
                  ingredients[id]!,
                ...ingredients.values.where((i) => i.inSeason(month) && i.cat == FoodCat.veg).take(4),
              ]
              .where((i) => !dietBlocks(i, app.profile.copyWith(fasting: false)) && !allergic(i, app.profile))
              .toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.shopping
                ? context.tr('Add to shopping list', 'కొనాల్సినవి చేర్చండి')
                : context.tr('What did you get?', 'ఏమేం ఉన్నాయి?'),
            style: t.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('Write or say several at once.', 'ఒకేసారి చాలా రాయవచ్చు లేదా చెప్పవచ్చు.'),
            style: t.bodyMedium?.copyWith(color: c.soft),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: text,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: context.tr('2 kg onions, milk 1L, 6 eggs', 'ఉల్లిపాయలు 2 కిలో, పాలు 1 లీటర్, 6 గుడ్లు'),
            ),
          ),
          const SizedBox(height: 10),
          MicBar(
            hint: context.tr('“2 kilos of onions, 1 litre milk”', '“2 కిలోల ఉల్లిపాయలు, 1 లీటర్ పాలు”'),
            onText: (s, last) => setState(() {
              // Words spoken now go after what was already there.
              _before ??= text.text.trim();
              text.text = _before!.isEmpty
                  ? s
                  : _before!.endsWith(',')
                  ? '$_before $s'
                  : '$_before, $s';
              if (last) _before = null;
            }),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final i in hints) ActionChip(label: Text(i.name(lang)), onPressed: () => _append(i, lang)),
            ],
          ),
          if (parsed.isNotEmpty) ...[
            const SizedBox(height: 14),
            Panel(
              color: c.leafTint,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: [
                  for (final p in parsed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(p.ing?.name(lang) ?? p.name, style: t.titleSmall)),
                          Text(fmtQty(p.qty, p.unit, lang), style: t.titleSmall),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: parsed.isEmpty
                ? null
                : () {
                    final a = context.appRead;
                    widget.shopping ? a.addParsedToShopping(parsed) : a.addToPantry(parsed);
                    Navigator.pop(context);
                  },
            child: Text(
              parsed.isEmpty
                  ? context.tr('Add', 'చేర్చు')
                  : context.tr('Add {0}', '{0} చేర్చు', [parsed.length]),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.tr('Scan a barcode', 'బార్‌కోడ్ స్కాన్')),
            onPressed: () {
              final outer = Navigator.of(context).context;
              Navigator.pop(context);
              go(outer, BarcodeScreen(shopping: widget.shopping));
            },
          ),
          if (!widget.shopping) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(context.tr('Scan fridge or bill', 'ఫ్రిజ్ లేదా బిల్లు ఫోటో')),
              onPressed: () {
                final outer = Navigator.of(context).context;
                Navigator.pop(context);
                startScan(outer);
              },
            ),
          ],
        ],
      ),
    );
  }
}
