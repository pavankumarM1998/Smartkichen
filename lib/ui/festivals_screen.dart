import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../logic/calendar.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'explore.dart';
import 'recipe_screen.dart';

class FestivalsScreen extends StatelessWidget {
  const FestivalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, t = Theme.of(context).textTheme, c = context.c;
    final now = DateTime.now(), next = upcomingFestivals(now, p, days: 370);
    final ekadashi = nextEkadashi(now), fmt = MaterialLocalizations.of(context);
    final today = dateKey(now);
    void fast(String k, bool on) =>
        app.setProfile(p.copyWith(fastDays: on ? {...p.fastDays, k} : ({...p.fastDays}..remove(k))));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Festivals and fasting', 'పండుగలు, ఉపవాసాలు'))),
      body: PageList(
        children: [
          for (final u in next.take(4)) FestivalCard(u),
          Text(
            context.tr(
              'Dates can differ by a day between regions, families and moon sightings. Go by your own calendar.',
              'ప్రాంతం, కుటుంబం, నెలవంకను బట్టి తేదీలు ఒక రోజు అటూ ఇటూ కావచ్చు. మీ పంచాంగం చూసుకోండి.',
            ),
            style: t.bodySmall,
          ),
          Heading(context.tr('Your fasting days', 'మీ ఉపవాసాలు')),
          Text(
            context.tr(
              'On these days the app suggests and plans food without grains, dals, onion or garlic.',
              'ఈ రోజుల్లో ధాన్యాలు, పప్పులు, ఉల్లి, వెల్లుల్లి లేని వంటలే చూపిస్తుంది, ప్లాన్ చేస్తుంది.',
            ),
            style: t.bodyMedium?.copyWith(color: c.soft),
          ),
          const SizedBox(height: 10),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(context.tr('Fasting today', 'ఈరోజు ఉపవాసం'), style: t.titleSmall),
                  value: app.today.fasting,
                  onChanged: (v) {
                    // A day that is set below is switched off there.
                    if (!v && p.fastOn != today) {
                      toast(
                        context,
                        app.tr('Today is one of your fasting days below', 'ఈరోజు కింద పెట్టిన ఉపవాసాల్లో ఉంది'),
                      );
                      return;
                    }
                    app.setProfile(p.copyWith(fastOn: v ? today : ''));
                  },
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(context.tr('Ekadashi', 'ఏకాదశి'), style: t.titleSmall),
                  subtitle: ekadashi == null
                      ? null
                      : Text(context.tr('Next: {0}', 'తర్వాత: {0}', [fmt.formatMediumDate(ekadashi)])),
                  value: p.fastDays.contains('ekadashi'),
                  onChanged: (v) => fast('ekadashi', v),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(context.tr('Maha Shivaratri', 'మహా శివరాత్రి'), style: t.titleSmall),
                  value: p.fastDays.contains('shivaratri'),
                  onChanged: (v) => fast('shivaratri', v),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(context.tr('Ramadan', 'రంజాన్'), style: t.titleSmall),
                  subtitle: Text(
                    context.tr(
                      'The plan then has suhoor and iftar instead of the usual meals',
                      'అప్పుడు ప్లాన్‌లో సహరీ, ఇఫ్తార్ ఉంటాయి',
                    ),
                  ),
                  value: p.fastDays.contains('ramadan'),
                  onChanged: (v) => fast('ramadan', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(context.tr('Every week on', 'ప్రతి వారం'), style: t.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(weekdayName(context, d)),
                  selected: p.fastDays.contains('$d'),
                  onSelected: (v) => fast('$d', v),
                ),
            ],
          ),
          Heading(context.tr('Festivals to show', 'చూపించాల్సిన పండుగలు')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (g, name) in [
                ('hindu', context.tr('Hindu', 'హిందూ')),
                ('muslim', context.tr('Muslim', 'ముస్లిం')),
                ('christian', context.tr('Christian', 'క్రైస్తవ')),
              ])
                FilterChip(
                  label: Text(name),
                  selected: !p.hideFestivals.contains(g),
                  onSelected: (v) => app.setProfile(
                    p.copyWith(
                      hideFestivals: v ? ({...p.hideFestivals}..remove(g)) : {...p.hideFestivals, g},
                    ),
                  ),
                ),
            ],
          ),
          if (next.length > 4) ...[
            Heading(context.tr('Coming later', 'తర్వాత వచ్చేవి')),
            for (final u in next.skip(4)) FestivalCard(u, small: true),
          ],
        ],
      ),
    );
  }
}

/// A festival with its dishes. [small] is one line that opens the rest.
class FestivalCard extends StatelessWidget {
  final Upcoming next;
  final bool small;
  const FestivalCard(this.next, {super.key, this.small = false});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, f = next.festival;
    final d = daysBetween(DateTime.now(), next.day);
    final dishes = [
      for (final id in f.dishes)
        if (app.recipe(id) case final r?)
          if (suitable(r, app.profile)) r,
    ];
    if (small) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(f.name(app.lang), style: t.titleSmall),
        subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(next.day)),
        trailing: Icon(Icons.chevron_right, color: c.soft),
        onTap: () => sheet(
          context,
          (_) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: FestivalCard(next),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.name(app.lang), style: t.titleLarge),
            Text(
              whenText(context, next.day),
              style: t.titleSmall?.copyWith(color: d <= 7 ? c.chilli : c.leaf),
            ),
            const SizedBox(height: 4),
            Text(f.note(app.lang), style: t.bodyMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final r in dishes)
                  ActionChip(label: Text(r.title(app.lang)), onPressed: () => go(context, RecipeScreen(r))),
              ],
            ),
            if (dishes.isNotEmpty && d <= 6) PlanFeast(next, dishes),
          ],
        ),
      ),
    );
  }
}
