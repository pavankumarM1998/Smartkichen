import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../state.dart';
import 'genie_art.dart';

/// Colours of the opening, by the phone's own light or dark setting: the first
/// picture has to match the one Android shows while the app loads
/// (splash_background in colors.xml).
const _day = (ground: Color(0xFFF7B02E), glow: Color(0xFFFFF3CF), word: Color(0xFF4A1206), word2: Color(0xFFB23A05));
const _dusk = (ground: Color(0xFF06261B), glow: Color(0xFF1C7A57), word: Color(0xFFFFE9B0), word2: Color(0xFFF7B02E));

/// What flies out of the pot: picture, where it lands as a share of half the
/// screen's width and of the logo's height, size, and how far it turns.
const _bits = [
  ('tomato', -.74, -.62, 78.0, -.5),
  ('chilli', .78, -.74, 92.0, .7),
  ('onion', .80, .10, 80.0, .5),
  ('curry', -.86, .02, 90.0, -.8),
  ('garlic', -.60, 1.38, 62.0, .6),
  ('anise', .58, 1.44, 58.0, 1.4),
  ('lemon', .04, -1.12, 70.0, -.7),
];

/// The opening: the genie dives into the pot, jumps out with the vegetables,
/// and the name appears. A tap skips it.
class Opening extends StatefulWidget {
  final Widget child;
  const Opening({super.key, required this.child});
  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with SingleTickerProviderStateMixin {
  late final run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2900));
  bool ready = false, over = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ready) return;
    ready = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      over = true;
      return;
    }
    // Start only when the pictures are unpacked, or the first jump stutters.
    Future.wait([
      for (final n in ['kadai', for (final b in _bits) 'bit_${b.$1}'])
        precacheImage(AssetImage('assets/brand/$n.webp'), context, onError: (_, _) {}),
    ]).timeout(const Duration(milliseconds: 900), onTimeout: () => const []).then((_) {
      if (!mounted) return;
      run.forward().then((_) {
        if (mounted) setState(() => over = true);
      });
    });
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }

  void _skip() {
    if (run.value < .86) run.animateTo(1, duration: const Duration(milliseconds: 420));
  }

  /// 0 before [a], 1 after [b].
  double _at(double a, double b, [Curve curve = Curves.easeOut]) =>
      curve.transform(((run.value - a) / (b - a)).clamp(0, 1).toDouble());

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      // Built underneath from the start, so that it is ready when the curtain opens.
      Positioned.fill(child: ExcludeSemantics(excluding: !over, child: widget.child)),
      if (!over)
        Positioned.fill(
          child: Semantics(
            label: 'CookGenie',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: AnimatedBuilder(animation: run, builder: (context, _) => _scene(context)),
            ),
          ),
        ),
    ],
  );

  Widget _scene(BuildContext context) {
    final c = MediaQuery.platformBrightnessOf(context) == Brightness.dark ? _dusk : _day;
    final leave = _at(.87, 1, Curves.easeIn);
    return Opacity(
      opacity: 1 - leave,
      child: Transform.scale(
        scale: 1 + leave * .5,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight, mid = Offset(w / 2, h / 2);
            // Android draws its picture 288 units wide in the middle.
            final grow = _at(.20, .42, Curves.easeOutBack);
            final side = 288.0 * (1 + grow * (min(1.55, min(w / 260, h / 420)) - 1)), u = side / 1024;
            final up = -h * .07 * grow, o = mid + Offset(-side / 2, -side / 2 + up);
            final dive = _at(.03, .13, Curves.easeIn), jump = _at(.21, .42, Curves.elasticOut);
            final down = dive * (1 - jump);
            final shake = sin(run.value * 160) * .025 * (_at(.10, .14) - _at(.20, .24));
            final turn = run.value * .5;
            return DefaultTextStyle(
              style: const TextStyle(fontFamily: 'Anek', decoration: TextDecoration.none),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: ColoredBox(color: c.ground)),
                  Positioned.fill(
                    child: Opacity(
                      opacity: _at(0, .3),
                      child: CustomPaint(painter: _Rays(mid + Offset(0, up), turn, c.glow)),
                    ),
                  ),
                  for (final (i, b) in _bits.indexed) _bit(b, i, w, side, mid + Offset(0, up)),
                  // The pot, on its shadow.
                  Positioned(
                    left: o.dx + 219 * u,
                    top: o.dy + 530 * u,
                    width: 586 * u,
                    child: Transform.rotate(
                      angle: shake,
                      child: Image.asset('assets/brand/kadai.webp', filterQuality: FilterQuality.medium, gaplessPlayback: true),
                    ),
                  ),
                  Positioned(
                    left: o.dx,
                    top: o.dy - 200 * u,
                    width: side,
                    height: 862 * u,
                    child: ClipPath(
                      clipper: _Soup(u),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 270.5 * u,
                            top: (390.8 + down * 560) * u,
                            child: Transform.rotate(
                              angle: sin(_at(.24, .6) * pi * 3) * .07 * (1 - _at(.4, .6)),
                              alignment: Alignment.bottomCenter,
                              child: GeniePic(
                                width: 499 * u,
                                head: true,
                                awake: run.value > .24 && run.value < .47 ? 1 : 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _Sparks(_at(.22, .62), mid + Offset(0, up + 60 * u), side, c.glow)),
                    ),
                  ),
                  Positioned(left: 0, right: 0, top: o.dy + 850 * u, child: _name(context, c.word, c.word2, w)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _bit((String, double, double, double, double) b, int i, double w, double side, Offset mid) {
    final (name, x, y, size, turn) = b;
    final go = _at(.22 + i * .012, .46 + i * .012, Curves.easeOutBack), k = side / 446;
    final drift = sin(run.value * 9 + i) * 5;
    // Not past the edge on a tablet, where half the screen is far away.
    final dx = x * min(w / 2, side * .62) * go, dy = y * side * .5 * go - sin(go.clamp(0, 1) * pi) * side * .22 + drift * go;
    return Positioned(
      left: mid.dx + dx - size * k / 2,
      top: mid.dy + dy - size * k / 2,
      width: size * k,
      child: Opacity(
        opacity: _at(.22, .28),
        child: Transform.rotate(
          angle: turn * go * 2 + sin(run.value * 6 + i) * .08,
          child: Transform.scale(
            scale: .3 + .7 * go,
            child: Image.asset(
              'assets/brand/bit_$name.webp',
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _name(BuildContext context, Color a, Color b, double w) {
    const word = 'CookGenie';
    final size = min(56.0, w * .135);
    return MediaQuery.withNoTextScaling(
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < word.length; i++)
                if (_at(.40 + i * .018, .54 + i * .018, Curves.easeOutBack) case final v)
                  Opacity(
                    opacity: v.clamp(0, 1).toDouble(),
                    child: Transform.translate(
                      offset: Offset(0, (1 - v) * 46),
                      child: Text(
                        word[i],
                        style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, height: 1.1, color: i < 4 ? a : b),
                      ),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 4),
          Opacity(
            opacity: _at(.62, .74),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                context.app.tr('Cook with what you have', 'ఉన్నవాటితో వండండి'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: a,
                  fontFamilyFallback: Theme.of(context).textTheme.bodyLarge?.fontFamilyFallback,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps the genie above the soup: the lower edge is the front of the pot's rim.
class _Soup extends CustomClipper<Path> {
  final double u;
  const _Soup(this.u);
  @override
  Path getClip(Size size) => Path()
    ..moveTo(-size.width, -size.height)
    ..lineTo(size.width * 2, -size.height)
    ..lineTo(size.width * 2, 780 * u)
    ..lineTo(770 * u, 780 * u)
    ..quadraticBezierTo(740 * u, size.height, 512 * u, size.height)
    ..quadraticBezierTo(284 * u, size.height, 254 * u, 780 * u)
    ..lineTo(-size.width, 780 * u)
    ..close();

  @override
  bool shouldReclip(_Soup old) => old.u != u;
}

/// Slow rays of light and a glow behind the pot.
class _Rays extends CustomPainter {
  final Offset o;
  final double turn;
  final Color glow;
  const _Rays(this.o, this.turn, this.glow);
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.longestSide * .8;
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [glow, glow.withValues(alpha: .55), glow.withValues(alpha: 0)],
          stops: const [0, .3, .75],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    final p = Path();
    for (var i = 0; i < 14; i++) {
      final a = turn + i * 2 * pi / 14;
      p
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + cos(a) * r, o.dy + sin(a) * r)
        ..lineTo(o.dx + cos(a + .2) * r, o.dy + sin(a + .2) * r)
        ..close();
    }
    canvas.drawPath(
      p,
      Paint()
        ..shader = RadialGradient(
          colors: [glow.withValues(alpha: 0), glow.withValues(alpha: .32), glow.withValues(alpha: 0)],
          stops: const [.12, .4, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_Rays old) => old.turn != turn || old.o != o;
}

/// Sparkles that burst out of the pot and go out.
class _Sparks extends CustomPainter {
  final double t, side;
  final Offset o;
  final Color glow;
  const _Sparks(this.t, this.o, this.side, this.glow);
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final rnd = Random(9);
    for (var i = 0; i < 30; i++) {
      final a = -pi / 2 + (rnd.nextDouble() - .5) * 3.4, far = side * (.35 + rnd.nextDouble() * .6);
      final at = o + Offset(cos(a), sin(a)) * far * t + Offset(0, side * .28 * t * t);
      final r = side * (.012 + rnd.nextDouble() * .03) * sin(t * pi);
      canvas.drawPath(star(at, r), Paint()..color = i.isEven ? const Color(0xFFFFFFFF) : const Color(0xFFFFD36B));
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.t != t;
}
