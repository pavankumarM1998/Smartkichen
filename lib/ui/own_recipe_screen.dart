import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/theme.dart';
import '../core/units.dart';
import '../logic/kitchen.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../services/photos.dart';
import '../state.dart';
import 'common.dart';
import 'mic.dart';

/// Write a family recipe, or change a copy of one from the book.
class OwnRecipeScreen extends StatefulWidget {
  final Recipe? from;
  const OwnRecipeScreen({super.key, this.from});
  @override
  State<OwnRecipeScreen> createState() => _OwnRecipeScreenState();
}

const _colours = {
  DishForm.curry: 0xFFD08A2E,
  DishForm.dry: 0xFF7F9A45,
  DishForm.rice: 0xFFEBC767,
  DishForm.flat: 0xFFD9A760,
  DishForm.soup: 0xFFC4632B,
  DishForm.glass: 0xFFEAD7AE,
  DishForm.bowl: 0xFFE3BE86,
};

class _Step {
  final TextEditingController text;
  int? minutes;
  _Step([String s = '', this.minutes]) : text = TextEditingController(text: s);
}

class _OwnRecipeScreenState extends State<OwnRecipeScreen> {
  late final AppState app = context.appRead;
  late final Recipe? old = widget.from;
  late final bool editing = old?.mine ?? false;
  late final title = TextEditingController(text: old?.title(app.lang) ?? '');
  late final minutes = TextEditingController(text: '${old?.minutes ?? 30}');
  final add = TextEditingController();
  late int serves = old?.serves ?? app.profile.people;
  late Set<Meal> meals = {...?old?.meals};
  late DishForm form = old?.form ?? DishForm.curry;
  late List<RecipeIng> ings = [...?old?.ings];
  late final List<_Step> steps = old == null
      ? [_Step()]
      : [for (final s in old!.steps(app.lang)) _Step(s.full, s.minutes)];
  late String? photo = editing ? old?.photo : null;
  bool _saved = false;

  /// Everything someone can fill in, to tell whether leaving would lose work.
  String get _written => [
    title.text, minutes.text, add.text, '$serves', '$meals', form.name, photo ?? '', //
    for (final i in ings) '${i.name} ${i.qty} ${i.unit}',
    for (final s in steps) '${s.text.text} ${s.minutes}',
  ].join('\n');
  late final String _start;

  @override
  void initState() {
    super.initState();
    _start = _written;
  }

  Future<void> _leave() async {
    if (_written != _start) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(c.tr('Leave without saving?', 'సేవ్ చేయకుండా వెళ్లాలా?')),
          content: Text(c.tr('What you wrote will be lost.', 'మీరు రాసింది పోతుంది.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(c.tr('Stay', 'ఉండు'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(c.tr('Leave', 'వెళ్లు'))),
          ],
        ),
      );
      if (yes != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    if (!_saved && photo != null && photo != old?.photo) deletePhoto(photo!);
    title.dispose();
    minutes.dispose();
    add.dispose();
    for (final s in steps) {
      s.text.dispose();
    }
    super.dispose();
  }

  String _form(DishForm f) => switch (f) {
    DishForm.curry => context.tr('Curry or dal', 'కూర, పప్పు'),
    DishForm.dry => context.tr('Fry', 'వేపుడు'),
    DishForm.rice => context.tr('Rice dish', 'అన్నం వంటకం'),
    DishForm.flat => context.tr('Roti, dosa', 'రొట్టె, దోశ'),
    DishForm.soup => context.tr('Rasam, soup', 'చారు, సూప్'),
    DishForm.glass => context.tr('Drink', 'పానీయం'),
    DishForm.bowl => context.tr('Tiffin, sweet, other', 'టిఫిన్, స్వీట్, ఇతరం'),
  };

  Future<void> _photo() async {
    final from = await sheet<ImageSource>(
      context,
      (c) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(c.tr('Take a photo', 'ఫోటో తీయండి')),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(c.tr('Choose from gallery', 'గ్యాలరీ నుండి')),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (from == null) return;
    try {
      final f = await ImagePicker().pickImage(
        source: from,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 80,
      );
      if (f == null) return;
      final name = await app.addPhoto(await f.readAsBytes()), before = photo;
      if (before != null && before != old?.photo) deletePhoto(before);
      if (mounted) setState(() => photo = name);
    } catch (e) {
      debugPrint('Photo: $e');
      if (mounted) toast(context, app.tr('Could not open the camera or photos', 'కెమెరా తెరవలేకపోయాం'));
    }
  }

  void _addIngs() {
    final found = parseQuickAdd(add.text);
    if (found.isEmpty) return;
    setState(() {
      for (final p in found) {
        ings.removeWhere((i) => ingKey(i.ingId, i.name) == ingKey(p.ingId, p.name));
        ings.add(RecipeIng(p.ingId, p.name, p.qty, p.unit));
      }
      add.clear();
    });
  }

  bool get _ready =>
      title.text.trim().isNotEmpty &&
      (ings.isNotEmpty || parseQuickAdd(add.text).isNotEmpty) &&
      steps.any((s) => s.text.text.trim().isNotEmpty);

  void _save() {
    _addIngs();
    final mins = int.tryParse(minutes.text) ?? 30;
    final r = Recipe(
      id: editing ? old!.id : 'my_${newId()}',
      titles: {'en': title.text.trim()},
      cuisine: old?.cuisine ?? 'Home',
      meals: meals.isEmpty ? {Meal.lunch, Meal.dinner} : meals,
      level: old?.level ?? 1,
      prep: 0,
      cook: mins.clamp(1, 600),
      serves: serves,
      form: form,
      color: old != null && old!.form == form ? old!.color : _colours[form]!,
      ings: ings,
      stepsIn: {
        'en': [
          for (final s in steps)
            if (s.text.text.trim().isNotEmpty) RecipeStep(s.text.text.trim(), s.minutes),
        ],
      },
      mine: true,
      photo: photo,
    );
    if (editing && old!.photo != null && old!.photo != photo) deletePhoto(old!.photo!);
    _saved = true;
    app.saveOwn(r);
    Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, c = context.c, lang = context.app.lang;
    final preview = parseQuickAdd(add.text);
    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Text(s, style: t.titleLarge),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            editing ? context.tr('Edit recipe', 'వంట మార్చు') : context.tr('Your recipe', 'మీ వంట'),
          ),
          actions: [BarButton(context.tr('Save', 'సేవ్'), onPressed: _ready ? _save : null)],
        ),
        body: PageList(
          children: [
            Panel(
              padding: EdgeInsets.zero,
              onTap: _photo,
              child: SizedBox(
                height: photo == null ? 110 : 200,
                child: photo != null && photoCache[photo] != null
                    ? Image.memory(
                        photoCache[photo]!,
                        fit: BoxFit.cover,
                        semanticLabel: context.tr('Photo of the dish', 'వంట ఫోటో'),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, color: c.leaf, size: 30),
                          const SizedBox(height: 6),
                          Text(context.tr('Add a photo', 'ఫోటో పెట్టండి'), style: t.titleSmall),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: title,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.tr('Name of the dish', 'వంట పేరు'),
                hintText: context.tr("Grandmother's mango dal", 'అమ్మమ్మ మామిడికాయ పప్పు'),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text(context.tr('Serves', 'ఎంతమందికి'), style: t.titleSmall)),
                CountStepper(
                  value: serves,
                  semantic: context.tr('Serves', 'ఎంతమందికి'),
                  onChanged: (v) => setState(() => serves = v),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: Text(context.tr('Minutes in all', 'మొత్తం నిమిషాలు'), style: t.titleSmall)),
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: minutes,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            label(context.tr('What is it?', 'ఏ రకం?')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final f in DishForm.values)
                  ChoiceChip(
                    label: Text(_form(f)),
                    selected: form == f,
                    onSelected: (_) => setState(() => form = f),
                  ),
              ],
            ),
            label(context.tr('When do you eat it?', 'ఎప్పుడు తింటారు?')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in Meal.values)
                  FilterChip(
                    label: Text(mealName(context, m)),
                    selected: meals.contains(m),
                    onSelected: (v) => setState(() => v ? meals.add(m) : meals.remove(m)),
                  ),
              ],
            ),
            label(context.tr('Ingredients', 'కావలసినవి')),
            if (ings.isNotEmpty)
              Panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (n, i) in ings.indexed) ...[
                      if (n > 0) const Divider(),
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                i.optional
                                    ? context.tr('{0} (optional)', '{0} (ఉంటే)', [i.label(lang)])
                                    : i.label(lang),
                                style: t.titleSmall,
                              ),
                            ),
                            Text(fmtQty(i.qty, i.unit, lang), style: t.bodyMedium),
                            IconButton(
                              tooltip: context.tr('Remove', 'తీసేయి'),
                              icon: Icon(Icons.close, size: 20, color: c.soft),
                              onPressed: () => setState(() => ings.removeAt(n)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: add,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _addIngs(),
              decoration: InputDecoration(
                hintText: context.tr(
                  '1 cup rice, 2 onions, 1 tsp salt',
                  '1 కప్పు బియ్యం, 2 ఉల్లిపాయలు, 1 స్పూన్ ఉప్పు',
                ),
              ),
            ),
            const SizedBox(height: 8),
            MicBar(
              hint: context.tr('Say the ingredients with amounts', 'పదార్థాలు, కొలతలు చెప్పండి'),
              onText: (s, last) => setState(() {
                add.text = s;
                if (last) _addIngs();
              }),
            ),
            if (preview.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.tonal(
                  onPressed: _addIngs,
                  child: Text(
                    context.tr('Add {0}', '{0} చేర్చు', [
                      preview
                          .map((p) => '${p.ing?.name(lang) ?? p.name} ${fmtQty(p.qty, p.unit, lang)}')
                          .join(', '),
                    ]),
                  ),
                ),
              ),
            label(context.tr('Method', 'తయారీ విధానం')),
            for (final (n, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: s.text,
                      minLines: 2,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(labelText: context.tr('Step {0}', 'దశ {0}', [n + 1])),
                    ),
                    Row(
                      children: [
                        TextButton.icon(
                          icon: const Icon(Icons.timer_outlined, size: 20),
                          label: Text(
                            s.minutes == null
                                ? context.tr('Add a timer', 'టైమర్ పెట్టు')
                                : context.tr('{0} min', '{0} ని.', [s.minutes]),
                          ),
                          onPressed: () => _timer(s),
                        ),
                        const Spacer(),
                        if (steps.length > 1)
                          IconButton(
                            tooltip: context.tr('Remove step {0}', 'దశ {0} తీసేయి', [n + 1]),
                            icon: Icon(Icons.close, size: 20, color: c.soft),
                            onPressed: () => setState(() => steps.removeAt(n).text.dispose()),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: Text(context.tr('Add a step', 'ఇంకో దశ')),
              onPressed: () => setState(() => steps.add(_Step())),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _ready ? _save : null,
              child: Text(context.tr('Save recipe', 'వంట సేవ్ చేయి')),
            ),
            if (!_ready)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.tr(
                    'A name, one ingredient and one step are enough.',
                    'పేరు, ఒక పదార్థం, ఒక దశ ఉంటే చాలు.',
                  ),
                  style: t.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _timer(_Step s) async {
    final v = await sheet<int>(
      context,
      (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.tr('How long?', 'ఎంతసేపు?'), style: Theme.of(c).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in const [2, 3, 5, 8, 10, 12, 15, 20, 30, 45, 60])
                  ChoiceChip(
                    label: Text(c.tr('{0} min', '{0} ని.', [m])),
                    selected: s.minutes == m,
                    onSelected: (_) => Navigator.pop(c, m),
                  ),
                if (s.minutes != null)
                  ActionChip(
                    label: Text(c.tr('No timer', 'టైమర్ వద్దు')),
                    onPressed: () => Navigator.pop(c, 0),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (v != null) setState(() => s.minutes = v == 0 ? null : v);
  }
}
