import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImmutableBuffer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/recipes.dart';
import '../models.dart';
import '../services/new_dishes.dart';
import '../services/photos.dart';

Color _shade(Color c, double by) =>
    by >= 0 ? Color.lerp(c, Colors.white, by)! : Color.lerp(c, Colors.black, -by)!;

/// Every dish of the book has its photo in assets/dishes; the tests see to it.
final _book = {for (final r in builtInRecipes) r.id};

// ── Dishes ────────────────────────────────────────────────────────────────

/// The photo of a dish from the shared book. The first time it comes from the
/// server; after that it is on the phone.
class NewDishPhoto extends ImageProvider<NewDishPhoto> {
  final String name;
  const NewDishPhoto(this.name);

  @override
  Future<NewDishPhoto> obtainKey(ImageConfiguration c) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(NewDishPhoto key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    try {
      final bytes = await NewDishes.photo(name);
      if (bytes == null) throw StateError('no photo yet: $name');
      final codec = await decode(await ImmutableBuffer.fromUint8List(bytes));
      return ImageInfo(image: (await codec.getNextFrame()).image);
    } catch (_) {
      // Forget this try, so that the photo can still come later.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is NewDishPhoto && other.name == name;
  @override
  int get hashCode => name.hashCode;
}

/// The finished dish: a photo that is stored in the app, the user's own photo,
/// or a drawing for dishes that have neither, such as new ones from the Genie.
class DishArt extends StatelessWidget {
  final Recipe recipe;

  /// How wide it is shown. No more of the photo is unpacked into memory than
  /// this needs.
  final double size;

  /// Read out by a screen reader. Lists leave it out: the name stands next to it.
  final String? label;
  const DishArt(this.recipe, {super.key, this.size = 110, this.label});

  static bool hasPhoto(Recipe r) =>
      r.online && r.photo != null || photoCache[r.photo] != null || _book.contains(r.id);

  @override
  Widget build(BuildContext context) {
    final own = photoCache[recipe.photo];
    final ImageProvider? photo = own != null
        ? MemoryImage(own)
        : recipe.online && recipe.photo != null
        ? NewDishPhoto(recipe.photo!)
        : _book.contains(recipe.id)
        ? AssetImage('assets/dishes/${recipe.id}.webp')
        : null;
    final drawing = CustomPaint(painter: _DishPainter(recipe, context.c), child: const SizedBox.expand());
    final still = MediaQuery.disableAnimationsOf(context);
    // The photos are 4:3 and also fill square places, so a third wider.
    final px = (size * 4 / 3 * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(160, 1000);
    return Semantics(
      label: label,
      image: label != null,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: photo == null
            ? drawing
            // Fills the space it is given. Asking for endless height here would
            // make a list card endlessly tall.
            : Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: Color.lerp(Color(recipe.color), context.c.surface, .55)!)),
                  Positioned.fill(
                    child: Image(
                      image: ResizeImage(photo, width: px, policy: ResizeImagePolicy.fit),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                      frameBuilder: (_, child, frame, ready) => ready || still
                          ? child
                          : AnimatedOpacity(
                              opacity: frame == null ? 0 : 1,
                              duration: const Duration(milliseconds: 320),
                              curve: Curves.easeOut,
                              child: child,
                            ),
                      errorBuilder: (_, _, _) => drawing,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _DishPainter extends CustomPainter {
  final Recipe recipe;
  final Palette c;
  _DishPainter(this.recipe, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final food = Color(recipe.color);
    final o = size.center(Offset.zero), r = size.shortestSide * .42;
    final rnd = Random(recipe.id.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0xFFFFFF));
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Banana leaf under every dish.
    final leaf = c.dark ? const Color(0xFF1F4A34) : const Color(0xFF3F7D4E);
    canvas.drawRect(Offset.zero & size, Paint()..color = leaf);
    final vein = Paint()
      ..color = _shade(leaf, .14)
      ..strokeWidth = max(1, size.shortestSide * .008)
      ..style = PaintingStyle.stroke;
    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.rotate(-.35);
    final reach = size.longestSide;
    canvas.drawLine(
      Offset(-reach, 0),
      Offset(reach, 0),
      vein..strokeWidth = max(2, size.shortestSide * .022),
    );
    vein.strokeWidth = max(1, size.shortestSide * .007);
    for (var x = -reach; x < reach; x += size.shortestSide * .085) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.shortestSide * .25, -reach), vein);
      canvas.drawLine(Offset(x, 0), Offset(x + size.shortestSide * .25, reach), vein);
    }
    canvas.restore();

    if (recipe.form == DishForm.glass) {
      _glass(canvas, o, r, food, rnd);
    } else {
      final flat =
          recipe.form == DishForm.flat || recipe.form == DishForm.rice || recipe.form == DishForm.dry;
      _plate(canvas, o, r, flat);
      final fr = r * (flat ? .74 : .8);
      switch (recipe.form) {
        case DishForm.flat:
          _bread(canvas, o + Offset(fr * .16, -fr * .1), fr * .92, _shade(food, -.08), rnd);
          _bread(canvas, o + Offset(-fr * .08, fr * .08), fr * .92, food, rnd);
        case DishForm.rice || DishForm.bowl:
          _grains(canvas, o, fr, food, rnd);
        case DishForm.dry:
          _chunks(canvas, o, fr, food, rnd);
        case DishForm.curry || DishForm.soup || DishForm.glass:
          _gravy(canvas, o, fr, food, rnd, recipe.form == DishForm.soup);
      }
      if (recipe.form != DishForm.flat) _garnish(canvas, o, fr, rnd);
    }
    canvas.restore();
  }

  void _plate(Canvas canvas, Offset o, double r, bool flat) {
    const s = Palette.light;
    canvas.drawCircle(
      o + Offset(0, r * .07),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .1),
    );
    final rect = Rect.fromCircle(center: o, radius: r);
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFC9D2D2),
            Color(0xFFFDFEFE),
            Color(0xFFB4BFBE),
            Color(0xFFFDFEFE),
            Color(0xFF93A09F),
            Color(0xFFC9D2D2),
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(o, r * (flat ? .88 : .84), Paint()..color = flat ? const Color(0xFFDDE4E3) : s.steelLo);
  }

  void _gravy(Canvas canvas, Offset o, double r, Color food, Random rnd, bool thin) {
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.35),
          colors: [_shade(food, .2), food, _shade(food, -.3)],
          stops: const [0, .65, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    // Oil beads at the edge: the sign a curry is done.
    for (var i = 0; i < 26; i++) {
      final a = rnd.nextDouble() * 2 * pi, d = r * (.6 + rnd.nextDouble() * .34);
      canvas.drawCircle(
        o + Offset(cos(a) * d, sin(a) * d),
        r * (.015 + rnd.nextDouble() * .035),
        Paint()..color = _shade(food, .35).withValues(alpha: .55),
      );
    }
    if (thin) return;
    for (var i = 0; i < 7; i++) {
      final a = i * 2 * pi / 7 + rnd.nextDouble() * .6, d = r * (.2 + rnd.nextDouble() * .4);
      _lump(
        canvas,
        o + Offset(cos(a) * d, sin(a) * d),
        r * (.13 + rnd.nextDouble() * .06),
        _shade(food, i.isEven ? -.16 : .14),
        rnd,
      );
    }
  }

  void _lump(Canvas canvas, Offset at, double r, Color col, Random rnd) {
    final w = r * (1.4 + rnd.nextDouble() * .8), h = r * (1.2 + rnd.nextDouble() * .5);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(rnd.nextDouble() * pi);
    final rr = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Radius.circular(r * .5),
    );
    canvas.drawRRect(rr.shift(Offset(0, r * .14)), Paint()..color = Colors.black.withValues(alpha: .2));
    canvas.drawRRect(rr, Paint()..color = col);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-w * .12, -h * .18), width: w * .5, height: h * .28),
        Radius.circular(r * .3),
      ),
      Paint()..color = Colors.white.withValues(alpha: .16),
    );
    canvas.restore();
  }

  void _chunks(Canvas canvas, Offset o, double r, Color food, Random rnd) {
    if (recipe.id == 'rava_idli') {
      for (var i = 0; i < 4; i++) {
        final at = o + Offset(cos(i * pi / 2 + .6), sin(i * pi / 2 + .6)) * r * .5;
        canvas.drawCircle(
          at + Offset(0, r * .05),
          r * .4,
          Paint()..color = Colors.black.withValues(alpha: .25),
        );
        canvas.drawCircle(
          at,
          r * .4,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-.3, -.4),
              colors: [Colors.white, food, _shade(food, -.16)],
              stops: const [0, .6, 1],
            ).createShader(Rect.fromCircle(center: at, radius: r * .4)),
        );
      }
      return;
    }
    canvas.drawCircle(o, r * .88, Paint()..color = _shade(food, -.32));
    for (var i = 0; i < 46; i++) {
      final a = i * 2.39996, d = r * .86 * sqrt((46 - i) / 46);
      _lump(
        canvas,
        o + Offset(cos(a) * d, sin(a) * d),
        r * (.1 + rnd.nextDouble() * .05),
        _shade(food, rnd.nextDouble() * .36 - .16),
        rnd,
      );
    }
  }

  void _grains(Canvas canvas, Offset o, double r, Color food, Random rnd) {
    canvas.drawCircle(
      o,
      r * .97,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.25, -.35),
          colors: [_shade(food, .12), food, _shade(food, -.24)],
          stops: const [0, .6, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * .042;
    for (var i = 0; i < 230; i++) {
      final a = rnd.nextDouble() * 2 * pi, d = r * .92 * sqrt(rnd.nextDouble()), t = rnd.nextDouble() * pi;
      final at = o + Offset(cos(a) * d, sin(a) * d), v = Offset(cos(t), sin(t)) * r * .042;
      canvas.drawLine(at - v, at + v, p..color = _shade(food, rnd.nextDouble() * .5 - .14));
    }
  }

  void _bread(Canvas canvas, Offset o, double r, Color food, Random rnd) {
    final path = Path();
    for (var i = 0; i <= 40; i++) {
      final a = i / 40 * 2 * pi, d = r * (.965 + .035 * sin(a * 5 + r) * cos(a * 3));
      final at = o + Offset(cos(a) * d, sin(a) * d);
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(path.shift(Offset(0, r * .04)), Paint()..color = Colors.black.withValues(alpha: .28));
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [_shade(food, .16), food, _shade(food, -.2)],
          stops: const [0, .75, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    canvas.save();
    canvas.clipPath(path);
    for (var i = 0; i < 26; i++) {
      final a = rnd.nextDouble() * 2 * pi, d = r * .9 * sqrt(rnd.nextDouble());
      canvas.drawOval(
        Rect.fromCenter(
          center: o + Offset(cos(a) * d, sin(a) * d),
          width: r * (.06 + rnd.nextDouble() * .16),
          height: r * (.05 + rnd.nextDouble() * .1),
        ),
        Paint()..color = const Color(0xFF7A3F14).withValues(alpha: .16 + rnd.nextDouble() * .34),
      );
    }
    canvas.restore();
  }

  void _glass(Canvas canvas, Offset o, double r, Color food, Random rnd) {
    final top = o.dy - r * .95, bottom = o.dy + r * .95, wt = r * .68, wb = r * .48;
    Path body(double inset, double from) {
      double w(double y) => wt + (wb - wt) * ((y - top) / (bottom - top)) - inset;
      return Path()
        ..moveTo(o.dx - w(from), from)
        ..lineTo(o.dx + w(from), from)
        ..lineTo(o.dx + w(bottom - inset), bottom - inset)
        ..quadraticBezierTo(o.dx, bottom + r * .06 - inset, o.dx - w(bottom - inset), bottom - inset)
        ..close();
    }

    canvas.drawOval(
      Rect.fromCenter(center: Offset(o.dx, bottom + r * .02), width: wb * 2.5, height: r * .26),
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .06),
    );
    canvas.drawPath(body(0, top), Paint()..color = Colors.white.withValues(alpha: .38));
    final level = top + r * .3;
    canvas.drawPath(
      body(r * .06, level),
      Paint()
        ..shader = LinearGradient(
          colors: [_shade(food, -.14), _shade(food, .1), _shade(food, -.2)],
        ).createShader(Rect.fromLTRB(o.dx - wt, top, o.dx + wt, bottom)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(o.dx, level), width: wt * 1.8, height: r * .24),
      Paint()..color = _shade(food, .34),
    );
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
        Offset(o.dx + (rnd.nextDouble() - .5) * wt * 1.4, level + (rnd.nextDouble() - .5) * r * .12),
        r * (.02 + rnd.nextDouble() * .03),
        Paint()..color = _shade(food, rnd.nextBool() ? .6 : -.2).withValues(alpha: .8),
      );
    }
    canvas.drawLine(
      Offset(o.dx - wt * .66, level + r * .22),
      Offset(o.dx - wb * .7, bottom - r * .28),
      Paint()
        ..color = Colors.white.withValues(alpha: .4)
        ..strokeWidth = r * .07
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Only garnishes the recipe really has.
  void _garnish(Canvas canvas, Offset o, double r, Random rnd) {
    bool has(String id) => recipe.ings.any((i) => i.ingId == id);
    void scatter(int n, void Function(Offset) draw) {
      for (var i = 0; i < n; i++) {
        final a = rnd.nextDouble() * 2 * pi, d = r * .7 * sqrt(rnd.nextDouble());
        draw(o + Offset(cos(a) * d, sin(a) * d));
      }
    }

    void leaves(Color col, int n, double len) => scatter(n, (at) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(rnd.nextDouble() * 2 * pi);
      final p = Path()
        ..moveTo(-len, 0)
        ..quadraticBezierTo(0, -len * .7, len, 0)
        ..quadraticBezierTo(0, len * .7, -len, 0);
      canvas.drawPath(p.shift(Offset(0, len * .14)), Paint()..color = Colors.black.withValues(alpha: .22));
      canvas.drawPath(p, Paint()..color = col);
      canvas.drawLine(
        Offset(-len, 0),
        Offset(len, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: .3)
          ..strokeWidth = max(.6, len * .08),
      );
      canvas.restore();
    });
    void dots(Color col, int n, double size) => scatter(n, (at) {
      canvas.drawCircle(at + Offset(0, size * .3), size, Paint()..color = Colors.black.withValues(alpha: .2));
      canvas.drawCircle(at, size, Paint()..color = col);
      canvas.drawCircle(
        at - Offset(size * .3, size * .3),
        size * .3,
        Paint()..color = Colors.white.withValues(alpha: .45),
      );
    });

    if (has('egg') && recipe.form == DishForm.curry) {
      for (var i = 0; i < 3; i++) {
        final a = i * 2 * pi / 3 + .5, at = o + Offset(cos(a), sin(a)) * r * .42;
        canvas.drawOval(
          Rect.fromCenter(center: at + Offset(0, r * .03), width: r * .5, height: r * .4),
          Paint()..color = Colors.black.withValues(alpha: .25),
        );
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * .5, height: r * .4),
          Paint()..color = const Color(0xFFFFFBF0),
        );
        canvas.drawCircle(at, r * .12, Paint()..color = const Color(0xFFF2A71B));
      }
    }
    if (has('curry_leaf')) leaves(const Color(0xFF2F6B2B), 5, r * .13);
    if (has('coriander') || has('mint')) leaves(const Color(0xFF63A03A), 8, r * .07);
    if (has('peas')) dots(const Color(0xFF7DB13B), 9, r * .055);
    if (has('carrot') && recipe.id != 'carrot_halwa') dots(const Color(0xFFEE7B22), 8, r * .05);
    if (has('red_chilli')) leaves(const Color(0xFFA81E14), 2, r * .19);
    if (has('cashew') || has('peanut') || has('almond')) dots(const Color(0xFFEFCB8C), 7, r * .06);
    if (has('pomegranate')) dots(const Color(0xFFC01B3C), 9, r * .045);
  }

  @override
  bool shouldRepaint(_DishPainter old) => old.recipe.id != recipe.id || old.c != c;
}
