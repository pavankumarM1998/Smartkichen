import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/festivals.dart';
import '../data/regions.dart';
import '../logic/calendar.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'art.dart';
import 'common.dart';
import 'festivals_screen.dart';
import 'recipe_screen.dart';

/// A photo with words on its lower edge.
class PhotoTile extends StatelessWidget {
  final Recipe? dish;
  final String title, line;
  final VoidCallback onTap;
  final double width;
  const PhotoTile({super.key, this.dish, required this.title, required this.line, required this.onTap, required this.width});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '$title, $line',
      onTap: onTap,
      excludeSemantics: true,
      child: Lifted(
        child: Closer(
          builder: (context, scale) => Material(
          color: const Color(0xFF0E5C41),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (dish != null) Positioned.fill(child: Close(scale, child: DishArt(dish!, size: width))),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x1F000000), Color(0xD9041A12)],
                      stops: [0, .35, .82],
                    ),
                  ),
                ),
              ),
              // Not fixed in height: large letters make the tile taller.
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: width * 1.12, minWidth: width, maxWidth: width),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(12, width * .5, 12, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium?.copyWith(color: Colors.white, height: 1.2),
                      ),
                      Text(line, style: t.labelMedium?.copyWith(color: const Color(0xFFFFE3A0))),
                    ],
                  ),
                ),
              ),
              Positioned.fill(child: Material(color: Colors.transparent, child: InkWell(onTap: onTap))),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

/// Tiles in one row that scrolls sideways, all as tall as the tallest. Where
/// there is room for a wide page: as many as fit, and no scrolling.
class TileRail extends StatelessWidget {
  final List<Widget> Function(double width) tiles;
  const TileRail(this.tiles, {super.key});
  @override
  Widget build(BuildContext context) {
    final n = context.two ? ((context.room + 14) / 164).floor() : 0, space = n > 0 ? 14.0 : 12.0;
    final all = tiles(n > 0 ? (context.room - space * (n - 1)) / n : 138);
    final row = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, w) in (n > 0 ? all.take(n) : all).indexed) ...[if (i > 0) SizedBox(width: space), w],
        ],
      ),
    );
    return n > 0
        ? row
        : Sideways(
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, child: row),
          );
  }
}

/// How many dishes each region has for this household.
Map<String, int> dishesByRegion(AppState app) {
  final n = <String, int>{};
  for (final m in app.ranked) {
    n[m.recipe.cuisine] = (n[m.recipe.cuisine] ?? 0) + 1;
  }
  return n;
}

List<Widget> regionTiles(BuildContext context, double width) {
  final app = context.app, n = dishesByRegion(app);
  return [
    for (final r in regionsFor(app.lang))
      if (n[r.id] case final count?)
        PhotoTile(
          width: width,
          dish: app.recipe(r.dish) ?? app.recipes.firstWhere((x) => x.cuisine == r.id),
          title: cuisineName(context, r.id),
          line: context.tr('{0} dishes', '{0} వంటలు', [count]),
          onTap: () => go(context, RegionScreen(r.id)),
        ),
  ];
}

/// Festivals with their dishes, the next one first. Those of a faith that is
/// switched off in the settings stay out.
List<(Festival, DateTime?)> festivalList(AppState app) {
  final next = <String, Upcoming>{};
  for (final u in upcomingFestivals(DateTime.now(), app.profile, days: 380)) {
    next.putIfAbsent(u.festival.id, () => u);
  }
  return [
    for (final u in next.values) (u.festival, u.day),
    for (final f in festivals)
      if (!next.containsKey(f.id) && !app.profile.hideFestivals.contains(f.group)) (f, null),
  ];
}

/// The dish that stands for a festival: the most typical one with a photo.
Recipe? _face(List<Recipe> dishes) => dishes.where(DishArt.hasPhoto).firstOrNull ?? dishes.firstOrNull;

List<Widget> festivalTiles(BuildContext context, double width, {int most = 99}) {
  final app = context.app;
  return [
    for (final (f, day) in festivalList(app).take(most))
      PhotoTile(
        width: width,
        dish: _face([for (final id in f.dishes) ?app.recipe(id)]),
        title: f.name(app.lang),
        line: day == null ? context.tr('{0} dishes', '{0} వంటలు', [f.dishes.length]) : dayMonth(context, day),
        onTap: () => go(context, FestivalScreen(f)),
      ),
  ];
}

/// All regions, or all festivals, as a wall of photos.
class TilesScreen extends StatelessWidget {
  final bool festival;
  const TilesScreen({super.key, this.festival = false});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(festival ? context.tr('Festival specials', 'పండుగ వంటలు') : context.tr('By region', 'ప్రాంతాల వారీగా')),
      actions: [
        if (festival)
          IconButton(
            tooltip: context.tr('Festivals and fasting', 'పండుగలు, ఉపవాసాలు'),
            icon: const Icon(Icons.event_outlined),
            onPressed: () => go(context, const FestivalsScreen()),
          ),
      ],
    ),
    body: PageList(
      wide: true,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final n = (box.maxWidth / 190).floor().clamp(2, 6), w = (box.maxWidth - 12 * (n - 1)) / n;
            final tiles = festival ? festivalTiles(context, w) : regionTiles(context, w);
            return Column(
              children: [
                for (var i = 0; i < tiles.length; i += n)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var k = 0; k < n; k++) ...[
                            if (k > 0) const SizedBox(width: 12),
                            SizedBox(width: w, child: i + k < tiles.length ? tiles[i + k] : null),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

/// Every dish of one region.
class RegionScreen extends StatefulWidget {
  final String region;
  const RegionScreen(this.region, {super.key});
  @override
  State<RegionScreen> createState() => _RegionScreenState();
}

class _RegionScreenState extends State<RegionScreen> {
  Meal? meal;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final all = [
      for (final m in app.ranked)
        if (m.recipe.cuisine == widget.region) m,
    ];
    final fits = all.where((m) => meal == null || m.recipe.meals.contains(meal)).toList();
    // Chutneys, breads and drinks after the dishes they go with.
    final list = [
      for (final side in [false, true])
        for (final m in fits)
          if (sideDishes.contains(m.recipe.id) == side) m,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(cuisineName(context, widget.region))),
      body: PageList(
        wide: true,
        children: [
          Sideways(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final m in [null, ...Meal.values])
                    if (m == null || all.any((x) => x.recipe.meals.contains(m)))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            m == null
                                ? context.tr('{0} dishes', '{0} వంటలు', [all.length])
                                : mealName(context, m),
                          ),
                          selected: meal == m,
                          onSelected: (_) => setState(() => meal = m),
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...dishRows(context, list),
        ],
      ),
    );
  }
}

/// One festival: when it is, what it means for the kitchen, and its dishes.
class FestivalScreen extends StatelessWidget {
  final Festival festival;
  const FestivalScreen(this.festival, {super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, f = festival;
    final next = upcomingFestivals(DateTime.now(), app.profile, days: 380).where((u) => u.festival.id == f.id).firstOrNull;
    final by = {for (final m in app.ranked) m.recipe.id: m};
    final list = [for (final id in f.dishes) ?by[id]];
    return Scaffold(
      appBar: AppBar(title: Text(f.name(app.lang))),
      body: PageList(
        wide: true,
        children: [
          if (next != null)
            Text(whenText(context, next.day), style: t.titleMedium?.copyWith(color: c.leaf)),
          Text(f.note(app.lang), style: t.bodyLarge),
          const SizedBox(height: 14),
          ...dishRows(context, list),
          if (list.length < f.dishes.length)
            Text(
              context.tr('Some dishes are not shown because of your food rules.', 'మీ ఆహార నియమాల వల్ల కొన్ని వంటలు చూపలేదు.'),
              style: t.bodyMedium?.copyWith(color: c.soft),
            ),
          if (next != null && list.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: context.two ? AlignmentDirectional.centerStart : Alignment.center,
              child: PlanFeast(next, [for (final m in list) m.recipe]),
            ),
          ],
        ],
      ),
    );
  }
}

/// The dish of a link. Dishes of other people come from the server a moment
/// after the app has started.
class DishLink extends StatelessWidget {
  final String id;
  const DishLink(this.id, {super.key});

  @override
  Widget build(BuildContext context) {
    if (context.app.recipe(id) case final r?) return RecipeScreen(r);
    return Scaffold(
      appBar: AppBar(),
      body: PageList(
        children: [
          Empty(
            icon: Icons.search_off,
            says: context.tr('Even three wishes did not find this one.', 'మూడు కోరికలు కోరినా ఇది దొరకలేదు!'),
            title: context.tr('This dish is not here', 'ఈ వంట ఇక్కడ లేదు'),
            body: context.tr(
              'The link may be old, or the dish may be someone’s own recipe.',
              'లింక్ పాతది కావచ్చు, లేదా అది ఎవరి సొంత వంటో కావచ్చు.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  context.appRead.tab.value = 1;
                  Navigator.of(context).maybePop();
                },
                child: Text(context.tr('All dishes', 'అన్ని వంటలు')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Today", "Tomorrow", or the date and how long until then.
String whenText(BuildContext context, DateTime day) => switch (daysBetween(DateTime.now(), day)) {
  0 => context.tr('Today', 'ఈరోజు'),
  1 => context.tr('Tomorrow', 'రేపు'),
  final d => context.tr('{0}, in {1} days', '{0}, ఇంకా {1} రోజులు', [MaterialLocalizations.of(context).formatMediumDate(day), d]),
};

/// Puts a festival's lunch and a sweet into the plan.
class PlanFeast extends StatelessWidget {
  final Upcoming next;
  final List<Recipe> dishes;
  const PlanFeast(this.next, this.dishes, {super.key});
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.calendar_today_outlined, size: 18),
    label: Text(context.tr('Plan a festival lunch', 'పండుగ భోజనం ప్లాన్ చేయి')),
    onPressed: () {
      final a = context.appRead;
      final lunch = dishes.where((r) => r.meals.contains(Meal.lunch)).firstOrNull ?? dishes.first;
      final sweet = dishes.where((r) => isSweet(r) && r.id != lunch.id).firstOrNull;
      a.setMeal(next.day, Meal.lunch, lunch);
      if (sweet != null) a.setMeal(next.day, Meal.snack, sweet);
      toast(context, a.tr('Added to your plan', 'ప్లాన్‌లో చేర్చాం'));
    },
  );
}
