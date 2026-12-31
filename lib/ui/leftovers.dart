import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';

/// Portions left over, by kind. Used after cooking and from the kitchen.
class LeftoverPicker extends StatelessWidget {
  /// The dish just cooked, if any.
  final Recipe? recipe;

  /// 'dish', 'rice', 'roti' → portions.
  final Map<String, int> value;
  final ValueChanged<Map<String, int>> onChanged;
  const LeftoverPicker({super.key, this.recipe, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, lang = context.app.lang;
    Widget row(String k, String name, String unit) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: t.titleSmall),
                Text(unit, style: t.bodySmall),
              ],
            ),
          ),
          CountStepper(
            value: value[k] ?? 0,
            min: 0,
            semantic: name,
            onChanged: (v) => onChanged({...value, k: v}),
          ),
        ],
      ),
    );
    final portions = context.tr('plates', 'ప్లేట్లు');
    return Column(
      children: [
        if (recipe != null) row('dish', recipe!.title(lang), portions),
        if (recipe == null || recipe!.form != DishForm.rice) row('rice', context.tr('Rice', 'అన్నం'), portions),
        if (recipe?.id != 'chapati')
          row('roti', context.tr('Chapati', 'చపాతీ'), context.tr('pieces', 'ముక్కలు')),
      ],
    );
  }
}

List<PantryItem> leftoverItems(AppState app, Recipe? r, Map<String, int> value) => [
  for (final e in value.entries)
    if (e.value > 0) app.leftover(r, e.key, e.value.toDouble()),
];

/// Something was left after a meal that wasn't cooked in the app.
Future<void> logLeftovers(BuildContext context) => sheet(context, (_) => const _LeftoverSheet());

class _LeftoverSheet extends StatefulWidget {
  const _LeftoverSheet();
  @override
  State<_LeftoverSheet> createState() => _LeftoverSheetState();
}

class _LeftoverSheetState extends State<_LeftoverSheet> {
  Recipe? dish;
  Map<String, int> value = {};

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme;
    final now = DateTime.now();
    // What was most likely on the stove: planned today or cooked lately.
    final recent = <Recipe>{
      ...app.planFor(now).values,
      ...app.planFor(addDays(now, -1)).values,
      for (final e in app.log.reversed.take(8))
        if (e.kind == LogKind.cooked) ?app.recipe(e.label),
    }.take(6);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('What is left over?', 'ఏం మిగిలింది?'), style: t.headlineMedium),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Keep it in the fridge within two hours. Rice is best the next day, other food within two days.',
              'రెండు గంటల్లోపు ఫ్రిజ్‌లో పెట్టండి. అన్నం మర్నాడే, మిగతావి రెండు రోజుల్లో తినేయండి.',
            ),
            style: t.bodyMedium?.copyWith(color: context.c.soft),
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final r in recent)
                  ChoiceChip(
                    label: Text(r.title(app.lang)),
                    selected: dish?.id == r.id,
                    onSelected: (v) => setState(() {
                      dish = v ? r : null;
                      value = {...value, 'dish': v ? 1 : 0};
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          LeftoverPicker(recipe: dish, value: value, onChanged: (v) => setState(() => value = v)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: value.values.every((v) => v == 0)
                ? null
                : () {
                    final a = context.appRead;
                    a.addLeftovers(leftoverItems(a, dish, value));
                    Navigator.pop(context);
                  },
            child: Text(context.tr('Save', 'సేవ్')),
          ),
        ],
      ),
    );
  }
}
