import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/units.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'bars.dart';
import 'common.dart';
import 'recipe_screen.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, t = Theme.of(context).textTheme, c = context.c;
    final now = DateTime.now(), spent = app.spentIn(now.year, now.month), left = p.budget - spent;
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
    final months = [for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i)];
    final list = app.shopping.where((s) => !s.done).fold<double>(0, (a, s) => a + s.cost);
    final swaps = cheaperSwaps(app.plannedDays(dayOf(now), 7), app.recipes, p).take(4).toList();
    final recent = [
      for (final s in app.spends.reversed)
        if (s.at.year == now.year && s.at.month == now.month) s,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Food budget', 'సరుకుల బడ్జెట్')),
        actions: [
          BarButton(
            p.budget > 0 ? context.tr('Change', 'మార్చు') : context.tr('Set', 'పెట్టు'),
            onPressed: () => _setBudget(context),
          ),
        ],
      ),
      body: PageList(
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('Spent this month', 'ఈ నెల ఖర్చు'),
                  style: t.bodyMedium?.copyWith(color: c.soft),
                ),
                Text(rupees(spent), style: t.displaySmall),
                if (p.budget > 0) ...[
                  const SizedBox(height: 10),
                  Meter(value: spent, goal: p.budget, limit: true),
                  const SizedBox(height: 8),
                  Text(
                    left >= 0
                        ? context.tr('{0} left of {1}. About {2} a day until the month ends.', '{1} లో {0} మిగిలింది. నెలాఖరు వరకు రోజుకు సుమారు {2}.', [
                            rupees(left),
                            rupees(p.budget),
                            rupees(left / daysLeft),
                          ])
                        : context.tr('{0} over the budget of {1}', '{1} బడ్జెట్ దాటి {0} ఎక్కువైంది', [
                            rupees(-left),
                            rupees(p.budget),
                          ]),
                    style: t.bodyMedium?.copyWith(color: left < 0 ? c.chilli : c.ink),
                  ),
                ] else ...[
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () => _setBudget(context),
                    child: Text(context.tr('Set a monthly budget', 'నెలవారీ బడ్జెట్ పెట్టండి')),
                  ),
                ],
                if (list > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    context.tr('Your shopping list is about {0}.', 'కొనాల్సిన జాబితా సుమారు {0}.', [rupees(list)]),
                    style: t.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(context.tr('Add a bill', 'ఖర్చు రాయండి')),
            onPressed: () => sheet(context, (_) => const _SpendSheet()),
          ),
          if (swaps.isNotEmpty) ...[
            Heading(context.tr('Cheaper dishes for your plan', 'ప్లాన్‌కి తక్కువ ఖర్చు వంటలు')),
            for (final s in swaps)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  onTap: () => go(context, RecipeScreen(s.to)),
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${dayLabel(context, s.day)}, ${mealName(context, s.meal, s.day)}',
                              style: t.bodySmall,
                            ),
                            Text(s.to.title(app.lang), style: t.titleSmall),
                            Text(
                              context.tr('Instead of {0}. Saves {1}.', '{0} బదులు. {1} ఆదా.', [
                                s.from.title(app.lang),
                                rupees(s.saves),
                              ]),
                              style: t.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final a = context.appRead;
                          a.setMeal(s.day, s.meal, s.to);
                          toast(
                            context,
                            a.tr('Plan changed', 'ప్లాన్ మార్చాం'),
                            action: a.tr('Undo', 'వెనక్కి'),
                            onAction: () => a.setMeal(s.day, s.meal, s.from),
                          );
                        },
                        child: Text(context.tr('Swap', 'మార్చు')),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (app.spends.isNotEmpty) ...[
            Heading(context.tr('Last six months', 'గత ఆరు నెలలు')),
            Panel(
              child: BarChart(
                bars: [for (final m in months) Bar(monthName(context, m), app.spentIn(m.year, m.month))],
                format: rupees,
                goal: p.budget,
                goalLabel: context.tr('Budget', 'బడ్జెట్'),
                limit: true,
                overLabel: context.tr('Over budget', 'బడ్జెట్ దాటింది'),
              ),
            ),
          ],
          if (recent.isNotEmpty) ...[
            Heading(context.tr('This month', 'ఈ నెల')),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, s) in recent.indexed) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      title: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                      subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(s.at)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(rupees(s.rupees), style: t.titleSmall),
                          IconButton(
                            tooltip: context.tr('Remove', 'తీసేయి'),
                            icon: Icon(Icons.close, size: 20, color: c.soft),
                            onPressed: () {
                              final a = context.appRead;
                              final undo = a.removeSpend(s);
                              toast(
                                context,
                                a.tr('Removed', 'తీసేశాం'),
                                action: a.tr('Undo', 'వెనక్కి'),
                                onAction: undo,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            context.tr(
              'Shopping you put in the pantry is counted by itself, at the price you enter or at typical shop prices.',
              'వంటింట్లో పెట్టిన సరుకులు దానంతటవే లెక్కలోకి వస్తాయి: మీరు రాసిన ధర, లేదా సాధారణ మార్కెట్ ధర.',
            ),
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _setBudget(BuildContext context) async {
    final app = context.appRead;
    final v = await askNumber(
      context,
      title: app.tr('Monthly food budget', 'నెలవారీ సరుకుల బడ్జెట్'),
      start: app.profile.budget,
      prefix: '₹ ',
      hint: '8000',
      note: app.tr('0 turns the budget off.', '0 పెడితే బడ్జెట్ ఉండదు.'),
    );
    if (v != null) app.setProfile(app.profile.copyWith(budget: v));
  }
}

/// Asks for one number. Returns null when dismissed.
Future<double?> askNumber(
  BuildContext context, {
  required String title,
  required double start,
  String prefix = '',
  String suffix = '',
  String hint = '',
  String note = '',
}) => sheet<double>(context, (_) => _NumberSheet(title, start, prefix, suffix, hint, note));

class _NumberSheet extends StatefulWidget {
  final String title, prefix, suffix, hint, note;
  final double start;
  const _NumberSheet(this.title, this.start, this.prefix, this.suffix, this.hint, this.note);
  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  late final text = TextEditingController(text: widget.start == 0 ? '' : plainQty(widget.start));
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = double.tryParse(text.text.replaceAll(',', ''));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          TextField(
            controller: text,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              prefixText: widget.prefix.isEmpty ? null : widget.prefix,
              suffixText: widget.suffix.isEmpty ? null : widget.suffix,
              hintText: widget.hint,
            ),
          ),
          if (widget.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.note, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: v == null || v < 0 ? null : () => Navigator.pop(context, v),
            child: Text(context.tr('Save', 'సేవ్')),
          ),
        ],
      ),
    );
  }
}

class _SpendSheet extends StatefulWidget {
  const _SpendSheet();
  @override
  State<_SpendSheet> createState() => _SpendSheetState();
}

class _SpendSheetState extends State<_SpendSheet> {
  final amount = TextEditingController(), what = TextEditingController();
  DateTime day = DateTime.now();
  @override
  void dispose() {
    amount.dispose();
    what.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = double.tryParse(amount.text.replaceAll(',', ''));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Add a bill', 'ఖర్చు రాయండి'), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          TextField(
            controller: amount,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(prefixText: '₹ ', labelText: context.tr('Amount paid', 'ఎంత కట్టారు')),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: what,
            decoration: InputDecoration(
              labelText: context.tr('For what', 'దేనికి'),
              hintText: context.tr('Vegetable market', 'కూరగాయల మార్కెట్'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_outlined),
            label: Text(MaterialLocalizations.of(context).formatMediumDate(day)),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: day,
                firstDate: DateTime.now().subtract(const Duration(days: 180)),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => day = d);
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: v == null || v <= 0
                ? null
                : () {
                    final a = context.appRead, w = what.text.trim();
                    a.addSpend(Spend(day, v, w.isEmpty ? a.tr('Groceries', 'సరుకులు') : w));
                    Navigator.pop(context);
                  },
            child: Text(context.tr('Save', 'సేవ్')),
          ),
        ],
      ),
    );
  }
}
