import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../logic/kitchen.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../state.dart';
import 'bars.dart';
import 'budget_screen.dart';
import 'common.dart';

/// What one person ate: meals cooked in the app land here by themselves.
class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});
  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  int back = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, t = Theme.of(context).textTheme, c = context.c;
    final today = dayOf(DateTime.now()), day = addDays(today, -back);
    final list = app.eatenOn(day), sum = addUp(list.map((e) => e.n));
    final week = [for (var i = 6; i >= 0; i--) addDays(today, -i)];
    Nutrition on(DateTime d) => addUp(app.eatenOn(d).map((e) => e.n));

    Widget goalRow(String name, double v, int goal, String unit, VoidCallback onTap) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(name, style: t.titleSmall)),
                Text('${v.round()} $unit', style: t.titleLarge),
                Text(
                  goal > 0 ? ' / $goal' : '  ${context.tr('Set a goal', 'లక్ష్యం పెట్టు')}',
                  style: t.bodyMedium?.copyWith(color: goal > 0 ? c.soft : c.leaf),
                ),
              ],
            ),
            if (goal > 0) ...[const SizedBox(height: 6), Meter(value: v, goal: goal.toDouble())],
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Food diary', 'నేను తిన్నది'))),
      body: PageList(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: context.tr('Day before', 'ముందు రోజు'),
                onPressed: () => setState(() => back++),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(pastDay(context, day), style: t.titleLarge, textAlign: TextAlign.center),
              ),
              IconButton(
                tooltip: context.tr('Day after', 'తర్వాత రోజు'),
                onPressed: back == 0 ? null : () => setState(() => back--),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Panel(
            child: Column(
              children: [
                goalRow(context.tr('Calories', 'కేలరీలు'), sum.kcal, p.kcalGoal, 'kcal', () => _goal(true)),
                goalRow(context.tr('Protein', 'ప్రోటీన్'), sum.protein, p.proteinGoal, 'g', () => _goal(false)),
                const SizedBox(height: 4),
                Text(
                  context.tr('Carbs {0} g, fat {1} g', 'కార్బ్స్ {0} గ్రా, కొవ్వు {1} గ్రా', [
                    sum.carbs.round(),
                    sum.fat.round(),
                  ]),
                  style: t.bodyMedium?.copyWith(color: c.soft),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(context.tr('Add something you ate', 'తిన్నది చేర్చండి')),
            onPressed: () => sheet(context, (_) => _AteSheet(day)),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Text(
              context.tr(
                'Nothing here yet. When you finish cooking, the app asks how much you ate.',
                'ఇంకా ఏమీ లేదు. వంట పూర్తయ్యాక ఎంత తిన్నారో యాప్ అడుగుతుంది.',
              ),
              style: t.bodyMedium?.copyWith(color: c.soft),
            )
          else
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, e) in list.indexed) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      title: Text(e.label, style: t.titleSmall),
                      subtitle: Text(
                        context.tr('{0} kcal, {1} g protein', '{0} kcal, {1} గ్రా ప్రోటీన్', [
                          e.n.kcal.round(),
                          e.n.protein.round(),
                        ]),
                      ),
                      trailing: IconButton(
                        tooltip: context.tr('Remove', 'తీసేయి'),
                        icon: Icon(Icons.close, size: 20, color: c.soft),
                        onPressed: () {
                          final a = context.appRead, undo = a.removeEaten(e);
                          toast(
                            context,
                            a.tr('Removed', 'తీసేశాం'),
                            action: a.tr('Undo', 'వెనక్కి'),
                            onAction: undo,
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (app.diary.isNotEmpty) ...[
            Heading(context.tr('Calories this week', 'ఈ వారం కేలరీలు')),
            Panel(
              child: BarChart(
                bars: [for (final d in week) Bar(weekdayName(context, d.weekday), on(d).kcal)],
                format: (v) => '${v.round()} kcal',
                goal: p.kcalGoal.toDouble(),
                goalLabel: context.tr('Goal', 'లక్ష్యం'),
              ),
            ),
            Heading(context.tr('Protein this week', 'ఈ వారం ప్రోటీన్')),
            Panel(
              child: BarChart(
                bars: [for (final d in week) Bar(weekdayName(context, d.weekday), on(d).protein)],
                format: (v) => '${v.round()} g',
                goal: p.proteinGoal.toDouble(),
                goalLabel: context.tr('Goal', 'లక్ష్యం'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            context.tr(
              'Estimates from the ingredients. Not medical advice.',
              'పదార్థాల నుండి వేసిన అంచనా. వైద్య సలహా కాదు.',
            ),
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _goal(bool kcal) async {
    final a = context.appRead, p = a.profile;
    final v = await askNumber(
      context,
      title: kcal ? a.tr('Calories a day', 'రోజుకు కేలరీలు') : a.tr('Protein a day', 'రోజుకు ప్రోటీన్'),
      start: (kcal ? p.kcalGoal : p.proteinGoal).toDouble(),
      suffix: kcal ? 'kcal' : 'g',
      hint: kcal ? '2000' : '55',
      note: a.tr('0 means no goal.', '0 అంటే లక్ష్యం లేదు.'),
    );
    if (v != null) a.setProfile(kcal ? p.copyWith(kcalGoal: v.round()) : p.copyWith(proteinGoal: v.round()));
  }
}

/// The recipe book and common plain foods, by household measure.
class _AteSheet extends StatefulWidget {
  final DateTime day;
  const _AteSheet(this.day);
  @override
  State<_AteSheet> createState() => _AteSheetState();
}

class _AteSheetState extends State<_AteSheet> {
  final text = TextEditingController();

  /// Catalogue id, and what people call one helping.
  static const plain = [
    ('cooked_rice', 180.0, 'g'), ('chapati', 1.0, 'pc'), ('milk', 200.0, 'ml'), ('curd', 100.0, 'g'), //
    ('egg', 1.0, 'pc'), ('banana', 1.0, 'pc'), ('apple', 1.0, 'pc'), ('peanut', 30.0, 'g'), ('bread', 2.0, 'pc'),
  ];

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void _add(String label, Nutrition n) {
    final now = DateTime.now(), d = widget.day;
    context.appRead.addEaten(Eaten(DateTime(d.year, d.month, d.day, now.hour, now.minute), label, n));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, lang = app.lang;
    final q = text.text.trim().toLowerCase();
    final dishes = byName([
      for (final r in app.recipes)
        if (q.length > 1 && r.titles.values.any((n) => n.toLowerCase().contains(q))) r,
    ], q, (r) => r).take(6);
    final diet = Profile(diet: app.profile.diet);
    final foods = q.isEmpty
        ? plain.where((f) => !dietBlocks(ingredients[f.$1], diet))
        : [
            for (final i in searchIngredients(q).take(6))
              if (i.kcal > 0) (i.id, i.unit == 'pc' ? 1.0 : 100.0, i.unit),
          ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('What did you eat?', 'ఏం తిన్నారు?'), style: t.headlineMedium),
          const SizedBox(height: 14),
          TextField(
            controller: text,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr('Dish or food', 'వంట లేదా పదార్థం'),
            ),
          ),
          const SizedBox(height: 10),
          for (final r in dishes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.title(lang), style: t.titleSmall),
              subtitle: Text(context.tr('1 plate, {0} kcal', '1 ప్లేటు, {0} kcal', [perServing(r).kcal.round()])),
              trailing: const Icon(Icons.add),
              onTap: () => _add(r.title(lang), perServing(r)),
            ),
          for (final (id, amount, unit) in foods)
            Builder(
              builder: (context) {
                final i = ingredients[id]!, g = toGrams(amount, unit, i) / 100;
                final n = Nutrition(i.kcal, i.protein, i.carbs, i.fat).times(g);
                final name = '${i.name(lang)}, ${fmtQty(amount, unit, lang)}';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name, style: t.titleSmall),
                  subtitle: Text('${n.kcal.round()} kcal'),
                  trailing: const Icon(Icons.add),
                  onTap: () => _add(name, n),
                );
              },
            ),
        ],
      ),
    );
  }
}

String pastDay(BuildContext c, DateTime d) => switch (daysBetween(d, DateTime.now())) {
  0 => c.tr('Today', 'ఈరోజు'),
  1 => c.tr('Yesterday', 'నిన్న'),
  _ => '${weekdayName(c, d.weekday)} ${dayMonth(c, d)}',
};
