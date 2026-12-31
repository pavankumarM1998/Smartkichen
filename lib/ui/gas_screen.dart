import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'bars.dart';
import 'common.dart';

class GasScreen extends StatelessWidget {
  const GasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, g = app.gas, t = Theme.of(context).textTheme, c = context.c;
    final people = app.profile.people, now = DateTime.now();
    final total = gasDays(g, people), ends = gasEnds(g, people), book = gasBookBy(g, people);
    final fmt = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Gas cylinder', 'గ్యాస్ సిలిండర్'))),
      body: PageList(
        children: [
          if (ends == null || book == null)
            Empty(
              icon: Icons.propane_tank_outlined,
              says: context.tr('I can see the future. First show me the cylinder.', 'నేను భవిష్యత్తు చెప్పగలను. ముందు సిలిండర్ చూపించండి!'),
              title: context.tr('When did you connect this cylinder?', 'ఈ సిలిండర్ ఎప్పుడు పెట్టారు?'),
              body: context.tr(
                'The app then works out when it will run out and reminds you to book a week before.',
                'ఎప్పుడు అయిపోతుందో లెక్కేసి, వారం ముందే బుక్ చేయమని గుర్తు చేస్తుంది.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => context.appRead.newCylinder(now),
                  child: Text(context.tr('Today', 'ఈరోజు')),
                ),
                OutlinedButton(
                  onPressed: () => _pick(context),
                  child: Text(context.tr('Choose the day', 'తేదీ ఎంచుకో')),
                ),
              ],
            )
          else ...[
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    daysBetween(now, ends) > 0
                        ? context.tr('About {0} days left', 'ఇంకా సుమారు {0} రోజులు', [daysBetween(now, ends)])
                        : context.tr('May run out any day', 'ఏ రోజైనా అయిపోవచ్చు'),
                    style: t.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Meter(value: daysBetween(now, ends).clamp(0, total).toDouble(), goal: total.toDouble()),
                  const SizedBox(height: 12),
                  Text(
                    g.booked
                        ? context.tr('New cylinder booked', 'కొత్త సిలిండర్ బుక్ అయింది')
                        : daysBetween(now, book) <= 0
                        ? context.tr('Time to book the gas cylinder', 'గ్యాస్ సిలిండర్ బుక్ చేసే సమయం')
                        : context.tr('Book by {0}', '{0} లోపు బుక్ చేయండి', [fmt.formatMediumDate(book)]),
                    style: t.titleMedium?.copyWith(
                      color: !g.booked && daysBetween(now, book) <= 0 ? c.chilli : c.ink,
                    ),
                  ),
                  Text(
                    context.tr('Connected on {0}', '{0} న పెట్టారు', [fmt.formatMediumDate(g.since!)]),
                    style: t.bodyMedium?.copyWith(color: c.soft),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (!g.booked)
              OutlinedButton(
                onPressed: () =>
                    context.appRead.setGas(Gas(since: g.since, lasted: g.lasted, booked: true)),
                child: Text(context.tr('I have booked it', 'బుక్ చేశాను')),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                final a = context.appRead, before = a.gas;
                a.newCylinder(now);
                toast(
                  context,
                  a.tr('New cylinder started today', 'కొత్త సిలిండర్ ఈరోజు మొదలైంది'),
                  action: a.tr('Undo', 'వెనక్కి'),
                  onAction: () => a.setGas(before),
                );
              },
              child: Text(context.tr('New cylinder connected today', 'ఈరోజు కొత్త సిలిండర్ పెట్టాం')),
            ),
            TextButton(
              onPressed: () => _pick(context),
              child: Text(context.tr('Correct the date', 'తేదీ సరిచేయి')),
            ),
            const SizedBox(height: 12),
            Text(
              g.lasted.isEmpty
                  ? context.tr(
                      'This first estimate is typical for {0} people and a 14.2 kg cylinder. After one change it uses your own days.',
                      'ఈ మొదటి అంచనా {0} మందికి, 14.2 కిలోల సిలిండర్‌కి సాధారణంగా పట్టే రోజులు. ఒకసారి మార్చాక మీ ఇంటి లెక్క వాడుతుంది.',
                      [people],
                    )
                  : context.tr('Your last cylinders lasted {0} days.', 'మీ గత సిలిండర్లు {0} రోజులు వచ్చాయి.', [
                      g.lasted.reversed.take(3).join(', '),
                    ]),
              style: t.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final a = context.appRead;
    final d = await showDatePicker(
      context: context,
      initialDate: a.gas.since ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 150)),
      lastDate: DateTime.now(),
    );
    if (d != null) a.setGas(Gas(since: d, lasted: a.gas.lasted, booked: a.gas.booked));
  }
}
