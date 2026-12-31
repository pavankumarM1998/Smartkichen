import 'dart:math';

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';

class ImpactScreen extends StatelessWidget {
  const ImpactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final now = DateTime.now();
    final month = [
      for (final e in app.log)
        if (e.at.year == now.year && e.at.month == now.month) e,
    ];
    double sum(LogKind k) => month.where((e) => e.kind == k).fold(0, (a, e) => a + e.rupees);
    final saved = sum(LogKind.used), wasted = sum(LogKind.wasted), top = max(max(saved, wasted), 1.0);
    final cooked = month.where((e) => e.kind == LogKind.cooked).length;
    final recent = app.log.reversed.take(12).toList();

    Widget bar(String label, double v, Color col) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: t.titleSmall)),
              Text(rupees(v), style: t.titleMedium),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (_, b) => Container(
              height: 14,
              width: v == 0 ? 0 : max(4, b.maxWidth * v / top),
              decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Food you saved', 'మీరు ఆదా చేసిన ఆహారం'))),
      body: PageList(
        children: [
          if (app.log.isEmpty)
            Empty(
              icon: Icons.eco_outlined,
              says: context.tr('Save one tomato and I will clap.', 'ఒక్క టమాటా కాపాడండి, నేను చప్పట్లు కొడతా!'),
              title: context.tr('Nothing to show yet', 'ఇంకా ఏమీ లేదు'),
              body: context.tr('Cook something from your pantry. Food used in its last two days counts as saved.', 'మీ సరుకులతో ఏదైనా వండండి. చివరి రెండు రోజుల్లో వాడినవి ఆదా చేసినట్లు లెక్కిస్తాం.'),
            )
          else ...[
            Text(
              cooked == 1
                  ? context.tr('1 meal cooked this month', 'ఈ నెలలో 1 వంట')
                  : context.tr('{0} meals cooked this month', 'ఈ నెలలో {0} వంటలు', [cooked]),
              style: t.headlineMedium,
            ),
            const SizedBox(height: 10),
            Panel(
              child: Column(
                children: [
                  bar(context.tr('Used just in time', 'పాడయ్యే ముందే వాడినవి'), saved, c.leaf),
                  bar(context.tr('Thrown away', 'పారేసినవి'), wasted, c.chilli),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('Values use typical shop prices.', 'సాధారణ మార్కెట్ ధరల ప్రకారం.'),
              style: t.bodySmall,
            ),
            Heading(context.tr('Recently', 'ఇటీవల')),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, e) in recent.indexed) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      leading: Icon(switch (e.kind) {
                        LogKind.cooked => Icons.soup_kitchen_outlined,
                        LogKind.used => Icons.eco_outlined,
                        LogKind.wasted => Icons.delete_outline,
                      }, color: e.kind == LogKind.wasted ? c.chilli : c.leaf),
                      title: Text(_label(app, e), style: t.titleSmall),
                      subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(e.at)),
                      trailing: e.kind == LogKind.cooked
                          ? (e.stars == 0 ? null : Text('${e.stars} ★', style: t.titleSmall))
                          : Text(rupees(e.rupees), style: t.titleSmall),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _label(AppState app, LogEntry e) {
    if (e.kind == LogKind.cooked) {
      return app.recipe(e.label)?.title(app.lang) ?? (trIn(app.lang, 'Deleted recipe', 'తొలగించిన వంట'));
    }
    return e.label;
  }
}
