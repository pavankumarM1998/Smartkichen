import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/regions.dart';
import '../logic/genie.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'ai_setup.dart';
import 'common.dart';
import 'explore.dart';
import 'own_recipe_screen.dart';
import 'recipe_screen.dart';

enum _Filter { ready, quick, breakfast, tiffin, lunch, snack, dinner, protein, saved, mine, genie }

class CookTab extends StatefulWidget {
  /// When set, tapping a recipe picks it for the plan instead of opening it.
  final void Function(Recipe)? onPick;
  final Meal? meal;

  /// The day a dish is picked for.
  final DateTime? day;
  const CookTab({super.key, this.onPick, this.meal, this.day});
  @override
  State<CookTab> createState() => _CookTabState();
}

class _CookTabState extends State<CookTab> {
  final search = TextEditingController();

  /// Id of the person to cook for; empty means everyone.
  String who = '';

  /// Cuisine to show; empty means all.
  String region = '';
  late final Set<_Filter> on = {if (widget.meal != null) _Filter.values.byName(widget.meal!.name)};

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String _name(BuildContext c, _Filter f) => switch (f) {
    _Filter.ready => c.tr('Can cook now', 'ఇప్పుడే వండవచ్చు'),
    _Filter.quick => c.tr('Under 25 min', '25 నిమిషాల్లోపు'),
    _Filter.protein => c.tr('High protein', 'ఎక్కువ ప్రోటీన్'),
    _Filter.saved => c.tr('Saved', 'నచ్చినవి'),
    _Filter.mine => c.tr('My recipes', 'నా వంటలు'),
    _Filter.genie => c.tr('Made by Genie', 'జీనీ వంటలు'),
    _ => mealName(c, Meal.values.byName(f.name)),
  };

  bool _pass(Match m, AppState app) {
    final r = m.recipe;
    const mealFilters = {_Filter.breakfast, _Filter.tiffin, _Filter.lunch, _Filter.snack, _Filter.dinner};
    final meals = on.intersection(mealFilters);
    if (meals.isNotEmpty && !meals.any((f) => r.meals.contains(Meal.values.byName(f.name)))) return false;
    if (on.contains(_Filter.ready) && !m.ready) return false;
    if (on.contains(_Filter.quick) && r.minutes > 25) return false;
    if (on.contains(_Filter.protein) && !fitsHealth(r, HealthMode.highProtein)) return false;
    if (on.contains(_Filter.saved) && !app.favourites.contains(r.id)) return false;
    if (on.contains(_Filter.mine) && !r.mine) return false;
    if (on.contains(_Filter.genie) && !r.fromAi && !r.online) return false;
    if (region.isNotEmpty && r.cuisine != region) return false;
    final q = search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return r.titles.values.any((t) => t.toLowerCase().contains(q)) ||
        r.cuisine.toLowerCase().contains(q) ||
        r.ings.any(
          (i) =>
              i.name.toLowerCase().contains(q) ||
              (i.ing?.allNames.any((a) => a.toLowerCase().startsWith(q)) ?? false),
        );
  }

  Future<void> _pickRegion() async {
    final app = context.appRead, there = {for (final r in app.recipes) r.cuisine};
    final all = [
      for (final r in regionsFor(app.lang))
        if (there.remove(r.id)) r.id,
      ...there,
    ];
    final v = await sheet<String>(
      context,
      (c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.tr('Whose cooking?', 'ఏ ప్రాంతం వంటలు?'), style: Theme.of(c).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final x in ['', ...all])
                  ChoiceChip(
                    label: Text(x.isEmpty ? c.tr('All', 'అన్నీ') : cuisineName(c, x)),
                    selected: region == x,
                    onSelected: (_) => Navigator.pop(c, x),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (v != null) setState(() => region = v);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final family = app.profile.family;
    final person = family.where((f) => f.id == who).firstOrNull;
    final day = widget.day ?? DateTime.now(), rules = app.profile.on(day);
    final all = person == null ? app.rankedOn(day) : app.rankedFor(person);
    var list = [
      for (final m in all)
        if (_pass(m, app)) m,
    ];
    final goal = person?.health ?? app.profile.health;
    if (goal != HealthMode.none) {
      // Dishes that fit the goal first; the rest stay available below.
      final fit = {for (final m in list) m: fitsHealth(m.recipe, goal)};
      list.sort((a, b) => fit[a] == fit[b] ? b.score.compareTo(a.score) : (fit[a]! ? -1 : 1));
    }
    list = byName(list, search.text, (m) => m.recipe);
    // A dish looked for by name but kept away by the food rules: say so,
    // or it seems to be missing from the book.
    final asked = search.text.trim().toLowerCase(), shown = {for (final m in all) m.recipe.id};
    final left = asked.length < 3
        ? const <Recipe>[]
        : byName([
            for (final r in app.recipes)
              if (!shown.contains(r.id) && r.titles.values.any((t) => t.toLowerCase().contains(asked))) r,
          ], asked, (r) => r).take(5).toList();
    final eater = person == null ? rules : app.today.only(person);
    final fresh = [
      for (final r in app.newDishes.recipes(app.lang))
        if (shown.contains(r.id)) r,
    ];
    final home = widget.onPick == null && on.isEmpty && region.isEmpty && who.isEmpty && search.text.isEmpty;
    return SafeArea(
      top: false,
      bottom: false,
      child: PageList(
        padding: tabRoom,
        bar: TopBar(
          widget.onPick == null ? context.tr('Cook', 'వంటలు') : context.tr('Choose a dish', 'ఒక వంట ఎంచుకోండి'),
        ),
        children: [
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr('Dish or ingredient', 'వంట లేదా పదార్థం'),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: context.tr('Clear', 'తుడిచేయి'),
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(search.clear),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(Icons.map_outlined, size: 18, color: c.leaf),
                    showCheckmark: false,
                    label: Text(
                      region.isEmpty ? context.tr('Region', 'ప్రాంతం') : cuisineName(context, region),
                    ),
                    selected: region.isNotEmpty,
                    onSelected: (_) => _pickRegion(),
                  ),
                ),
                for (final f in _Filter.values)
                  if ((f != _Filter.mine || app.myRecipes.any((r) => r.mine)) &&
                      (f != _Filter.genie || app.recipes.any((r) => r.fromAi || r.online)))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(_name(context, f)),
                        selected: on.contains(f),
                        onSelected: (v) => setState(() => v ? on.add(f) : on.remove(f)),
                      ),
                    ),
              ],
            ),
          ),
          if (family.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (id, name) in [
                  ('', context.tr('Suits everyone', 'అందరికీ సరిపోయేవి')),
                  for (final f in family) (f.id, f.name),
                ])
                  ChoiceChip(
                    label: Text(name),
                    selected: id == (person?.id ?? ''),
                    onSelected: (_) => setState(() => who = id),
                  ),
              ],
            ),
          ],
          // The way in by region and festival, until someone looks for something.
          if (home) ...[
            if (fresh.isNotEmpty) ...[
              Heading(context.tr('New dishes', 'కొత్త వంటలు')),
              TileRail([
                for (final r in fresh.take(10))
                  PhotoTile(
                    width: 138,
                    dish: r,
                    title: r.title(app.lang),
                    line: cuisineName(context, r.cuisine),
                    onTap: () => go(context, RecipeScreen(r)),
                  ),
              ]),
            ],
            Heading(
              context.tr('By region', 'ప్రాంతాల వారీగా'),
              action: context.tr('See all', 'అన్నీ'),
              onAction: () => go(context, const TilesScreen()),
            ),
            TileRail(regionTiles(context, 138)),
            Heading(
              context.tr('Festival specials', 'పండుగ వంటలు'),
              action: context.tr('See all', 'అన్నీ'),
              onAction: () => go(context, const TilesScreen(festival: true)),
            ),
            TileRail(festivalTiles(context, 138, most: 10)),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 10),
          Panel(
            color: c.leafTint,
            onTap: () => inventRecipe(context, onPick: widget.onPick),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, color: c.leaf),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Ask Genie for a new recipe', 'జీనీని కొత్త వంట అడగండి'),
                        style: t.titleMedium,
                      ),
                      Text(
                        context.tr('Made from what is in your kitchen', 'మీ వంటింట్లో ఉన్నవాటితో'),
                        style: t.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: c.soft),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.edit_note),
            label: Text(context.tr('Write your own recipe', 'మీ వంట మీరే రాయండి')),
            onPressed: () async {
              final r = await go<Recipe>(context, const OwnRecipeScreen());
              if (r == null || !context.mounted) return;
              widget.onPick != null ? widget.onPick!(r) : go(context, RecipeScreen(r));
            },
          ),
          const SizedBox(height: 8),
          if (home) Heading(context.tr('All dishes', 'అన్ని వంటలు')),
          if (rules.fasting)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                context.tr('This is a fasting day, so only fasting food is shown. Customs differ between families.', 'ఇది ఉపవాసం రోజు, అందుకే ఉపవాస వంటలే చూపిస్తున్నాం. ఆచారాలు కుటుంబాన్ని బట్టి మారుతాయి.'),
                style: t.bodyMedium?.copyWith(color: c.soft),
              ),
            ),
          if (list.isEmpty && left.isEmpty)
            Empty(
              icon: Icons.search_off,
              says: context.tr('Even three wishes did not find this one.', 'మూడు కోరికలు కోరినా ఇది దొరకలేదు!'),
              title: context.tr('No dishes match', 'ఏ వంటా దొరకలేదు'),
              body: context.tr('Try fewer filters, or ask Genie to create something.', 'ఫిల్టర్లు తగ్గించండి, లేదా కొత్త వంట కోసం జీనీని అడగండి.'),
              actions: [
                OutlinedButton(
                  onPressed: () => setState(() {
                    on.clear();
                    search.clear();
                    region = who = '';
                  }),
                  child: Text(context.tr('Clear filters', 'ఫిల్టర్లు తీసేయి')),
                ),
              ],
            ),
          for (final (i, m) in list.indexed)
            RecipeRow(
              m,
              big: i == 0,
              key: ValueKey(m.recipe.id),
              onTap: widget.onPick == null ? null : () => widget.onPick!(m.recipe),
            ),
          if (left.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 8),
              child: Text(context.tr('Left out by your food rules', 'మీ ఆహార నియమాల వల్ల చూపనివి'), style: t.titleSmall),
            ),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (n, r) in left.indexed) ...[
                    if (n > 0) const Divider(),
                    ListTile(
                      title: Text(r.title(app.lang), style: t.titleSmall),
                      subtitle: Text({for (final i in conflicts(r, eater)) i.label(app.lang)}.take(3).join(', ')),
                      trailing: Icon(Icons.chevron_right, color: c.soft),
                      onTap: () => go(context, RecipeScreen(r)),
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
}

/// Asks what they feel like, then has the AI write a recipe for this kitchen.
/// Has a recipe written and opens it. It is kept with the person's own recipes.
Future<Recipe?> inventRecipe(BuildContext context, {String wish = '', void Function(Recipe)? onPick}) async {
  if (!await ensureAi(context) || !context.mounted) return null;
  final ask = wish.isNotEmpty ? wish : await sheet<String>(context, (_) => const _WishSheet());
  if (ask == null || !context.mounted) return null;
  final app = context.appRead;
  final r = await withGenie(
    context,
    trIn(app.lang, 'Genie is writing your recipe…', 'జీనీ వంట తయారు చేస్తోంది…'),
    () =>
        app.ai.inventRecipe(
          profile: app.today,
          have: app.haveNames,
          useFirst: app.useSoonNames,
          wish: ask,
          known: wish.isEmpty ? knownDishes(ask, app) : const [],
        ),
  );
  if (r == null) return null;
  app.keepRecipe(r);
  if (context.mounted) onPick != null ? onPick(r) : go(context, RecipeScreen(r));
  return r;
}

class _WishSheet extends StatefulWidget {
  const _WishSheet();
  @override
  State<_WishSheet> createState() => _WishSheetState();
}

class _WishSheetState extends State<_WishSheet> {
  final text = TextEditingController();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ideas = [
      context.tr('Something for the lunchbox', 'లంచ్ బాక్స్‌కు ఏదైనా'),
      context.tr('Use up leftovers from last night', 'నిన్న రాత్రి మిగిలినవి వాడాలి'),
      context.tr('Ready in 15 minutes', '15 నిమిషాల్లో అయ్యేది'),
      context.tr('Something children will like', 'పిల్లలకు నచ్చేది'),
      context.tr('Not Indian today', 'ఈరోజు వేరే దేశపు వంట'),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('What do you feel like?', 'ఏం తినాలని ఉంది?'), style: t.headlineMedium),
          const SizedBox(height: 4),
          Text(
            context.tr('Genie already knows your pantry, diet and allergies. Leave this empty for a surprise.', 'మీ సరుకులు, ఆహార నియమాలు, అలర్జీలు జీనీకి తెలుసు. ఖాళీగా వదిలితే ఆశ్చర్యపరుస్తుంది.'),
            style: t.bodyMedium?.copyWith(color: context.c.soft),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: text,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: context.tr('Leftover rice, two eggs, something spicy', 'మిగిలిన అన్నం, రెండు గుడ్లు, కారంగా ఏదైనా'),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final i in ideas)
                ActionChip(label: Text(i), onPressed: () => setState(() => text.text = i)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context, text.text.trim()),
            child: Text(context.tr('Create recipe', 'వంట తయారు చేయి')),
          ),
        ],
      ),
    );
  }
}
