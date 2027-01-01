import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../data/ingredients.dart';
import '../data/substitutes.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'ai_setup.dart';
import 'art.dart';
import 'common.dart';
import 'cook_screen.dart';
import 'family_screen.dart';
import 'own_recipe_screen.dart';

class RecipeScreen extends StatefulWidget {
  final Recipe recipe;
  const RecipeScreen(this.recipe, {super.key});
  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  int? _servings;
  late Recipe r = widget.recipe;

  String _shareText(AppState app, int servings) {
    final k = servings / r.serves;
    return [
      r.title(app.lang),
      app.tr('Serves {0}', '{0} మందికి', [servings]),
      '',
      for (final i in usableIngs(r, app.profile))
        '• ${i.label(app.lang)}: ${fmtQty(i.qty * k, i.unit, app.lang)}',
      '',
      for (final (n, s) in r.steps(app.lang).indexed) '${n + 1}. ${s.full}',
      '',
      app.tr('From CookGenie', 'CookGenie నుండి'),
    ].join('\n');
  }

  /// Edits an own recipe, or writes a personal version of any other.
  Future<void> _write() async {
    final made = await go<Recipe>(context, OwnRecipeScreen(from: r));
    if (made == null || !mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => RecipeScreen(made)));
  }

  Future<void> _rework() async {
    if (!await ensureAi(context) || !mounted) return;
    final style = await sheet<String>(context, (c) {
      final options = {
        c.tr('Andhra style, spicier', 'ఆంధ్ర రుచి, ఎక్కువ కారం'): 'Andhra style and spicier',
        c.tr('Mild, for children', 'కారం తక్కువ, పిల్లలకు'): 'mild and child friendly',
        c.tr('Healthier, less oil', 'ఆరోగ్యకరంగా, తక్కువ నూనె'):
            'healthier, with less oil and more vegetables',
        c.tr('More protein', 'ఎక్కువ ప్రోటీన్'): 'higher in protein',
        c.tr('Without onion and garlic', 'ఉల్లి, వెల్లుల్లి లేకుండా'): 'without any onion or garlic',
        c.tr('Chinese style', 'చైనీస్ రుచి'): 'Chinese style',
        c.tr('Italian style', 'ఇటాలియన్ రుచి'): 'Italian style',
        c.tr('Mexican style', 'మెక్సికన్ రుచి'): 'Mexican style',
        c.tr('Thai style', 'థాయ్ రుచి'): 'Thai style',
      };
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.tr('Change this dish', 'ఈ వంటను మార్చండి'), style: Theme.of(c).textTheme.headlineMedium),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final o in options.entries)
                  ActionChip(label: Text(o.key), onPressed: () => Navigator.pop(c, o.value)),
              ],
            ),
          ],
        ),
      );
    });
    if (style == null || !mounted) return;
    final app = context.appRead;
    final made = await withGenie(
      context,
      trIn(app.lang, 'Reworking the dish…', 'వంటను మారుస్తున్నాం…'),
      () => app.ai.convertRecipe(profile: app.profile, recipe: r, style: style),
    );
    if (made != null && mounted) go(context, RecipeScreen(made));
  }

  Future<void> _picture() async {
    final app = context.appRead;
    final made = await withGenie(
      context,
      trIn(app.lang, 'Making a photo…', 'ఫోటో తయారవుతోంది…'),
      () async => app.givePhoto(r, await app.ai.picture(app.profile, r)),
    );
    if (made != null && mounted) setState(() => r = made);
  }

  Future<void> _offer() async {
    final app = context.appRead;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.tr('Share this dish with everyone?', 'ఈ వంటను అందరితో పంచుకోవాలా?')),
        content: Text(
          c.tr(
            'We send the recipe, without your name or your kitchen. Once it has been checked, everyone who uses CookGenie can cook it.',
            'వంట మాత్రమే పంపుతాం, మీ పేరు, మీ వంటింటి వివరాలు పంపము. సరిచూసిన తర్వాత CookGenie వాడే అందరూ దీన్ని వండవచ్చు.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(c.tr('Not now', 'ఇప్పుడు వద్దు'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(c.tr('Share', 'పంచుకో'))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await app.offer(r);
    } catch (e) {
      if (mounted) toast(context, aiErrorText(context, e));
    }
  }

  Future<void> _planIt() async {
    final app = context.appRead;
    final done = await sheet<bool>(
      context,
      (c) => PlanPicker(
        recipe: r,
        onPick: (day, meal) {
          app.setMeal(day, meal, r);
          Navigator.pop(c, true);
        },
      ),
    );
    if (done == true && mounted) {
      toast(context, trIn(app.lang, 'Added to your plan', 'ప్లాన్‌లో చేర్చాం'));
    }
  }

  void _swap(RecipeIng i) {
    final app = context.appRead;
    final opts = [
      for (final s in substitutes[i.ingId] ?? const <(String, String, String?)>[])
        if (!allergic(ingredients[s.$3], app.profile) && !dietBlocks(ingredients[s.$3], app.profile)) s,
    ];
    sheet(context, (c) {
      final t = Theme.of(c).textTheme;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(c.tr('No {0}?', '{0} లేదా?', [i.label(app.lang).toLowerCase()]), style: t.headlineMedium),
            const SizedBox(height: 10),
            if (opts.isEmpty)
              Text(
                i.optional
                    ? c.tr(
                        'You can leave it out. The dish still works.',
                        'వేయకపోయినా పర్వాలేదు. వంట బాగానే వస్తుంది.',
                      )
                    : c.tr('We have no good swap for this one.', 'దీనికి మంచి ప్రత్యామ్నాయం లేదు.'),
                style: t.bodyLarge,
              ),
            for (final s in opts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.swap_horiz, color: c.c.leaf),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(c.tr(s.$1, s.$2), style: t.bodyLarge)),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(c.tr('Add to shopping list', 'కొనాల్సిన జాబితాలో చేర్చు')),
              onPressed: () {
                final people = _servings ?? app.profile.people;
                app.addToShopping([shopItemFor(i, toGrams(i.qty, i.unit, i.ing) * people / r.serves)]);
                Navigator.pop(c);
                toast(context, trIn(app.lang, 'Added to your list', 'జాబితాలో చేర్చాం'));
              },
            ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, t = Theme.of(context).textTheme, lang = app.lang;
    final servings = _servings ?? app.profile.people;
    final k = servings / r.serves;
    final match = matchRecipe(r, app.pantry, app.profile.copyWith(people: servings));
    final missing = {for (final i in match.missing) i};
    final bad = conflicts(r, app.profile), skip = leaveOut(r, app.profile);
    final n = perServing(r);
    final notes = [
      for (final who in app.profile.family)
        if (fitFor(r, who, app.profile) case final f when f.fit != Fit.ok) (f, fitText(f, lang)!),
    ];
    final fav = app.favourites.contains(r.id);
    final steps = r.steps(lang);
    final st = stock(app.pantry);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Buttons sit on the picture, and a photo can be dark or busy.
          IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButton.styleFrom(
                backgroundColor: c.surface.withValues(alpha: .9),
                foregroundColor: c.ink,
              ),
            ),
            child: SliverAppBar(
              pinned: true,
              expandedHeight: 300,
              actions: [
                IconButton(
                  tooltip: fav
                      ? context.tr('Remove from saved', 'నచ్చినవి నుండి తీసేయి')
                      : context.tr('Save', 'నచ్చింది'),
                  icon: Icon(fav ? Icons.favorite : Icons.favorite_border),
                  onPressed: () => context.appRead.toggleFavourite(r),
                ),
                IconButton(
                  tooltip: context.tr('Share', 'పంచుకో'),
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => SharePlus.instance.share(ShareParams(text: _shareText(app, servings))),
                ),
                if (r.mine && app.recipe(r.id) != null)
                  IconButton(
                    tooltip: context.tr('Edit recipe', 'వంట మార్చు'),
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: _write,
                  ),
                if (r.own && app.recipe(r.id) != null)
                  IconButton(
                    tooltip: context.tr('Delete recipe', 'వంట తొలగించు'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: Text(c.tr('Delete this recipe?', 'ఈ వంటను తొలగించాలా?')),
                          content: Text(
                            c.tr(
                              'It will also leave your plan. This cannot be undone.',
                              'ప్లాన్ నుండి కూడా పోతుంది. వెనక్కి తేలేము.',
                            ),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c), child: Text(c.tr('Keep', 'ఉంచు'))),
                            TextButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: Text(c.tr('Delete', 'తొలగించు')),
                            ),
                          ],
                        ),
                      );
                      if (yes == true && context.mounted) {
                        context.appRead.deleteRecipe(r);
                        Navigator.pop(context);
                      }
                    },
                  ),
              ],
              shape: const RoundedRectangleBorder(),
              iconTheme: IconThemeData(color: c.ink),
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    DishArt(r, size: 420, label: context.tr('Photo of {0}', '{0} ఫోటో', [r.title(lang)])),
                    // Keeps the clock readable on a photo.
                    if (DishArt.hasPhoto(r))
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: const Alignment(0, -.4),
                            colors: [Colors.black.withValues(alpha: .5), Colors.black.withValues(alpha: 0)],
                          ),
                        ),
                      )
                    else if (r.own && app.ai.canPicture(r) && app.recipe(r.id) != null)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: FilledButton.icon(
                            icon: const Icon(Icons.auto_awesome, size: 20),
                            label: Text(context.tr('Make a photo', 'ఫోటో తయారుచేయి')),
                            onPressed: _picture,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 672),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(gap, 18, gap, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(r.title(lang), style: t.displaySmall),
                      const SizedBox(height: 4),
                      Text(
                        '${minutes(context, r.minutes)}  ·  ${levelName(context, r.level)}  ·  ${cuisineName(context, r.cuisine)}',
                        style: t.bodyLarge?.copyWith(color: c.soft),
                      ),
                      if (r.note.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(r.note, style: t.bodyLarge),
                      ],
                      if (r.fromAi || r.online) ...[
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(Icons.auto_awesome, size: 18, color: c.leaf),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Made by Genie. AI can get an amount or a time wrong, so taste and check as you cook.',
                                  'జీనీ తయారు చేసింది. AI కొలతలు, సమయం తప్పు చెప్పవచ్చు. రుచి చూస్తూ, సరిచూస్తూ వండండి.',
                                ),
                                style: t.bodyMedium?.copyWith(color: c.soft),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (bad.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Panel(
                          color: c.chilliTint,
                          child: Text(
                            context.tr(
                              'This has {0}, which does not fit your allergies or diet. Do not cook it as written.',
                              'ఇందులో {0} ఉంది. ఇది మీ అలర్జీ లేదా ఆహార నియమానికి సరిపోదు. ఇలాగే వండకండి.',
                              [bad.map((i) => i.label(lang)).join(', ')],
                            ),
                            style: t.titleSmall?.copyWith(color: c.chilli),
                          ),
                        ),
                      ],
                      if (skip.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Panel(
                          child: Text(
                            context.tr(
                              'Leave out: {0}. It does not fit your diet, and the dish works without it.',
                              '{0} వేయకండి. మీ ఆహార నియమానికి సరిపోదు. లేకపోయినా వంట బాగుంటుంది.',
                              [skip.map((i) => i.label(lang)).join(', ')],
                            ),
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                      if (notes.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (f, text) in notes)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      PersonBadge(f.who, size: 32),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(text: '${f.who.name}: ', style: t.titleSmall),
                                              TextSpan(text: text),
                                            ],
                                          ),
                                          style: t.bodyMedium?.copyWith(
                                            color: f.fit == Fit.never ? c.chilli : c.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _facts(context, n),
                      Padding(
                        padding: const EdgeInsets.only(top: 26, bottom: 10),
                        // The amount goes below the title when both do not fit in one line.
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            Text(context.tr('Ingredients', 'కావలసినవి'), style: t.titleLarge),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(context.tr('for', 'మందికి'), style: t.bodyMedium?.copyWith(color: c.soft)),
                                ),
                                const SizedBox(width: 8),
                                CountStepper(
                                  value: servings,
                                  semantic: context.tr('Servings', 'ఎంతమందికి'),
                                  onChanged: (v) => setState(() => _servings = v),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Panel(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final (n, i) in usableIngs(r, app.profile).indexed) ...[
                              if (n > 0) const Divider(),
                              InkWell(
                                onTap: () => _swap(i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                  child: Row(
                                    children: [
                                      _status(context, i, missing.contains(i), st),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          i.optional
                                              ? context.tr('{0} (optional)', '{0} (ఉంటే)', [i.label(lang)])
                                              : i.label(lang),
                                          style: t.titleSmall,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(fmtQty(i.qty * k, i.unit, lang), style: t.bodyMedium),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr(
                          'Tap an ingredient to see what can replace it.',
                          'బదులుగా ఏం వాడవచ్చో చూడటానికి పదార్థాన్ని నొక్కండి.',
                        ),
                        style: t.bodySmall,
                      ),
                      if (missing.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.add_shopping_cart),
                          label: Text(
                            context.tr('Add {0} missing to list', 'లేని {0} జాబితాలో చేర్చు', [
                              missing.length,
                            ]),
                          ),
                          onPressed: () {
                            final a = context.appRead;
                            a.addToShopping(shoppingFor([(r, servings)], a.pantry, a.profile, sides: false));
                            toast(
                              context,
                              trIn(lang, 'Added to your shopping list', 'కొనాల్సిన జాబితాలో చేర్చాం'),
                            );
                          },
                        ),
                      ],
                      Heading(context.tr('Method', 'తయారీ విధానం')),
                      for (final (n, s) in steps.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${n + 1}',
                                  style: t.headlineMedium?.copyWith(color: c.leaf, height: 1.15),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.text, style: t.bodyLarge),
                                    if (s.sign.isNotEmpty) ...[const SizedBox(height: 6), StepSign(s.sign)],
                                    if (s.minutes != null || s.heat != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: StepFacts(s, time: true),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (r.tips(lang).isNotEmpty) ...[
                        Panel(
                          color: c.leafTint,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.tr('Good to know', 'తెలుసుకోండి'), style: t.titleMedium),
                              for (final s in r.tips(lang))
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(s, style: t.bodyLarge),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined, size: 20),
                            label: Text(context.tr('Plan for a day', 'ప్లాన్‌లో పెట్టు')),
                            onPressed: _planIt,
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.auto_awesome, size: 20),
                            label: Text(context.tr('Change with Genie', 'జీనీతో మార్చు')),
                            onPressed: _rework,
                          ),
                          if (!r.mine)
                            OutlinedButton.icon(
                              icon: const Icon(Icons.edit_note, size: 20),
                              label: Text(context.tr('Write my version', 'నా పద్ధతిలో రాస్తాను')),
                              onPressed: _write,
                            ),
                          // Only the free AI also writes in English, which the other languages are made from.
                          if (r.fromAi && r.notesIn.isNotEmpty && app.newDishes.server.isNotEmpty)
                            OutlinedButton.icon(
                              icon: Icon(app.offered.contains(r.id) ? Icons.check : Icons.groups_outlined, size: 20),
                              label: Text(
                                app.offered.contains(r.id)
                                    ? context.tr('Sent, thank you', 'పంపాం, ధన్యవాదాలు')
                                    : context.tr('Share with everyone', 'అందరితో పంచుకో'),
                              ),
                              onPressed: app.offered.contains(r.id) ? null : _offer,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, minWidth: 640),
            child: FilledButton.icon(
              icon: const Icon(Icons.soup_kitchen_outlined),
              label: Text(context.tr('Start cooking', 'వంట మొదలుపెట్టండి')),
              onPressed: () => go(context, CookScreen(recipe: r, servings: servings)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _status(BuildContext context, RecipeIng i, bool gone, Map<String, double> st) {
    final c = context.c;
    final have = i.staple || (st[ingKey(i.ingId, i.name)] ?? 0) > 0;
    final (icon, col, label) = gone
        ? (Icons.radio_button_unchecked, c.chilli, context.tr('Need to buy', 'కొనాలి'))
        : have
        ? (Icons.check_circle, c.leaf, context.tr('At home', 'ఇంట్లో ఉంది'))
        : (Icons.radio_button_unchecked, c.soft, context.tr('Optional', 'ఉంటే చాలు'));
    return Icon(icon, color: col, size: 22, semanticLabel: label);
  }

  Widget _facts(BuildContext context, Nutrition n) {
    final t = Theme.of(context).textTheme, c = context.c;
    Widget cell(String v, String l) => Expanded(
      child: Column(
        children: [
          Text(v, style: t.titleLarge),
          Text(
            l,
            style: t.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
    return Panel(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      child: Column(
        children: [
          Row(
            children: [
              cell('${n.kcal.round()}', 'kcal'),
              cell('${n.protein.round()} g', context.tr('protein', 'ప్రోటీన్')),
              cell('${n.carbs.round()} g', context.tr('carbs', 'కార్బ్స్')),
              cell('${n.fat.round()} g', context.tr('fat', 'కొవ్వు')),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            sideFor(r) == null
                ? context.tr('Estimates for one serving', 'ఒక్కరికి అంచనా')
                : context.tr(
                    'Estimates for one serving, without rice or roti',
                    'ఒక్కరికి అంచనా, అన్నం లేదా రొట్టె కాకుండా',
                  ),
            style: t.bodySmall?.copyWith(color: c.soft),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Day and meal picker used from a recipe.
class PlanPicker extends StatefulWidget {
  final Recipe recipe;
  final void Function(DateTime, Meal) onPick;
  const PlanPicker({super.key, required this.recipe, required this.onPick});
  @override
  State<PlanPicker> createState() => _PlanPickerState();
}

class _PlanPickerState extends State<PlanPicker> {
  int day = 0;
  late Meal meal = widget.recipe.meals.contains(Meal.dinner) ? Meal.dinner : widget.recipe.meals.first;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, today = dayOf(DateTime.now());
    final date = addDays(today, day);
    final taken = context.app.planFor(date)[meal];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Which day?', 'ఏ రోజు?'), style: t.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (var d = 0; d < 7; d++)
                ChoiceChip(
                  label: Text(dayLabel(context, addDays(today, d))),
                  selected: day == d,
                  onSelected: (_) => setState(() => day = d),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(context.tr('Which meal?', 'ఏ పూట?'), style: t.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in Meal.values)
                ChoiceChip(
                  label: Text(mealName(context, m, date)),
                  selected: meal == m,
                  onSelected: (_) => setState(() => meal = m),
                ),
            ],
          ),
          if (taken != null) ...[
            const SizedBox(height: 14),
            Text(
              context.tr('This replaces {0}.', '{0} స్థానంలో వస్తుంది.', [taken.title(context.app.lang)]),
              style: t.bodyMedium?.copyWith(color: context.c.soft),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => widget.onPick(date, meal),
            child: Text(context.tr('Add to plan', 'ప్లాన్‌లో చేర్చు')),
          ),
        ],
      ),
    );
  }
}
