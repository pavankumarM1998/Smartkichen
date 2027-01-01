import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../logic/kitchen.dart';
import '../logic/voice_commands.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'leftovers.dart';

/// Hands-busy mode: one step at a time in large type, read aloud, with the
/// screen kept on and timers that keep running while you move between steps.
class CookScreen extends StatefulWidget {
  final Recipe recipe;
  final int servings;
  const CookScreen({super.key, required this.recipe, required this.servings});
  @override
  State<CookScreen> createState() => _CookScreenState();
}

class _KitchenTimer {
  final int step;
  DateTime ends;
  bool rung = false;
  _KitchenTimer(this.step, this.ends);
  Duration get left => ends.difference(DateTime.now());
}

class _CookScreenState extends State<CookScreen> {
  late final pages = PageController();
  late final AppState app = context.appRead;
  late final steps = widget.recipe.steps(app.lang);

  /// What each step needs from the ingredient list.
  late final uses = stepIngs(widget.recipe, usableIngs(widget.recipe, app.profile));
  final timers = <int, _KitchenTimer>{};
  Timer? _tick;
  int at = 0;
  late bool voice = app.profile.voice;
  bool _warned = false;

  /// Listening for "next", "repeat" and so on.
  late bool hands = app.profile.handsFree;

  /// Counts what was said, so that only the newest sentence starts listening
  /// again when it ends.
  int _turn = 0;

  /// Never listens while the phone is locked or another app is in front.
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        _turn++;
        app.ears.stop();
      },
      onShow: () {
        if (hands) _listen(++_turn);
      },
    );
    WakelockPlus.enable().catchError((_) {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  @override
  void dispose() {
    _life.dispose();
    _tick?.cancel();
    timers.keys.forEach(app.reminders.cancelTimer);
    pages.dispose();
    app.voice.stop();
    app.ears.stop();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  Future<void> _say([String? text]) async {
    if (!mounted) return;
    final turn = ++_turn;
    // The phone would hear itself.
    if (hands) await app.ears.stop();
    if (voice) {
      final ok = await app.voice.speak(text ?? steps[at].full, app.lang);
      if (!ok && !_warned && mounted) {
        setState(() {
          _warned = true;
          voice = false;
        });
      }
    }
    if (hands && mounted && turn == _turn) _listen(turn);
  }

  Future<void> _listen(int turn) async {
    var acted = false;
    final since = DateTime.now();
    final ok = await app.ears.listen(
      app.profile.speakLang.isEmpty ? app.lang : app.profile.speakLang,
      (text, last) {
        final said = commandIn(text, last: last);
        if (said == null || acted || !mounted) return;
        acted = true;
        app.ears.stop();
        _obey(said);
      },
      () {
        if (acted || !mounted || !hands || turn != _turn) return;
        // A phone that gives up at once would otherwise be asked in a tight loop.
        final wait = DateTime.now().difference(since).inSeconds < 1 ? 2000 : 250;
        Future.delayed(Duration(milliseconds: wait), () {
          if (mounted && hands && turn == _turn) _listen(turn);
        });
      },
      command: true,
    );
    if (ok || !mounted || turn != _turn) return;
    setState(() => hands = false);
    toast(
      context,
      kIsWeb
          ? app.tr('Could not listen. Allow the microphone for this site, or try Chrome or Edge.', 'వినలేకపోయాం. ఈ సైట్‌కు మైక్ అనుమతి ఇవ్వండి, లేదా Chrome, Edge లో ప్రయత్నించండి.')
          : app.tr(
        'Could not listen. Allow the microphone for CookGenie in phone settings.',
        'వినలేకపోయాం. ఫోన్ సెట్టింగ్స్‌లో CookGenie కి మైక్ అనుమతి ఇవ్వండి.',
      ),
    );
  }

  /// The list of ingredients that is open now, if any.
  Object? _list;

  Future<void> _showIngredients() async {
    final list = _list = Object();
    await sheet<void>(context, _ingredients);
    if (_list == list) _list = null;
  }

  void _obey(Say said) {
    HapticFeedback.selectionClick();
    if (_list != null) {
      _list = null;
      Navigator.pop(context);
    }
    switch (said) {
      case Say.next:
        at == steps.length - 1 ? _finish() : _go(at + 1);
      case Say.back:
        at == 0 ? _say() : _go(at - 1);
      case Say.repeat:
        _say();
      case Say.timer:
        if (steps[at].minutes == null) {
          final none = app.tr('This step has no timer.', 'ఈ దశకు టైమర్ లేదు.');
          if (!voice) toast(context, none);
          _say(none);
        } else {
          _start(at);
          _say(app.tr('Timer set for {0} minutes.', '{0} నిమిషాల టైమర్ పెట్టాం.', [steps[at].minutes]));
        }
      case Say.ingredients when !voice:
        _showIngredients();
        _say();
      case Say.ingredients:
        final r = widget.recipe;
        _say(
          [
            for (final i in usableIngs(r, app.profile))
              '${i.label(app.lang)} ${fmtQty(i.qty * widget.servings / r.serves, i.unit, app.lang)}',
          ].join(', '),
        );
      case Say.finish:
        _finish();
    }
  }

  void _toggleHands() {
    setState(() => hands = !hands);
    app.setProfile(app.profile.copyWith(handsFree: hands));
    if (hands) {
      _listen(++_turn);
    } else {
      _turn++;
      app.ears.stop();
    }
  }

  void _start(int step) {
    final timer = timers[step] = _KitchenTimer(
      step,
      DateTime.now().add(Duration(minutes: steps[step].minutes!)),
    );
    _schedule(timer);
    _tick ??= Timer.periodic(const Duration(milliseconds: 500), (_) => _check());
    setState(() {});
  }

  bool _toldLate = false;

  Future<void> _schedule(_KitchenTimer timer) async {
    final exact = await app.reminders.scheduleTimer(timer.step, timer.ends, _doneText(timer.step));
    if (exact || _toldLate || !mounted) return;
    _toldLate = true;
    toast(
      context,
      app.tr(
        'If you leave this screen, the timer may ring a few minutes late.',
        'ఈ స్క్రీన్ వదిలి వెళ్తే టైమర్ కొన్ని నిమిషాలు ఆలస్యంగా మోగవచ్చు.',
      ),
      action: app.tr('Fix this', 'సరిచేయి'),
      onAction: () async {
        if (!await app.reminders.askExact()) return;
        for (final t in timers.values) {
          if (!t.rung) app.reminders.scheduleTimer(t.step, t.ends, _doneText(t.step));
        }
      },
    );
  }

  String _doneText(int step) =>
      trIn(app.lang, 'Timer for step {0} is done.', 'దశ {0} టైమర్ పూర్తయింది.', [step + 1]);

  void _check() {
    for (final t in timers.values) {
      if (!t.rung && t.left <= Duration.zero) {
        t.rung = true;
        HapticFeedback.vibrate();
        SystemSound.play(SystemSoundType.alert);
        app.reminders.ringTimer(t.step, _doneText(t.step));
        _say(_doneText(t.step));
      }
    }
    if (mounted) setState(() {});
  }

  void _go(int to) => pages.animateToPage(
    to,
    duration: MediaQuery.of(context).disableAnimations
        ? const Duration(milliseconds: 1)
        : const Duration(milliseconds: 260),
    curve: Curves.easeOut,
  );

  Future<void> _finish() async {
    final turn = ++_turn;
    app.voice.stop();
    app.ears.stop();
    final done = await sheet<bool>(context, (_) => _DoneSheet(widget.recipe, widget.servings));
    if (!mounted) return;
    if (done == true) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else if (hands && turn == _turn) {
      _listen(turn);
    }
  }

  String _clock(Duration d) {
    if (d.isNegative) return '0:00';
    final s = d.inSeconds;
    final m = s ~/ 60;
    return m >= 60
        ? '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}'
        : '$m:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme;
    final last = at == steps.length - 1;
    final elsewhere = [
      for (final x in timers.values)
        if (x.step != at) x,
    ];
    final two = context.two;
    final page = Scaffold(
      backgroundColor: c.surface,
      // A quiet bar here, so the step stands out.
      appBar: AppBar(
        backgroundColor: c.surface,
        foregroundColor: c.ink,
        titleTextStyle: Theme.of(context).textTheme.titleLarge,
        title: Text(widget.recipe.title(app.lang), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: hands
                ? context.tr('Stop listening', 'వినడం ఆపు')
                : context.tr('Hands-free cooking', 'చేతులు వాడకుండా వంట'),
            isSelected: hands,
            color: hands ? c.leaf : null,
            icon: Icon(hands ? Icons.mic : Icons.mic_off_outlined),
            onPressed: _toggleHands,
          ),
          if (!two)
            IconButton(
              tooltip: context.tr('Ingredients', 'కావలసినవి'),
              icon: const Icon(Icons.list_alt),
              onPressed: _showIngredients,
            ),
          IconButton(
            tooltip: voice
                ? context.tr('Turn voice off', 'వాయిస్ ఆపు')
                : context.tr('Turn voice on', 'వాయిస్ ఆన్'),
            icon: Icon(voice ? Icons.volume_up : Icons.volume_off),
            onPressed: () {
              setState(() => voice = !voice);
              if (voice) {
                _say();
              } else {
                app.voice.stop();
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gap),
              child: Row(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Expanded(
                      child: Container(
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: i <= at ? c.leaf : c.line,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_warned && !voice)
              Padding(
                padding: const EdgeInsets.fromLTRB(gap, 10, gap, 0),
                child: Text(
                  kIsWeb
                      ? context.tr('This browser has no voice for this language, so the steps are not read aloud.', 'ఈ బ్రౌజర్‌లో ఈ భాషకు వాయిస్ లేదు. అందుకే దశలు చదివి వినిపించడం లేదు.')
                      : context.tr('This phone has no voice for reading aloud. Add one under Text-to-speech in phone settings.', 'ఈ ఫోన్‌లో తెలుగు వాయిస్ లేదు. ఫోన్ సెట్టింగ్స్‌లో Text-to-speech లో తెలుగు డౌన్‌లోడ్ చేయండి.'),
                  style: t.bodySmall,
                ),
              ),
            if (hands)
              Padding(
                padding: const EdgeInsets.fromLTRB(gap, 10, gap, 0),
                child: Text(
                  context.tr('Say “next”, “repeat”, “timer” or “ingredients”', '“తర్వాత”, “మళ్ళీ”, “టైమర్” లేదా “కావలసినవి” అని చెప్పండి'),
                  style: t.titleSmall?.copyWith(color: c.leaf),
                  textAlign: TextAlign.center,
                ),
              ),
            if (elsewhere.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(gap, 10, gap, 0),
                child: Row(
                  children: [
                    for (final x in elsewhere)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          backgroundColor: x.rung ? c.chilliTint : null,
                          avatar: Icon(Icons.timer_outlined, size: 18, color: x.rung ? c.chilli : c.leaf),
                          label: Text(
                            x.rung
                                ? context.tr('Step {0} is done', 'దశ {0} అయింది', [x.step + 1])
                                : context.tr('Step {0}: {1}', 'దశ {0}: {1}', [x.step + 1, _clock(x.left)]),
                          ),
                          onPressed: () => _go(x.step),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: pages,
                      itemCount: steps.length,
                      onPageChanged: (i) {
                        setState(() => at = i);
                        _say();
                      },
                      itemBuilder: (context, i) {
                        final s = steps[i], timer = timers[i];
                        return Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr('Step {0} of {1}', '{1} లో {0}వ దశ', [i + 1, steps.length]),
                                    style: t.titleMedium?.copyWith(color: c.leaf),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    s.text,
                                    style: t.titleLarge?.copyWith(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w600,
                                      height: 1.42,
                                    ),
                                  ),
                                  if (uses[i].isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final g in uses[i])
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: c.leafTint,
                                              borderRadius: BorderRadius.circular(18),
                                            ),
                                            child: Text(_amount(g), style: t.titleSmall),
                                          ),
                                      ],
                                    ),
                                  ],
                                  if (s.sign.isNotEmpty) ...[
                                    const SizedBox(height: 18),
                                    StepSign(s.sign, large: true),
                                  ],
                                  if (s.heat != null) ...[const SizedBox(height: 18), StepFacts(s)],
                                  if (s.minutes != null) ...[
                                    const SizedBox(height: 22),
                                    if (timer == null)
                                      OutlinedButton.icon(
                                        icon: const Icon(Icons.timer_outlined),
                                        label: Text(
                                          context.tr('Start {0} min timer', '{0} నిమిషాల టైమర్', [s.minutes]),
                                        ),
                                        onPressed: () => _start(i),
                                      )
                                    else
                                      Row(
                                        children: [
                                          Text(
                                            timer.rung
                                                ? context.tr('Time is up', 'సమయం అయింది')
                                                : _clock(timer.left),
                                            style: t.displaySmall?.copyWith(
                                              color: timer.rung ? c.chilli : c.ink,
                                              fontFeatures: const [FontFeature.tabularFigures()],
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          TextButton(
                                            onPressed: () => setState(() {
                                              final base = timer.left.isNegative ? DateTime.now() : timer.ends;
                                              timer.ends = base.add(const Duration(minutes: 1));
                                              timer.rung = false;
                                              _schedule(timer);
                                            }),
                                            child: Text(context.tr('+1 min', '+1 ని.')),
                                          ),
                                          IconButton(
                                            tooltip: context.tr('Remove timer', 'టైమర్ తీసేయి'),
                                            icon: const Icon(Icons.close),
                                            onPressed: () {
                                              app.reminders.cancelTimer(i);
                                              setState(() => timers.remove(i));
                                            },
                                          ),
                                        ],
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // No need to ask for the list where it fits beside the step.
                  if (two)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 16, 24, 8),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: 340,
                          child: Panel(
                            color: c.bg,
                            padding: const EdgeInsets.only(top: 20),
                            child: _ingredients(context),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(gap, 8, gap, gap) +
                  (two ? context.sides(middle: true) : EdgeInsets.zero),
              child: Row(
                children: [
                  IconButton.outlined(
                    tooltip: context.tr('Previous step', 'ముందు దశ'),
                    iconSize: 30,
                    padding: const EdgeInsets.all(14),
                    onPressed: at == 0 ? null : () => _go(at - 1),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 10),
                  IconButton.outlined(
                    tooltip: context.tr('Read again', 'మళ్ళీ చదువు'),
                    iconSize: 30,
                    padding: const EdgeInsets.all(14),
                    onPressed: () {
                      if (!voice) setState(() => voice = true);
                      _say();
                    },
                    icon: const Icon(Icons.replay),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 60)),
                      onPressed: last ? _finish : () => _go(at + 1),
                      child: Text(last ? context.tr('Finish', 'పూర్తయింది') : context.tr('Next', 'తర్వాత')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    // The arrow keys turn the pages.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (!last) _go(at + 1);
        },
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (at > 0) _go(at - 1);
        },
      },
      child: Focus(autofocus: true, child: page),
    );
  }

  /// "Onion 2". What goes in at several steps is shown with its whole amount.
  String _amount((RecipeIng, bool) g) {
    final (i, shared) = g;
    final q = fmtQty(i.qty * widget.servings / widget.recipe.serves, i.unit, app.lang);
    return shared
        ? app.tr('{0}: {1} in all', '{0}: మొత్తం {1}', [i.label(app.lang), q])
        : '${i.label(app.lang)}: $q';
  }

  Widget _ingredients(BuildContext context) {
    final t = Theme.of(context).textTheme, r = widget.recipe;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(context.tr('For {0}', '{0} మందికి', [widget.servings]), style: t.headlineMedium),
        const SizedBox(height: 8),
        for (final i in usableIngs(r, app.profile))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Expanded(child: Text(i.label(app.lang), style: t.bodyLarge)),
                Text(fmtQty(i.qty * widget.servings / r.serves, i.unit, app.lang), style: t.titleMedium),
              ],
            ),
          ),
      ],
    );
  }
}

class _DoneSheet extends StatefulWidget {
  final Recipe recipe;
  final int servings;
  const _DoneSheet(this.recipe, this.servings);
  @override
  State<_DoneSheet> createState() => _DoneSheetState();
}

class _DoneSheetState extends State<_DoneSheet> {
  int stars = 0;
  bool take = true, over = false;
  Map<String, int> left = {'dish': 1};

  /// Plates I ate. People who keep a diary get one plate filled in.
  late double mine = context.appRead.diary.isEmpty && context.appRead.profile.kcalGoal == 0 ? 0 : 1;
  late bool side = sideFor(widget.recipe) != null && !context.appRead.today.fasting;

  Eaten? _ate(AppState app) {
    if (mine == 0) return null;
    final r = widget.recipe, extra = side ? sideFor(r) : null;
    var n = perServing(r);
    if (extra != null) n = n.plus(sideNutrition(r));
    final name = extra == null
        ? r.title(app.lang)
        : app.tr('{0} with {1}', '{0}, {1}', [
            r.title(app.lang),
            extra.ingId == 'rice' ? app.tr('rice', 'అన్నం') : app.tr('roti', 'రొట్టె'),
          ]);
    return Eaten(DateTime.now(), name, n.times(mine));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final d = deduct(widget.recipe, widget.servings.toDouble(), app.pantry, app.profile, DateTime.now(), side: side);
    final saved = d.rescued
        .map((e) => app.pantry.firstWhere((p) => p.name == e.label).label(app.lang))
        .toSet();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Well cooked!', 'వంట అదిరింది!'), style: t.headlineMedium),
          if (saved.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              context.tr('You used {0} just before it went bad.', '{1} పాడయ్యే ముందే వాడేశారు.', [saved.join(', ').toLowerCase(), saved.join(', ')]),
              style: t.bodyLarge?.copyWith(color: c.leaf),
            ),
          ],
          const SizedBox(height: 14),
          Text(context.tr('How was it?', 'ఎలా ఉంది?'), style: t.titleMedium),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: context.tr('{0} of 5', '5 లో {0}', [i]),
                  iconSize: 36,
                  color: i <= stars ? c.turmeric : c.soft,
                  icon: Icon(i <= stars ? Icons.star_rounded : Icons.star_outline_rounded),
                  onPressed: () => setState(() => stars = i),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: take,
            onChanged: (v) => setState(() => take = v),
            title: Text(
              context.tr('Take the ingredients out of my pantry', 'వాడిన సరుకులు తగ్గించు'),
              style: t.titleSmall,
            ),
          ),
          if (sideFor(widget.recipe) != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: side,
              onChanged: (v) => setState(() => side = v),
              title: Text(
                context.tr('Eaten with rice or roti', 'అన్నం లేదా రొట్టెతో తిన్నాం'),
                style: t.titleSmall,
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: over,
            onChanged: (v) => setState(() => over = v),
            title: Text(context.tr('Some is left over', 'కొంచెం మిగిలింది'), style: t.titleSmall),
          ),
          if (over)
            LeftoverPicker(recipe: widget.recipe, value: left, onChanged: (v) => setState(() => left = v)),
          const SizedBox(height: 12),
          Text(context.tr('How much did you eat?', 'మీరు ఎంత తిన్నారు?'), style: t.titleSmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (v, name) in [
                (0.0, context.tr('Do not note it', 'రాయవద్దు')),
                (.5, context.tr('Half a plate', 'అర ప్లేటు')),
                (1.0, context.tr('1 plate', '1 ప్లేటు')),
                (1.5, context.tr('{0} plates', '{0} ప్లేట్లు', ['1½'])),
                (2.0, context.tr('{0} plates', '{0} ప్లేట్లు', ['2'])),
              ])
                ChoiceChip(
                  label: Text(name),
                  selected: mine == v,
                  onSelected: (_) => setState(() => mine = v),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              final a = context.appRead;
              a.finishCooking(
                widget.recipe,
                widget.servings,
                takeFromPantry: take,
                side: side,
                stars: stars,
                leftovers: over ? leftoverItems(a, widget.recipe, left) : const [],
                ate: _ate(a),
              );
              Navigator.pop(context, true);
            },
            child: Text(context.tr('Done', 'సరే')),
          ),
        ],
      ),
    );
  }
}
