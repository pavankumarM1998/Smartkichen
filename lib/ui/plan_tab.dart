import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../logic/calendar.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'art.dart';
import 'common.dart';
import 'genie_art.dart';
import 'cook_sheet_screen.dart';
import 'cook_tab.dart';
import 'recipe_screen.dart';

/// Shown when someone's food rules changed after the week was planned.
class MisfitNotice extends StatelessWidget {
  const MisfitNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final today = dayOf(DateTime.now());
    final n = app.misfits(today, 7).values.fold<int>(0, (a, m) => a + m.length);
    if (n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: c.chilliTint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Planned dishes that no longer fit: {0}', 'ఇప్పుడు సరిపోని ప్లాన్ వంటలు: {0}', [n]),
              style: t.titleSmall,
            ),
            const SizedBox(height: 2),
            Text(
              context.tr('Your food rules or fasting days changed after you planned.', 'ప్లాన్ చేశాక మీ ఆహార నియమాలు లేదా ఉపవాస రోజులు మారాయి.'),
              style: t.bodyMedium,
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                final a = context.appRead, undo = a.changeMisfits(today, 7);
                toast(
                  context,
                  a.tr('The plan fits again', 'ప్లాన్ మళ్ళీ సరిపోతుంది'),
                  action: a.tr('Undo', 'వెనక్కి'),
                  onAction: undo,
                );
              },
              child: Text(context.tr('Change these dishes', 'ఈ వంటలు మార్చు')),
            ),
          ],
        ),
      ),
    );
  }
}

class PlanTab extends StatefulWidget {
  final VoidCallback onShop;
  const PlanTab({super.key, required this.onShop});
  @override
  State<PlanTab> createState() => _PlanTabState();
}

class _PlanTabState extends State<PlanTab> {
  /// The day whose meals are shown large. Today, until another one is tapped.
  String _day = '';

  void _fill({required bool replace}) {
    final app = context.appRead;
    final undo = app.fillPlan(dayOf(DateTime.now()), 7, app.profile.planMeals, replace: replace);
    toast(
      context,
      trIn(app.lang, 'Your week is planned', 'వారం ప్లాన్ సిద్ధం'),
      action: trIn(app.lang, 'Undo', 'వెనక్కి'),
      onAction: undo,
    );
  }

  void _clear() {
    final app = context.appRead, undo = app.clearPlan(dayOf(DateTime.now()), 7);
    toast(
      context,
      app.tr('The plan is empty now', 'ప్లాన్ ఇప్పుడు ఖాళీ'),
      seconds: 10,
      action: app.tr('Undo', 'వెనక్కి'),
      onAction: undo,
    );
  }

  void _list() {
    final a = context.appRead;
    final n = a.shopForPlan();
    toast(
      context,
      n == 0
          ? (trIn(a.lang, 'You have everything at home', 'అన్నీ ఇంట్లోనే ఉన్నాయి'))
          : a.tr('To buy: {0}. It is all on your list.', '{0} సరుకులు కొనాల్సిన జాబితాలో ఉన్నాయి', [n]),
      action: n == 0 ? null : (trIn(a.lang, 'See list', 'చూడు')),
      onAction: widget.onShop,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, p = app.profile, meals = p.planMeals;
    final today = dayOf(DateTime.now());
    final planned = app.plannedRecipes(today, 7);
    final cost = planned.fold<double>(0, (a, e) => a + costPerServing(e.$1) * e.$2);
    final avg = planned.isEmpty
        ? 0
        : planned.fold<double>(0, (a, e) => a + perServing(e.$1).kcal) / planned.length;
    final any = planned.isNotEmpty;
    final gaps = meals.isEmpty
        ? !any
        : [
            for (var d = 0; d < 7; d++) addDays(today, d),
          ].any((day) {
            final slots = app.planFor(day);
            return mealsOn(day, meals, p).any((m) => slots[m] == null);
          });
    final special = <String, List<String>>{};
    for (final u in upcomingFestivals(today, p, days: 6)) {
      (special[dateKey(u.day)] ??= []).add(u.festival.name(app.lang));
    }
    final listLabel = Text(context.tr('Make shopping list', 'కొనాల్సిన జాబితా'));
    final days = [for (var d = 0; d < 7; d++) addDays(today, d)];
    final day = days.firstWhere((d) => dateKey(d) == _day, orElse: () => today);
    List<String> marks(DateTime d) => [
      ...?special[dateKey(d)],
      if (fastingOn(p, d)) context.tr('Fasting day', 'ఉపవాసం'),
      if (ramadanOn(p, d)) context.tr('Ramadan', 'రంజాన్'),
    ];
    final two = context.two;
    final fill = FilledButton.icon(
      icon: const Icon(Icons.auto_fix_high),
      label: Text(any ? context.tr('Fill empty meals', 'ఖాళీలు నింపు') : context.tr('Plan my week', 'వారం ప్లాన్ చేయి')),
      onPressed: meals.isEmpty ? null : () => _fill(replace: false),
    );
    final clear = TextButton.icon(
      icon: const Icon(Icons.delete_sweep_outlined),
      style: TextButton.styleFrom(foregroundColor: c.chilli),
      label: Text(context.tr('Clear plan', 'ప్లాన్ ఖాళీ చేయి')),
      onPressed: _clear,
    );
    final which = [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final m in Meal.values)
            FilterChip(
              label: Text(mealName(context, m)),
              selected: meals.contains(m),
              onSelected: (v) => context.appRead.setProfile(
                p.copyWith(planMeals: v ? {...meals, m} : ({...meals}..remove(m))),
              ),
            ),
        ],
      ),
      if (meals.contains(Meal.tiffin)) ...[const SizedBox(height: 10), const BoxSettings()],
    ];
    return SafeArea(
      top: false,
      bottom: false,
      child: PageList(
        wide: true,
        padding: tabRoom,
        bar: TopBar(
          context.tr('This week', 'ఈ వారం'),
          actions: [
            if (any)
              IconButton(
                tooltip: context.tr('For the cook', 'వంట చేసేవారికి'),
                icon: const Icon(Icons.send_to_mobile_outlined),
                onPressed: () => go(context, const CookSheetScreen()),
              ),
          ],
        ),
        children: [
          if (!any) ...[
            const SizedBox(height: 8),
            GenieSays(context.tr('An empty plan? My hat is already on!', 'ప్లాన్ ఖాళీనా? నా టోపీ ఎప్పుడో పెట్టేసుకున్నా!')),
            const SizedBox(height: 14),
            ...which,
          ] else ...[
            Row(
              children: [
                for (final (i, d) in days.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _DayCell(
                      day: d,
                      wanted: mealsOn(d, meals, p),
                      planned: app.planFor(d).keys.toSet(),
                      special: marks(d).isNotEmpty,
                      selected: d == day,
                      onTap: () => setState(() => _day = dateKey(d)),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Semantics(header: true, child: Text(dayLabel(context, day), style: t.titleLarge)),
            if (marks(day).isNotEmpty) Text(marks(day).join(' · '), style: t.titleSmall?.copyWith(color: c.chilli)),
            const SizedBox(height: 10),
            CardRail([
              for (final m in Meal.values)
                if (app.planFor(day)[m] case final r?)
                  _card(context, day, m, r)
                else if (mealsOn(day, meals, p).contains(m))
                  _free(context, day, m),
            ], key: ValueKey(dateKey(day))),
          ],
          const SizedBox(height: 14),
          if (gaps && !two) ...[fill, const SizedBox(height: 8)],
          if (two)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (gaps) fill,
                if (any) ...[
                  gaps
                      ? OutlinedButton(onPressed: _list, child: listLabel)
                      : FilledButton(onPressed: _list, child: listLabel),
                  OutlinedButton(
                    onPressed: meals.isEmpty ? null : () => _fill(replace: true),
                    child: Text(context.tr('Start over', 'కొత్తగా ప్లాన్')),
                  ),
                  clear,
                ],
              ],
            )
          else if (any)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: meals.isEmpty ? null : () => _fill(replace: true),
                    child: Text(context.tr('Start over', 'కొత్తగా ప్లాన్'), textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: gaps
                      ? OutlinedButton(onPressed: _list, child: listLabel)
                      : FilledButton(onPressed: _list, child: listLabel),
                ),
              ],
            ),
          if (two) const SizedBox(height: 12),
          if (!any)
            Text(
              context.tr('The plan uses up food that expires first, follows your diet and avoids repeats.', 'ముందు పాడయ్యేవి వాడుతూ, మీ ఆహార నియమాలు పాటిస్తూ, మళ్ళీ మళ్ళీ అదే రాకుండా ప్లాన్ చేస్తుంది.'),
              style: t.bodyMedium?.copyWith(color: c.soft),
            ),
          if (any) ...[
            if (!two) Center(child: clear),
            Text(
              context.tr('About {0} for {1} people, {2} kcal a meal before rice or roti', '{1} మందికి సుమారు {0}, అన్నం లేదా రొట్టె కాకుండా పూటకు {2} kcal', [rupees(cost), p.people, avg.round()]),
              style: t.bodyMedium?.copyWith(color: c.soft),
            ),
          ],
          const MisfitNotice(),
          ...gridRows(two ? 3 : 1, [
            for (final d in days)
              if (!any || d != day) _rows(context, d, marks(d)),
          ], space: 20),
          if (any) ...[Heading(context.tr('Meals to plan', 'ఏ పూటలు ప్లాన్ చేయాలి')), ...which],
        ],
      ),
    );
  }

  /// One planned meal, large.
  Widget _card(BuildContext context, DateTime day, Meal m, Recipe r) {
    final app = context.app, c = context.c, p = app.profile, people = servingsFor(m, p);
    return Appear(
      id: 'plan-${r.id}',
      child: DishCard(
        r,
        people: people,
        facts: '${mealName(context, m, day)}  ·  ${dayLabel(context, day)}  ·  ${minutes(context, r.minutes)}',
        warn: suitable(r, p.on(day)) ? null : context.tr('No longer fits', 'ఇప్పుడు సరిపోదు'),
        onTap: () => go(context, RecipeScreen(r)),
        corner: IconButton(
          tooltip: context.tr('Remove from plan', 'ప్లాన్ నుండి తీసేయి'),
          style: IconButton.styleFrom(backgroundColor: c.surface.withValues(alpha: .88), foregroundColor: c.ink),
          icon: const Icon(Icons.close),
          onPressed: () => _remove(day, m, r),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.gold,
              foregroundColor: c.onGold,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            onPressed: () => _choose(day, m),
            child: Text(context.tr('Swap meal', 'వంట మార్చు'), textAlign: TextAlign.center),
          ),
          FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
            onPressed: () => _buy(r, people),
            child: Text(context.tr('Add to shopping list', 'కొనాల్సిన జాబితాలో చేర్చు'), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }

  /// A meal that has no dish yet.
  Widget _free(BuildContext context, DateTime day, Meal m) {
    final t = Theme.of(context).textTheme, c = context.c;
    return Lifted(
      child: Panel(
        color: c.leafTint,
        onTap: () => _choose(day, m),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: double.infinity, height: 10),
            const GeniePic(width: 130),
            const SizedBox(height: 14),
            Text(mealName(context, m, day), style: t.bodyMedium),
            Text(
              context.tr('Choose a dish', 'వంట ఎంచుకోండి'),
              style: t.titleLarge?.copyWith(color: c.leaf),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _remove(DateTime day, Meal m, Recipe r) {
    final a = context.appRead;
    a.setMeal(day, m, null);
    toast(
      context,
      a.tr('Taken out of the plan', 'ప్లాన్ నుండి తీసేశాం'),
      action: a.tr('Undo', 'వెనక్కి'),
      onAction: () => a.setMeal(day, m, r),
    );
  }

  /// Lists what this one dish needs and the kitchen does not have.
  void _buy(Recipe r, int people) {
    final a = context.appRead, need = shoppingFor([(r, people)], a.pantry, a.profile, sides: false);
    if (need.isNotEmpty) a.addToShopping(need);
    toast(
      context,
      need.isEmpty
          ? a.tr('You have everything at home', 'అన్నీ ఇంట్లోనే ఉన్నాయి')
          : a.tr('Added to your shopping list', 'కొనాల్సిన జాబితాలో చేర్చాం'),
      action: need.isEmpty ? null : a.tr('See list', 'చూడు'),
      onAction: widget.onShop,
    );
  }

  /// The other days of the week, one line for each meal.
  Widget _rows(BuildContext context, DateTime day, List<String> marks) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, p = app.profile;
    final slots = app.planFor(day), wanted = mealsOn(day, p.planMeals, p);
    final shown = [
      for (final m in Meal.values)
        if (slots[m] != null || wanted.contains(m)) m,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(dayLabel(context, day)),
        if (marks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(marks.join(' · '), style: t.titleSmall?.copyWith(color: c.chilli)),
          ),
        if (shown.isNotEmpty) Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (n, m) in shown.indexed) ...[
                if (n > 0) const Divider(),
                InkWell(
                  onTap: () => slots[m] == null ? _choose(day, m) : _slot(day, m, slots[m]!),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Row(
                      children: [
                        if (slots[m] != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(width: 64, height: 56, child: DishArt(slots[m]!, size: 64)),
                            ),
                          )
                        else
                          SizedBox(width: 64, height: 64, child: Icon(Icons.add, color: c.leaf)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                slots[m]?.title(app.lang) ?? context.tr('Choose a dish', 'వంట ఎంచుకోండి'),
                                style: slots[m] == null
                                    ? t.titleSmall?.copyWith(color: c.leaf)
                                    : t.titleSmall,
                              ),
                              Text(mealName(context, m, day), style: t.bodySmall),
                              if (slots[m] != null && !suitable(slots[m]!, p.on(day)))
                                Text(
                                  context.tr('No longer fits', 'ఇప్పుడు సరిపోదు'),
                                  style: t.bodySmall?.copyWith(color: c.chilli),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _choose(DateTime day, Meal m) async {
    final app = context.appRead;
    final r = await go<Recipe>(
      context,
      Builder(
        builder: (c) => Scaffold(
          body: CookTab(meal: m, day: day, onPick: (r) => Navigator.pop(c, r)),
        ),
      ),
    );
    if (r != null) app.setMeal(day, m, r);
  }

  void _slot(DateTime day, Meal m, Recipe r) {
    sheet(context, (c) {
      final app = c.app;
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                r.title(app.lang),
                style: Theme.of(c).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(c.tr('Open recipe', 'వంట చూడండి')),
              onTap: () {
                Navigator.pop(c);
                go(context, RecipeScreen(r));
              },
            ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: Text(c.tr('Choose another dish', 'వేరే వంట ఎంచుకో')),
              onTap: () {
                Navigator.pop(c);
                _choose(day, m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: Text(c.tr('Remove from plan', 'ప్లాన్ నుండి తీసేయి')),
              onTap: () {
                context.appRead.setMeal(day, m, null);
                Navigator.pop(c);
              },
            ),
          ],
        ),
      );
    });
  }
}

/// One day in the strip: its name and date, and a dot for each meal.
class _DayCell extends StatelessWidget {
  final DateTime day;
  final Set<Meal> wanted, planned;
  final bool special, selected;
  final VoidCallback onTap;
  const _DayCell({
    required this.day,
    required this.wanted,
    required this.planned,
    required this.special,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, c = context.c, ink = selected ? c.onLeaf : c.ink;
    final all = {...wanted, ...planned};
    // Gold on the light green of the night theme would hardly show.
    final full = !selected ? c.leaf : (c.dark ? c.onLeaf : c.gold);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${weekdayName(context, day.weekday)} ${day.day}, ${context.tr('{0} of {1} meals planned', '{1} పూటల్లో {0} ప్లాన్ అయ్యాయి', [planned.length, all.length])}',
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: selected ? c.leaf : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? c.leaf : c.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(weekdayName(context, day.weekday), maxLines: 1, style: t.labelMedium?.copyWith(color: ink)),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${day.day}',
                      style: t.titleLarge?.copyWith(color: special && !selected ? c.chilli : ink),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 3,
                    runSpacing: 3,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final m in Meal.values)
                        if (all.contains(m))
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: planned.contains(m) ? full : Colors.transparent,
                              border: Border.all(
                                color: planned.contains(m) ? full : (selected ? c.onLeaf : c.soft),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many lunchboxes, and on which days.
class BoxSettings extends StatelessWidget {
  const BoxSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.app.profile, t = Theme.of(context).textTheme;
    void set(Profile n) => context.appRead.setProfile(n);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(context.tr('Boxes to pack', 'ఎన్ని బాక్సులు'), style: t.titleSmall)),
              CountStepper(
                value: p.boxes,
                max: 8,
                semantic: context.tr('Boxes to pack', 'ఎన్ని బాక్సులు'),
                onChanged: (v) => set(p.copyWith(boxes: v)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(weekdayName(context, d)),
                  selected: p.boxDays.contains(d),
                  onSelected: (v) =>
                      set(p.copyWith(boxDays: v ? {...p.boxDays, d} : ({...p.boxDays}..remove(d)))),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.tr('Only dishes that still taste good at noon.', 'మధ్యాహ్నం వరకు బాగుండే వంటలు మాత్రమే.'),
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
