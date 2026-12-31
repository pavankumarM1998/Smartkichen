import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../data/dish_photos.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../state.dart';
import 'art.dart';
import 'common.dart';
import 'genie_art.dart';
import 'recipe_screen.dart';

/// The meal people are about to cook at this hour.
Meal mealAt(DateTime now) => switch (now.hour) {
  < 10 => Meal.breakfast,
  < 15 => Meal.lunch,
  < 18 => Meal.snack,
  _ => Meal.dinner,
};

/// The Genie's wheel: a brass thali with eight dishes that suit this household.
/// One spin settles what to cook.
class GenieWheel extends StatefulWidget {
  /// Tests pass a fixed one.
  final Random? random;
  const GenieWheel({super.key, this.random});
  @override
  State<GenieWheel> createState() => _GenieWheelState();
}

class _GenieWheelState extends State<GenieWheel> with SingleTickerProviderStateMixin {
  static const _places = 8;
  late final spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))..addListener(_tick);
  late final rnd = widget.random ?? Random();
  late Meal meal = mealAt(DateTime.now());
  List<Recipe> dishes = [];

  /// Where the wheel stood before this spin and where it will stop.
  double from = 0, to = 0;
  int? won;
  int line = 0, _passed = 0;

  double get _turn => from + (to - from) * const Cubic(.12, .72, .16, 1).transform(spin.value);

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  /// A small tick in the hand for every dish that goes past the pointer.
  void _tick() {
    final n = (_turn / (2 * pi / _places)).floor();
    if (n != _passed && spin.isAnimating) HapticFeedback.selectionClick();
    _passed = n;
  }

  /// Eight of the best matches, new ones each time. [keepOut] was just shown.
  void _fill(AppState app, {Set<String> keepOut = const {}}) {
    bool fits(Match m) =>
        !sideDishes.contains(m.recipe.id) &&
        !needsLeftovers(m.recipe) &&
        dishPhotos.containsKey(m.recipe.id) &&
        !keepOut.contains(m.recipe.id);
    var pool = [
      for (final m in app.ranked)
        if (fits(m) && m.recipe.meals.contains(meal)) m.recipe,
    ];
    if (pool.length < _places) {
      pool = [
        ...pool,
        for (final m in app.ranked)
          if (fits(m) && !pool.contains(m.recipe)) m.recipe,
      ];
    }
    // The first 40 fit the pantry best; with an empty pantry anything goes.
    dishes = (pool.take(app.pantry.isEmpty ? 400 : 40).toList()..shuffle(rnd)).take(_places).toList();
  }

  Future<void> _spin() async {
    if (spin.isAnimating || dishes.isEmpty) return;
    final app = context.appRead;
    if (won != null) _fill(app, keepOut: {for (final d in dishes) d.id});
    final k = rnd.nextInt(dishes.length), step = 2 * pi / dishes.length;
    from = to % (2 * pi);
    // Forward by four or five full turns, to where dish k is under the pointer.
    to = (4 + rnd.nextInt(2)) * 2 * pi + (2 * pi - k * step);
    setState(() => won = null);
    if (MediaQuery.disableAnimationsOf(context)) {
      spin.value = 1;
    } else {
      await spin.forward(from: 0);
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      won = k;
      line = rnd.nextInt(4);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme;
    // New food rules can rule out a dish that is on the wheel.
    final fine = {for (final m in app.ranked) m.recipe.id};
    if (!spin.isAnimating && (dishes.isEmpty || dishes.any((d) => !fine.contains(d.id)))) {
      won = null;
      _fill(app);
    }
    if (dishes.isEmpty) return const SizedBox.shrink();
    const top = Color(0xFF0E5C41), low = Color(0xFF06261B);
    final best = won == null ? null : dishes[won!];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const RadialGradient(center: Alignment(0, -.25), radius: 1.1, colors: [top, low]),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: const _StarPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
          child: Column(
            children: [
              Text(
                context.tr('Can’t decide? Spin the thali!', 'ఏం వండాలో తోచట్లేదా? పళ్ళెం తిప్పండి!'),
                textAlign: TextAlign.center,
                style: t.titleLarge?.copyWith(color: const Color(0xFFFFE9B0)),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final m in const [Meal.breakfast, Meal.lunch, Meal.snack, Meal.dinner]) _mealChip(context, m),
                ],
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, box) {
                  final s = min(box.maxWidth, 380.0);
                  return SizedBox(width: s, height: s * 1.03, child: _wheel(context, s));
                },
              ),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a.drive(CurveTween(curve: const Interval(0, .6))),
                  child: ScaleTransition(scale: a.drive(Tween(begin: .92, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack))), child: child),
                ),
                child: best == null
                    ? Text(
                        context.tr('Every dish on it suits your kitchen and your food rules.', 'దీనిలోని ప్రతి వంటా మీ వంటింటికి, మీ ఆహార నియమాలకు సరిపోతుంది.'),
                        key: const ValueKey('idle'),
                        textAlign: TextAlign.center,
                        style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: .82)),
                      )
                    : _result(context, best),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mealChip(BuildContext context, Meal m) {
    final on = m == meal, t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? const Color(0xFFFFD36B) : Colors.white.withValues(alpha: .12),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: spin.isAnimating || on
              ? null
              : () => setState(() {
                  meal = m;
                  won = null;
                  _fill(context.appRead);
                }),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  mealName(context, m, DateTime.now()),
                  style: t.labelMedium?.copyWith(color: on ? const Color(0xFF2A1D05) : Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wheel(BuildContext context, double s) {
    final lang = context.app.lang, step = 2 * pi / dishes.length;
    final d = s * .225, ring = s * .352, mid = s / 2, down = s * .03;
    return AnimatedBuilder(
      animation: spin,
      builder: (context, _) {
        final a = _turn;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: down,
              width: s,
              height: s,
              child: Transform.rotate(angle: a, child: const CustomPaint(painter: _ThaliPainter())),
            ),
            for (final (i, r) in dishes.indexed)
              Positioned(
                left: mid + sin(a + i * step) * ring - d / 2,
                top: mid + down - cos(a + i * step) * ring - d / 2,
                width: d,
                height: d,
                child: AnimatedScale(
                  scale: won == i ? 1.24 : 1,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  child: Semantics(
                    button: true,
                    label: r.title(lang),
                    onTap: spin.isAnimating ? null : () => go(context, RecipeScreen(r)),
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: spin.isAnimating ? null : () => go(context, RecipeScreen(r)),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: won == i ? const Color(0xFFFFD36B) : const Color(0xFFFFF6DE),
                            width: won == i ? 4 : 2.5,
                          ),
                          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(2.5),
                          child: ClipOval(child: DishArt(r, key: ValueKey(r.id), size: d * .8)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: mid - s * .165,
              top: mid + down - s * .165,
              width: s * .33,
              height: s * .33,
              child: _button(context, s),
            ),
            Positioned(
              left: mid - s * .05,
              top: 0,
              width: s * .1,
              height: s * .1,
              child: const IgnorePointer(child: CustomPaint(painter: _PointerPainter())),
            ),
          ],
        );
      },
    );
  }

  /// The genie in the middle. It leans into the spin.
  Widget _button(BuildContext context, double s) => Semantics(
    button: true,
    label: context.tr('Spin the thali', 'పళ్ళెం తిప్పు'),
    onTap: _spin,
    excludeSemantics: true,
    child: Material(
      shape: const CircleBorder(side: BorderSide(color: Color(0xFFFFF1C9), width: 3)),
      elevation: 6,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -.3), colors: [Color(0xFFFFF6DC), Color(0xFFFFC44D), Color(0xFFEE9A14)], stops: [0, .62, 1]),
        ),
        child: InkWell(
          onTap: _spin,
          child: Padding(
            padding: EdgeInsets.fromLTRB(s * .02, s * .03, s * .02, s * .026),
            child: FittedBox(
              child: Column(
                children: [
                  Transform.rotate(
                    angle: spin.isAnimating ? sin(spin.value * pi) * .28 : 0,
                    child: const GeniePic(width: 104),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFF0A5B40), borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      won == null ? context.tr('Spin', 'తిప్పు') : context.tr('Again', 'మళ్ళీ'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white, height: 1.25),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _result(BuildContext context, Recipe r) {
    final c = context.c, t = Theme.of(context).textTheme, name = r.title(context.app.lang);
    final says = switch (line) {
      0 => context.tr('My lamp never lies: this one!', 'నా దీపం అబద్ధం చెప్పదు: ఇదే వండండి!'),
      1 => context.tr('I could smell it from inside the lamp.', 'దీపం లోపలి నుండే దీని వాసన నోరూరించింది!'),
      2 => context.tr('Destiny has spoken. Your stomach agrees.', 'విధి చెప్పింది, మీ కడుపు ఒప్పుకుంది!'),
      _ => context.tr('Please save one bite for your genie.', 'మీ జీనీకి ఒక్క ముద్ద మిగల్చండి!'),
    };
    return Panel(
      key: ValueKey('won-${r.id}'),
      onTap: () => go(context, RecipeScreen(r)),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(width: 92, height: 78, child: DishArt(r, size: 96)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: t.titleMedium?.copyWith(color: c.goldInk), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(says, style: t.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => go(context, RecipeScreen(r)),
            icon: const Icon(Icons.soup_kitchen_outlined),
            label: Text(context.tr('Cook this', 'ఇదే వండుదాం')),
          ),
        ],
      ),
    );
  }
}

/// A few quiet stars behind the wheel, none where the words below it are.
class _StarPainter extends CustomPainter {
  const _StarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(4);
    for (var i = 0; i < 26; i++) {
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * (size.height - 80)), r = 1.2 + rnd.nextDouble() * 4;
      canvas.drawPath(star(o, r), Paint()..color = const Color(0xFFFFE3A0).withValues(alpha: .12 + rnd.nextDouble() * .3));
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) => false;
}

/// A brass plate with a beaten rim.
class _ThaliPainter extends CustomPainter {
  const _ThaliPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2;
    Paint shade(Gradient g, double k) => Paint()..shader = g.createShader(Rect.fromCircle(center: o, radius: r * k));
    canvas.drawCircle(
      o,
      r * .99,
      Paint()
        ..color = const Color(0x73000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .06),
    );
    const brass = [
      Color(0xFFB9791C), Color(0xFFFFE08A), Color(0xFFC98A22), Color(0xFFFFF0B8), Color(0xFFB9791C), //
      Color(0xFFFFD873), Color(0xFFA96A14), Color(0xFFFFE9A6), Color(0xFFB9791C),
    ];
    canvas.drawCircle(o, r * .975, shade(const SweepGradient(colors: brass), 1));
    canvas.drawCircle(o, r * .9, Paint()..color = const Color(0xFF8A5510));
    canvas.drawCircle(
      o,
      r * .885,
      shade(const RadialGradient(colors: [Color(0xFFF7CE6C), Color(0xFFD99A2F), Color(0xFFB06E16)], stops: [0, .72, 1]), .9),
    );
    // Beaten dots along the rim, and rays between the dishes.
    for (var i = 0; i < 48; i++) {
      final a = i * 2 * pi / 48;
      canvas.drawCircle(o + Offset(cos(a), sin(a)) * r * .937, r * (i.isEven ? .013 : .008), Paint()..color = const Color(0xFF7A480B));
    }
    final ray = Paint()
      ..color = const Color(0x4D7A480B)
      ..strokeWidth = r * .008;
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4 + pi / 8;
      canvas.drawLine(o + Offset(cos(a), sin(a)) * r * .36, o + Offset(cos(a), sin(a)) * r * .86, ray);
    }
  }

  @override
  bool shouldRepaint(_ThaliPainter old) => false;
}

class _PointerPainter extends CustomPainter {
  const _PointerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path()
      ..moveTo(w / 2, h)
      ..quadraticBezierTo(w * .02, h * .5, w * .16, h * .2)
      ..quadraticBezierTo(w / 2, -h * .16, w * .84, h * .2)
      ..quadraticBezierTo(w * .98, h * .5, w / 2, h)
      ..close();
    canvas.drawShadow(p, Colors.black, 3, false);
    canvas.drawPath(p, Paint()..color = const Color(0xFFC22D1A));
    canvas.drawCircle(Offset(w / 2, h * .34), w * .15, Paint()..color = const Color(0xFFFFE9B0));
  }

  @override
  bool shouldRepaint(_PointerPainter old) => false;
}
