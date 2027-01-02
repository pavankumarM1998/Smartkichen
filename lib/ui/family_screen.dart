import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/ingredients.dart';
import '../logic/kitchen.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';

/// Everyone at home who needs something different from the household rules.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, t = Theme.of(context).textTheme, c = context.c;
    final left = _suitCount(app);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Each person', 'ఒక్కొక్కరి అవసరాలు'))),
      body: PageList(
        children: [
          Text(
            context.tr(
              'Add only people who need something different. Every planned dish then suits all of them, and each recipe says what to change for whom.',
              'వేరే ఆహారం కావాల్సిన వారిని మాత్రమే చేర్చండి. ప్లాన్‌లోని ప్రతి వంటా అందరికీ సరిపోతుంది. ఎవరికి ఏం మార్చాలో ప్రతి వంటలో ఉంటుంది.',
            ),
            style: t.bodyLarge?.copyWith(color: c.soft),
          ),
          const SizedBox(height: 16),
          for (final f in p.family)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () => go(context, PersonScreen(person: f)),
                child: Row(
                  children: [
                    PersonBadge(f),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.name, style: t.titleMedium),
                          Text(personSummary(context, f), style: t.bodySmall),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: c.soft),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          FilledButton.icon(
            icon: const Icon(Icons.person_add_alt),
            label: Text(context.tr('Add a person', 'ఒకరిని చేర్చండి')),
            onPressed: () => go(context, const PersonScreen()),
          ),
          if (p.family.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              context.tr('Dishes that suit everyone: {0}', 'అందరికీ సరిపోయే వంటలు: {0}', [left]),
              style: t.titleSmall,
            ),
            if (left < 25)
              Text(
                context.tr(
                  'That is a short list, so the plan will repeat. In the Cook tab you can also look for one person at a time.',
                  'ఇవి తక్కువ, కాబట్టి ప్లాన్‌లో వంటలు మళ్ళీ వస్తాయి. వంటలు ట్యాబ్‌లో ఒక్కొక్కరికి విడిగా కూడా చూడవచ్చు.',
                ),
                style: t.bodySmall,
              ),
          ],
          Heading(context.tr('Nobody at home eats', 'ఇంట్లో ఎవరూ తిననివి')),
          AvoidPicker(
            avoid: p.avoid,
            onChanged: (v) => context.appRead.setProfile(p.copyWith(avoid: v)),
          ),
        ],
      ),
    );
  }

  static int _suitCount(AppState app) => app.recipes.where((r) => suitable(r, app.profile)).length;
}

class PersonBadge extends StatelessWidget {
  final Person who;
  final double size;
  const PersonBadge(this.who, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: size / 2,
      backgroundColor: context.c.leafTint,
      child: who.child
          ? Icon(Icons.child_care, color: context.c.leaf, size: size * .55)
          : Text(
              who.name.characters.firstOrNull?.toUpperCase() ?? '?',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: context.c.leaf),
            ),
    ),
  );
}

String personSummary(BuildContext c, Person f) {
  final parts = [
    if (f.child) c.tr('Child', 'పిల్లలు'),
    if (f.diet != null) dietName(c, f.diet!),
    if (f.health != HealthMode.none) healthName(c, f.health),
    if (f.allergies.isNotEmpty)
      c.tr('Allergic to {0}', 'అలర్జీ: {0}', [f.allergies.map((a) => allergyName(c, a)).join(', ')]),
    if (f.avoid.isNotEmpty)
      c.tr('No {0}', '{0} తినరు', [f.avoid.map((i) => ingredients[i]!.name(c.app.lang).toLowerCase()).join(', ')]),
  ];
  return parts.isEmpty ? c.tr('Eats what everyone eats', 'అందరూ తినేదే తింటారు') : parts.join(' · ');
}

class PersonScreen extends StatefulWidget {
  final Person? person;
  const PersonScreen({super.key, this.person});
  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  late final name = TextEditingController(text: widget.person?.name ?? '');
  late bool child = widget.person?.child ?? false;
  late Diet? diet = widget.person?.diet;
  late HealthMode health = widget.person?.health ?? HealthMode.none;
  late Set<String> allergies = {...?widget.person?.allergies};
  late Set<String> avoid = {...?widget.person?.avoid};

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _save() {
    final app = context.appRead, p = app.profile;
    final n = Person(
      id: widget.person?.id,
      name: name.text.trim(),
      child: child,
      diet: diet,
      health: health,
      allergies: allergies,
      avoid: avoid,
    );
    final known = p.family.any((f) => f.id == n.id);
    app.setProfile(
      p.copyWith(family: known ? [for (final f in p.family) f.id == n.id ? n : f] : [...p.family, n]),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(s, style: t.titleMedium),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.person?.name ?? context.tr('Add a person', 'ఒకరిని చేర్చండి')),
        actions: [
          if (widget.person != null)
            IconButton(
              tooltip: context.tr('Remove', 'తీసేయి'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                final app = context.appRead, before = app.profile, outer = Navigator.of(context).context;
                app.setProfile(
                  before.copyWith(
                    family: [
                      for (final f in before.family)
                        if (f.id != widget.person!.id) f,
                    ],
                  ),
                );
                Navigator.pop(context);
                toast(
                  outer,
                  app.tr('{0} removed', '{0} తీసేశాం', [widget.person!.name]),
                  action: app.tr('Undo', 'వెనక్కి'),
                  onAction: () => app.setProfile(app.profile.copyWith(family: before.family)),
                );
              },
            ),
        ],
      ),
      body: PageList(
        children: [
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: context.tr('Name', 'పేరు'),
              hintText: context.tr('Grandmother', 'అమ్మమ్మ'),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: child,
            onChanged: (v) => setState(() => child = v),
            title: Text(context.tr('A child', 'పిల్లలు'), style: t.titleSmall),
            subtitle: Text(
              context.tr('Hot dishes come up less often', 'కారం ఎక్కువ ఉన్న వంటలు తక్కువగా వస్తాయి'),
            ),
          ),
          label(context.tr('What they eat', 'ఏం తింటారు')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: Text(context.tr('Same as everyone', 'అందరిలాగే')),
                selected: diet == null,
                onSelected: (_) => setState(() => diet = null),
              ),
              for (final d in Diet.values)
                if (d != Diet.everything)
                  ChoiceChip(
                    label: Text(dietName(context, d)),
                    selected: diet == d,
                    onSelected: (_) => setState(() => diet = d),
                  ),
            ],
          ),
          label(context.tr('Never eats', 'అసలు తిననివి')),
          AvoidPicker(avoid: avoid, onChanged: (v) => setState(() => avoid = v)),
          label(context.tr('Health', 'ఆరోగ్యం')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final h in HealthMode.values)
                ChoiceChip(
                  label: Text(healthName(context, h)),
                  selected: health == h,
                  onSelected: (_) => setState(() => health = h),
                ),
            ],
          ),
          label(context.tr('Allergies', 'అలర్జీలు')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final a in allergens)
                FilterChip(
                  label: Text(allergyName(context, a)),
                  selected: allergies.contains(a),
                  onSelected: (v) => setState(() => v ? allergies.add(a) : allergies.remove(a)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            context.tr(
              'Health hints use estimated nutrition and are not medical advice.',
              'ఆరోగ్య సూచనలు అంచనా పోషక విలువల మీద ఆధారపడినవి. ఇవి వైద్య సలహా కాదు.',
            ),
            style: t.bodySmall,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: name.text.trim().isEmpty ? null : _save,
            child: Text(context.tr('Save', 'సేవ్')),
          ),
        ],
      ),
    );
  }
}

/// Common "never eats" foods as chips, plus a search for anything else.
class AvoidPicker extends StatelessWidget {
  final Set<String> avoid;
  final ValueChanged<Set<String>> onChanged;
  const AvoidPicker({super.key, required this.avoid, required this.onChanged});

  static const common = ['pork', 'mutton', 'onion', 'garlic', 'brinjal', 'mushroom', 'bitter_gourd'];

  @override
  Widget build(BuildContext context) {
    final lang = context.app.lang;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final id in {...common, ...avoid})
          FilterChip(
            label: Text(ingredients[id]!.name(lang)),
            selected: avoid.contains(id),
            onSelected: (v) => onChanged(v ? {...avoid, id} : ({...avoid}..remove(id))),
          ),
        ActionChip(
          avatar: Icon(Icons.search, size: 18, color: context.c.leaf),
          label: Text(context.tr('Another food', 'వేరేది')),
          onPressed: () async {
            final i = await pickIngredient(context);
            if (i != null) onChanged({...avoid, i.id});
          },
        ),
      ],
    );
  }
}

/// Search box over the whole catalogue.
Future<Ing?> pickIngredient(BuildContext context) => sheet<Ing>(context, (_) => const _IngredientSearch());

class _IngredientSearch extends StatefulWidget {
  const _IngredientSearch();
  @override
  State<_IngredientSearch> createState() => _IngredientSearchState();
}

class _IngredientSearchState extends State<_IngredientSearch> {
  final text = TextEditingController();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.app.lang;
    final hits = [
      for (final i in text.text.trim().isEmpty ? ingredients.values : searchIngredients(text.text))
        if (!i.tags.contains('cooked')) i,
    ].take(24);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: text,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr('Search an ingredient', 'పదార్థం వెతకండి'),
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final i in hits)
                    ActionChip(label: Text(i.name(lang)), onPressed: () => Navigator.pop(context, i)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
