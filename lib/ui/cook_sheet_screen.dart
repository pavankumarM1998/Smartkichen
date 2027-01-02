import 'package:flutter/foundation.dart';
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

/// One day's dishes for whoever is cooking: big text, exact amounts, their own
/// language, and a message to send on WhatsApp.
class CookSheetScreen extends StatefulWidget {
  const CookSheetScreen({super.key});
  @override
  State<CookSheetScreen> createState() => _CookSheetScreenState();
}

class _CookSheetScreenState extends State<CookSheetScreen> {
  int day = 0;
  bool steps = false;

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final lang = app.profile.cookLang.isEmpty ? app.lang : app.profile.cookLang;
    final date = addDays(dayOf(DateTime.now()), day), plan = app.planFor(date);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('For the cook', 'వంట చేసేవారికి')),
        actions: [
          if (plan.isNotEmpty)
            IconButton(
              tooltip: context.tr('Send', 'పంపు'),
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareText(context, cookMessage(app, date, lang, withSteps: steps)),
            ),
        ],
      ),
      body: PageList(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (i, n) in [context.tr('Today', 'ఈరోజు'), context.tr('Tomorrow', 'రేపు')].indexed)
                ChoiceChip(label: Text(n), selected: day == i, onSelected: (_) => setState(() => day = i)),
              const SizedBox(width: 4),
              for (final l in languages.entries)
                ChoiceChip(
                  label: Text(l.value),
                  selected: lang == l.key,
                  onSelected: (_) =>
                      context.appRead.setProfile(app.profile.copyWith(cookLang: l.key)),
                ),
            ],
          ),
          if (plan.isEmpty)
            Empty(
              icon: Icons.soup_kitchen_outlined,
              says: context.tr('A day off for the stove? It is doing a little dance.', 'స్టవ్‌కి సెలవా? అది సంతోషంతో చిందులేస్తోంది!'),
              title: context.tr('Nothing planned for this day', 'ఈ రోజుకు ప్లాన్ లేదు'),
              body: context.tr(
                'Choose the dishes in the Plan tab. They show up here with amounts.',
                'ప్లాన్ ట్యాబ్‌లో వంటలు ఎంచుకోండి. కొలతలతో ఇక్కడ కనిపిస్తాయి.',
              ),
            )
          else ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: steps,
              onChanged: (v) => setState(() => steps = v),
              title: Text(context.tr('Show how to cook it', 'ఎలా చేయాలో కూడా చూపించు'), style: t.titleSmall),
            ),
            for (final m in Meal.values)
              if (plan[m] != null) _dish(context, app, date, m, plan[m]!, lang),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.share_outlined),
              label: Text(context.tr('Send on WhatsApp', 'వాట్సాప్‌లో పంపు')),
              onPressed: () => shareText(context, cookMessage(app, date, lang, withSteps: steps)),
            ),
            const SizedBox(height: 8),
            Text(
              kIsWeb
                  ? context.tr('Opens the share menu, or copies the message so that you can paste it into WhatsApp.', 'షేర్ మెనూ తెరుచుకుంటుంది, లేదా సందేశం కాపీ అవుతుంది. దాన్ని వాట్సాప్‌లో పేస్ట్ చేయండి.')
                  : context.tr(
                'Opens your phone\'s share menu. Pick WhatsApp and the person.',
                'ఫోన్ షేర్ మెనూ తెరుచుకుంటుంది. వాట్సాప్, తర్వాత వ్యక్తిని ఎంచుకోండి.',
              ),
              style: t.bodySmall?.copyWith(color: c.soft),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dish(BuildContext context, AppState app, DateTime date, Meal m, Recipe r, String lang) {
    final t = Theme.of(context).textTheme, c = context.c;
    final people = servingsFor(m, app.profile), rules = app.profile.on(date);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: 76, height: 76, child: DishArt(r)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${mealIn(lang, m, ramadan: ramadanOn(app.profile, date))}, ${trIn(lang, 'for {0}', '{0} మందికి', [people])}',
                        style: t.titleSmall?.copyWith(color: c.leaf),
                      ),
                      Text(r.title(lang), style: t.headlineMedium),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final i in usableIngs(r, rules))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(i.label(lang), style: t.bodyLarge?.copyWith(fontSize: 19))),
                    Text(
                      fmtQty(i.qty * people / r.serves, i.unit, lang),
                      style: t.titleLarge,
                    ),
                  ],
                ),
              ),
            for (final n in personNotes(app, r, lang))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(n, style: t.titleSmall?.copyWith(color: c.chilli)),
              ),
            if (steps) ...[
              const Divider(height: 24),
              for (final (i, s) in r.steps(lang).indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('${i + 1}. ${s.full}', style: t.bodyLarge?.copyWith(fontSize: 19)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Ravi: small portion of rice" lines for one dish.
List<String> personNotes(AppState app, Recipe r, String lang) => [
  for (final f in app.profile.family)
    if (fitText(fitFor(r, f, app.profile), lang) case final s?) '${f.name}: $s',
];

String cookMessage(AppState app, DateTime day, String lang, {bool withSteps = false}) {
  final out = <String>[
    '*${trIn(lang, 'Cooking for {0}', '{0} వంటలు', ['${day.day}/${day.month}'])}*',
  ];
  for (final e in app.planFor(day).entries) {
    final r = e.value, people = servingsFor(e.key, app.profile);
    out.addAll([
      '',
      '*${mealIn(lang, e.key, ramadan: ramadanOn(app.profile, day))}: ${r.title(lang)}* (${trIn(lang, 'for {0}', '{0} మందికి', [people])})',
      for (final i in usableIngs(r, app.profile.on(day)))
        '• ${i.label(lang)}: ${fmtQty(i.qty * people / r.serves, i.unit, lang)}',
      ...personNotes(app, r, lang),
      if (withSteps)
        for (final (n, s) in r.steps(lang).indexed) '${n + 1}. ${s.full}',
    ]);
  }
  return out.join('\n');
}
