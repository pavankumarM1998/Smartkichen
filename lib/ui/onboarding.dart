import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/ingredients.dart';
import '../logic/kitchen.dart';
import '../logic/quick_add.dart';

import '../state.dart';
import 'common.dart';
import 'settings_screen.dart';

/// Three short steps: language, household, what is at home.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int step = 0;
  final picked = <String>{};
  final scroll = ScrollController();

  static const common = [
    'onion',
    'tomato',
    'potato',
    'green_chilli',
    'ginger',
    'garlic',
    'curry_leaf',
    'coriander',
    'carrot',
    'brinjal', //
    'okra',
    'spinach',
    'milk',
    'curd',
    'ghee',
    'paneer',
    'egg',
    'rice',
    'atta',
    'rava',
    'poha',
    'besan',
    'oats',
    'toor', 'moong', 'chana_dal', 'urad', 'chickpea', 'green_moong', 'tamarind', 'red_chilli', 'garam_masala',
    'peanut', 'cashew', 'jaggery', 'sugar', 'lemon', 'banana', 'coconut', 'chicken', 'fish',
  ];

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void _to(int s) {
    setState(() => step = s);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void _done() {
    final app = context.appRead;
    app.addToPantry([
      for (final id in picked)
        Parsed(id, ingredients[id]!.en, usualQty(ingredients[id]!), ingredients[id]!.unit),
    ]);
    app.setProfile(app.profile.copyWith(onboarded: true));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c, p = app.profile;
    final body = switch (step) {
      0 => [
        const SizedBox(height: 4),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            // The corners follow the rounded shape of the picture itself.
            child: LayoutBuilder(
              builder: (context, box) => ClipRRect(
                borderRadius: BorderRadius.circular(box.maxWidth * .235),
                child: Image.asset(
                  'assets/brand/poster.webp',
                  semanticLabel: 'CookGenie',
                  width: box.maxWidth,
                  height: box.maxWidth,
                  cacheWidth: (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, 1080),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SizedBox(height: 6),
        Text(
          context.tr('Tell it what is in your kitchen. It tells you what to cook, and what to use before it goes bad.', 'మీ వంటింట్లో ఏముందో చెప్పండి. ఏం వండవచ్చో, ఏది ముందు వాడాలో ఇది చెబుతుంది.'),
          style: t.bodyLarge?.copyWith(fontSize: 19),
        ),
        const SizedBox(height: 26),
        LanguageChoice(profile: p, onChanged: app.setProfile),
      ],
      1 => [
        const SizedBox(height: 8),
        Text(context.tr('Who eats at home?', 'ఇంట్లో ఎవరెవరు?'), style: t.displaySmall),
        const SizedBox(height: 18),
        HouseholdForm(profile: p, onChanged: app.setProfile),
      ],
      _ => [
        const SizedBox(height: 8),
        Text(context.tr('What do you have now?', 'ఇప్పుడు ఇంట్లో ఏమున్నాయి?'), style: t.displaySmall),
        const SizedBox(height: 6),
        Text(
          context.tr('Tap what you have. Amounts are guessed and you can change them later. Salt, oil and basic spices are taken as always at home.', 'ఉన్నవి నొక్కండి. కొలతలు అంచనా మాత్రమే, తర్వాత మార్చవచ్చు. ఉప్పు, నూనె, పోపు దినుసులు ఎప్పుడూ ఉంటాయనుకుంటాం.'),
          style: t.bodyLarge?.copyWith(color: c.soft),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final id in common)
              if (!dietBlocks(ingredients[id], p) && !allergic(ingredients[id], p))
                FilterChip(
                  label: Text(ingredients[id]!.name(p.lang)),
                  selected: picked.contains(id),
                  onSelected: (v) => setState(() => v ? picked.add(id) : picked.remove(id)),
                ),
          ],
        ),
      ],
    };
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) _to(step - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: PageList(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: body,
          ),
        ),
        bottomNavigationBar: BottomBar(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Row(
                children: [
                  if (step > 0)
                    TextButton(onPressed: () => _to(step - 1), child: Text(context.tr('Back', 'వెనక్కి'))),
                  if (step > 0) const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: step < 2 ? () => _to(step + 1) : _done,
                      child: Text(
                        step < 2
                            ? context.tr('Continue', 'కొనసాగించు')
                            : picked.isEmpty
                            ? context.tr('Skip for now', 'తర్వాత చేర్చుతాను')
                            : context.tr('Start with {0} items', '{0} సరుకులతో మొదలుపెట్టు', [picked.length]),
                      ),
                    ),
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
