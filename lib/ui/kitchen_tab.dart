import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../logic/calendar.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'art.dart';
import 'budget_screen.dart';
import 'common.dart';
import 'cook_sheet_screen.dart';
import 'diary_screen.dart';
import 'family_screen.dart';
import 'festivals_screen.dart';
import 'gas_screen.dart';
import 'keeps_screen.dart';
import 'leftovers.dart';
import 'pantry_screen.dart';
import 'plan_tab.dart';
import 'recipe_screen.dart';
import 'wheel.dart';

class KitchenTab extends StatelessWidget {
  final VoidCallback onCook, onPlan;
  const KitchenTab({super.key, required this.onCook, required this.onPlan});

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, t = Theme.of(context).textTheme, lang = app.lang;
    final now = DateTime.now();
    final soon = app.useSoon;
    final fresh = [
      for (final p in soon)
        if (!p.expired) p,
    ];
    final expired = [
      for (final p in soon)
        if (p.expired) p,
    ];
    final ideas = [
      for (final m in app.ranked)
        if (m.pct >= .5 && !sideDishes.contains(m.recipe.id) && !needsLeftovers(m.recipe)) m,
    ].take(context.cols == 3 ? 3 : 4).toList();
    final today = app.planFor(now);
    final left = app.leftovers;
    final reuse = [
      for (final m in leftoverIdeas(app.ranked, app.pantry))
        if (m.pct >= .5) m,
    ].take(3).toList();
    final season = [
      for (final i in ingredients.values)
        if (i.inSeason(now.month) && !dietBlocks(i, app.profile) && !allergic(i, app.profile)) i,
    ];

    final String headline;
    if (app.pantry.isEmpty) {
      headline = context.tr('What shall we cook?', 'ఈరోజు ఏం వండుదాం?');
    } else if (fresh.isNotEmpty) {
      final a = fresh.first.label(lang);
      headline = fresh.length == 1
          ? context.tr('{0} needs using', '{0} త్వరగా వాడండి', [a])
          : context.tr('{0} and {1} more need using', '{0}, మరో {1} త్వరగా వాడండి', [a, fresh.length - 1]);
    } else {
      final ready = app.ranked.where((m) => m.ready).length;
      headline = ready > 0
          ? context.tr('You can cook {0} dishes now', 'ఇప్పుడే {0} వంటలు చేయవచ్చు', [ready])
          : context.tr('What shall we cook?', 'ఈరోజు ఏం వండుదాం?');
    }

    // With nothing planned there is room beside the wheel.
    final beside = context.two && today.isEmpty && left.isEmpty;
    final inSeason = [
      if (season.isNotEmpty) ...[
        Heading(context.tr('In season now', 'ఈ సీజన్‌లో దొరికేవి')),
        Text(
          context.tr('Usually fresher and cheaper this month. Tap to add to your shopping list.', 'ఈ నెలలో తాజాగా, తక్కువ ధరకు దొరుకుతాయి. కొనాల్సిన జాబితాలో చేర్చడానికి నొక్కండి.'),
          style: t.bodyMedium?.copyWith(color: c.soft),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final i in season)
              ActionChip(
                label: Text(i.name(lang)),
                onPressed: () {
                  context.appRead.addToShopping([
                    shopItemFor(
                      RecipeIng(i.id, i.en, 1, i.unit),
                      i.unit == 'pc' ? i.gramsPerPiece * 2 : 500,
                    ),
                  ]);
                  toast(
                    context,
                    trIn(lang, '{0} added to your list', '{1} జాబితాలో చేర్చాం', [i.name(lang)]),
                  );
                },
              ),
          ],
        ),
      ],
    ];

    return SafeArea(
      top: false,
      bottom: false,
      child: PageList(
        wide: true,
        padding: tabRoom,
        // The side menu has the name of the app.
        bar: TopBar(context.desk ? context.tr('Kitchen', 'వంటిల్లు') : 'CookGenie'),
        children: [
          ...columns(
            context,
            [
              Semantics(header: true, child: Text(headline, style: t.displaySmall)),
              const SizedBox(height: 14),
              const GenieWheel(),
            ],
            [
              Heading(
                context.tr('In your kitchen', 'మీ వంటింట్లో'),
                top: context.two ? 4 : 26,
                action: app.pantry.isEmpty ? null : context.tr('See pantry', 'అన్నీ చూడు'),
                onAction: () => go(context, const PantryScreen()),
              ),
              if (app.pantry.isEmpty)
                Text(
                  context.tr('Tell Genie what you have at home, and the dishes you can cook right now come first.', 'ఇంట్లో ఏమున్నాయో జీనీకి చెప్పండి. ఇప్పుడే వండగలిగే వంటలు ముందు వస్తాయి.'),
                  style: t.bodyMedium?.copyWith(color: c.soft),
                )
              else
                _shelves(context, app, soon),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => sheet(context, (_) => const AddItemsSheet()),
                icon: const Icon(Icons.add),
                label: Text(context.tr('Add items', 'సరుకులు చేర్చు')),
              ),
              if (beside) ...inSeason,
              if (expired.isNotEmpty)
                _notice(
                  context,
                  Icons.warning_amber_rounded,
                  context.tr('Past its date: {0}. Check before using.', 'గడువు దాటింది: {0}. వాడే ముందు చూసుకోండి.', [
                    expired.map((e) => e.label(lang)).join(', '),
                  ]),
                  const PantryScreen(),
                  urgent: true,
                ),
              ..._notices(context, app, now),
              if (app.reminders.supported &&
                  app.pantry.isNotEmpty &&
                  !app.profile.reminders &&
                  !app.profile.offered) ...[
                const SizedBox(height: 14),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Get a reminder before food goes bad?', 'పాడయ్యే ముందు గుర్తు చేయాలా?'),
                        style: t.titleMedium,
                      ),
                      Text(
                        context.tr('Only on mornings when something needs using.', 'ఏదైనా త్వరగా వాడాల్సిన రోజు ఉదయం మాత్రమే.'),
                        style: t.bodyMedium?.copyWith(color: c.soft),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton(
                            onPressed: () => setReminders(context, true),
                            child: Text(context.tr('Remind me', 'గుర్తు చేయి')),
                          ),
                          TextButton(
                            onPressed: () {
                              final a = context.appRead;
                              a.setProfile(a.profile.copyWith(offered: true));
                            },
                            child: Text(context.tr('Not now', 'ఇప్పుడు వద్దు')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const MisfitNotice(),
              if (today.isNotEmpty) ...[
                Heading(
                  context.tr('Planned for today', 'ఈరోజు ప్లాన్'),
                  action: context.tr('For the cook', 'వంట చేసేవారికి'),
                  onAction: () => go(context, const CookSheetScreen()),
                ),
                for (final m in Meal.values)
                  if (today[m] != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        padding: EdgeInsets.zero,
                        onTap: () => go(context, RecipeScreen(today[m]!)),
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: SizedBox(width: 84, height: 68, child: DishArt(today[m]!, size: 92)),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(today[m]!.title(lang), style: t.titleSmall),
                                  Text(mealName(context, m, now), style: t.bodySmall),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right, color: c.soft),
                            const SizedBox(width: 10),
                          ],
                        ),
                      ),
                    ),
              ],
              if (left.isNotEmpty) ...[
                Heading(
                  context.tr('Left over', 'మిగిలినవి'),
                  action: context.tr('Add', 'చేర్చు'),
                  onAction: () => logLeftovers(context),
                ),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, p) in left.indexed) ...[if (i > 0) const Divider(), PantryRow(p)],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (reuse.isEmpty)
                  Text(
                    context.tr('Warm it well once and finish it.', 'ఒకసారి బాగా వేడి చేసి తినేయండి.'),
                    style: t.bodyMedium?.copyWith(color: c.soft),
                  ),
                for (final m in reuse) RecipeRow(m),
              ],
            ],
          ),
          if (ideas.isNotEmpty) ...[
            Heading(
              fresh.isEmpty
                  ? context.tr('Cook with what you have', 'ఉన్నవాటితో వండండి')
                  : context.tr('Cook these before food goes bad', 'పాడయ్యే ముందు ఇవి వండండి'),
              action: context.tr('See all', 'అన్నీ'),
              onAction: onCook,
            ),
            ...dishRows(context, ideas),
          ],
          Heading(context.tr('Run the kitchen', 'వంటింటి నిర్వహణ')),
          ..._tools(context, app, now),
          if (!beside) ...inSeason,
        ],
      ),
    );
  }

  /// What is in the pantry, one tile for each kind of food.
  Widget _shelves(BuildContext context, AppState app, List<PantryItem> soon) {
    final c = context.c, t = Theme.of(context).textTheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final k in FoodCat.values)
          if (app.pantry.where((p) => p.cat == k).length case final n when n > 0)
            Panel(
              padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
              onTap: () => go(context, PantryScreen(cat: k)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: catColor(k),
                    child: Icon(
                      catIcon(k),
                      size: 21,
                      color: catColor(k).computeLuminance() > .25 ? const Color(0xFF2A1B0C) : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.tr(catName(k).$1, catName(k).$2), style: t.titleSmall),
                        Text(
                          soon.any((p) => p.cat == k)
                              ? context.tr('{0}, use {1} soon', '{0}, త్వరగా వాడాల్సినవి {1}', [n, soon.where((p) => p.cat == k).length])
                              : context.tr('{0} items', '{0} సరుకులు', [n]),
                          style: t.bodySmall?.copyWith(color: soon.any((p) => p.cat == k) ? c.chilli : c.soft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _notice(BuildContext context, IconData icon, String text, Widget page, {bool urgent = false}) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: urgent ? c.chilliTint : null,
        onTap: () => go(context, page),
        child: Row(
          children: [
            Icon(icon, color: urgent ? c.chilli : c.leaf),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
            Icon(Icons.chevron_right, color: c.soft),
          ],
        ),
      ),
    );
  }

  /// Only what needs attention this week.
  List<Widget> _notices(BuildContext context, AppState app, DateTime now) {
    final p = app.profile, book = app.gas.booked ? null : gasBookBy(app.gas, p.people);
    final spent = app.spentIn(now.year, now.month);
    return [
      for (final u in upcomingFestivals(now, p, days: 5).take(1))
        _notice(
          context,
          Icons.celebration_outlined,
          context.tr('{0}: {1}. See what to cook.', '{0}: {1}. ఏం వండాలో చూడండి.', [
            dayLabel(context, u.day),
            u.festival.name(app.lang),
          ]),
          const FestivalsScreen(),
        ),
      if (app.today.fasting)
        _notice(
          context,
          Icons.spa_outlined,
          context.tr('Fasting day today. Only fasting food is suggested.', 'ఈరోజు ఉపవాసం. ఉపవాస వంటలే చూపిస్తున్నాం.'),
          const FestivalsScreen(),
        )
      else if (fastingOn(p, addDays(now, 1)))
        _notice(
          context,
          Icons.spa_outlined,
          context.tr('Fasting day tomorrow', 'రేపు ఉపవాసం'),
          const FestivalsScreen(),
        ),
      if (book != null && daysBetween(now, book) <= 0)
        _notice(
          context,
          Icons.propane_tank_outlined,
          context.tr('Time to book the gas cylinder', 'గ్యాస్ సిలిండర్ బుక్ చేసే సమయం'),
          const GasScreen(),
          urgent: true,
        ),
      if (p.budget > 0 && spent >= p.budget * .9)
        _notice(
          context,
          Icons.currency_rupee,
          spent > p.budget
              ? context.tr('Over this month\'s food budget by {0}', 'ఈ నెల బడ్జెట్ దాటి {0} ఎక్కువైంది', [
                  rupees(spent - p.budget),
                ])
              : context.tr('Only {0} left in this month\'s food budget', 'ఈ నెల బడ్జెట్‌లో {0} మాత్రమే మిగిలింది', [
                  rupees(p.budget - spent),
                ]),
          const BudgetScreen(),
          urgent: spent > p.budget,
        ),
    ];
  }

  /// Each line says where things stand, so most days nobody has to open it.
  List<Widget> _tools(BuildContext context, AppState app, DateTime now) {
    final t = Theme.of(context).textTheme, c = context.c, p = app.profile;
    final spent = app.spentIn(now.year, now.month);
    final low = runningLow(app.keeps, app.pantry).length;
    final ends = gasEnds(app.gas, p.people), next = upcomingFestivals(now, p).firstOrNull;
    final eaten = addUp(app.eatenOn(now).map((e) => e.n));
    final rows = [
      (
        Icons.inventory_2_outlined,
        context.tr('Always at home', 'ఎప్పుడూ ఉండాల్సినవి'),
        app.keeps.isEmpty
            ? context.tr('Rice, oil, dal: never run out', 'బియ్యం, నూనె, పప్పు అయిపోకుండా')
            : low == 0
            ? context.tr('Nothing is running low', 'ఏదీ తగ్గలేదు')
            : context.tr('Running low: {0}', 'తగ్గినవి: {0}', [low]),
        const KeepsScreen(),
      ),
      (
        Icons.currency_rupee,
        context.tr('Food budget', 'సరుకుల బడ్జెట్'),
        p.budget > 0
            ? context.tr('{0} of {1} spent', '{1} లో {0} ఖర్చయింది', [rupees(spent), rupees(p.budget)])
            : context.tr('{0} spent this month', 'ఈ నెల ఖర్చు {0}', [rupees(spent)]),
        const BudgetScreen(),
      ),
      (
        Icons.propane_tank_outlined,
        context.tr('Gas cylinder', 'గ్యాస్ సిలిండర్'),
        ends == null
            ? context.tr('Know when to book the next one', 'ఎప్పుడు బుక్ చేయాలో తెలుసుకోండి')
            : daysBetween(now, ends) > 0
            ? context.tr('About {0} days left', 'ఇంకా సుమారు {0} రోజులు', [daysBetween(now, ends)])
            : context.tr('May run out any day', 'ఏ రోజైనా అయిపోవచ్చు'),
        const GasScreen(),
      ),
      (
        Icons.event_outlined,
        context.tr('Festivals and fasting', 'పండుగలు, ఉపవాసాలు'),
        next == null ? '' : '${next.festival.name(app.lang)}, ${dayMonth(context, next.day)}',
        const FestivalsScreen(),
      ),
      (
        Icons.group_outlined,
        context.tr('Each person', 'ఒక్కొక్కరి అవసరాలు'),
        p.family.isEmpty
            ? context.tr('Diabetes, a child, no onion or garlic', 'మధుమేహం, పిల్లలు, ఉల్లి వెల్లుల్లి తిననివారు')
            : p.family.map((f) => f.name).join(', '),
        const FamilyScreen(),
      ),
      (
        Icons.menu_book_outlined,
        context.tr('Food diary', 'నేను తిన్నది'),
        context.tr('Today: {0} kcal, {1} g protein', 'ఈరోజు: {0} kcal, {1} గ్రా ప్రోటీన్', [
          eaten.kcal.round(),
          eaten.protein.round(),
        ]),
        const DiaryScreen(),
      ),
      (
        Icons.send_to_mobile_outlined,
        context.tr('For the cook', 'వంట చేసేవారికి'),
        context.tr('Send dishes and amounts on WhatsApp', 'వంటలు, కొలతలు వాట్సాప్‌లో పంపండి'),
        const CookSheetScreen(),
      ),
    ];
    final left = (
      Icons.takeout_dining_outlined,
      context.tr('Left over', 'మిగిలినవి'),
      context.tr('Note what is left and get ideas for it', 'మిగిలినవి రాస్తే వాటితో ఏం చేయాలో చెబుతాం'),
    );
    if (context.two) {
      Widget tile(IconData icon, String title, String line, VoidCallback open) => Panel(
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: c.leaf, size: 28),
            const SizedBox(height: 10),
            Text(title, style: t.titleSmall),
            if (line.isNotEmpty) Text(line, style: t.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
      );
      return gridRows(context.cols == 3 ? 4 : context.cols, [
        for (final (icon, title, line, page) in rows) tile(icon, title, line, () => go(context, page)),
        tile(left.$1, left.$2, left.$3, () => logLeftovers(context)),
      ], space: 14);
    }
    return [
      Panel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (icon, title, line, page) in rows) ...[
              ListTile(
                leading: Icon(icon, color: c.leaf),
                title: Text(title, style: t.titleSmall),
                subtitle: line.isEmpty ? null : Text(line, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Icon(Icons.chevron_right, color: c.soft),
                onTap: () => go(context, page),
              ),
              const Divider(),
            ],
            ListTile(
              leading: Icon(left.$1, color: c.leaf),
              title: Text(left.$2, style: t.titleSmall),
              subtitle: Text(left.$3),
              trailing: Icon(Icons.add, color: c.soft),
              onTap: () => logLeftovers(context),
            ),
          ],
        ),
      ),
    ];
  }
}
