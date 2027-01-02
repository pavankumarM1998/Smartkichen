import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The chef genie of the logo, drawn from its outlines, so it is sharp at any
/// size and can blink.
class GeniePic extends StatelessWidget {
  final double width;

  /// Without the golden tail and the sparkles, as it looks out of the pot.
  final bool head;

  /// 0 is the usual smile with closed eyes, 1 is wide awake.
  final double awake;
  const GeniePic({super.key, this.width = 150, this.head = false, this.awake = 0});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * (head ? _headBox : _fullBox).height / (head ? _headBox : _fullBox).width),
      painter: GeniePainter(head: head, awake: awake),
    ),
  );
}

const _fullBox = Rect.fromLTWH(30, 30, 1580, 1180);
const _headBox = Rect.fromLTWH(218, 30, 1134, 1070);

/// Paths are written as in SVG, with absolute M, L, C, Q and Z only.
Path _path(String d) {
  final p = Path();
  for (final m in RegExp(r'([MLCQZ])([^MLCQZ]*)').allMatches(d)) {
    final n = [for (final x in m[2]!.trim().split(RegExp(r'[ ,]+'))) if (x.isNotEmpty) double.parse(x)];
    switch (m[1]) {
      case 'M':
        p.moveTo(n[0], n[1]);
      case 'L':
        for (var i = 0; i < n.length; i += 2) {
          p.lineTo(n[i], n[i + 1]);
        }
      case 'C':
        for (var i = 0; i < n.length; i += 6) {
          p.cubicTo(n[i], n[i + 1], n[i + 2], n[i + 3], n[i + 4], n[i + 5]);
        }
      case 'Q':
        for (var i = 0; i < n.length; i += 4) {
          p.quadraticBezierTo(n[i], n[i + 1], n[i + 2], n[i + 3]);
        }
      default:
        p.close();
    }
  }
  return p;
}

final _hatOut = _path(
  'M535 742C375 745 243 650 243 505C243 350 370 240 525 238C570 120 680 55 812 55C950 55 1050 130 1058 '
  '222C1200 205 1328 290 1328 420C1328 500 1285 565 1220 602L1130 560L1137 490C1000 400 700 400 600 700Z',
);
final _hatIn = _path(
  'M535 684C420 680 325 610 325 495C325 380 430 290 573 300C590 190 690 110 812 110C930 110 1020 175 1020 '
  '250C1020 290 985 330 945 348C985 345 1025 320 1050 285C1180 245 1270 320 1270 420C1270 490 1235 540 1195 '
  '568C1180 540 1160 510 1137 490C1000 410 700 400 535 684Z',
);
final _band = _path(
  'M535 690C640 490 800 427 945 427C1030 427 1100 455 1137 490C1080 465 1010 458 945 460C800 465 680 560 '
  '600 688C680 740 700 800 695 865C692 920 665 970 632 1000C665 950 668 900 660 860C645 800 600 760 535 '
  '742Z',
);
final _face = _path(
  'M600 688C680 560 800 465 945 460C1010 458 1080 465 1137 490C1170 515 1190 545 1200 575C1230 640 1235 700 '
  '1230 740C1215 830 1150 870 1050 890C900 900 740 930 640 1040L632 1000C665 960 692 920 695 865C700 800 '
  '680 740 600 688Z',
);
final _chin = _path(
  'M1143 540C1180 555 1205 580 1220 602C1250 650 1255 690 1252 730C1245 830 1170 895 1050 912C900 925 750 '
  '950 625 1076C640 1000 720 900 920 880C1030 870 1100 860 1150 825C1195 790 1216 740 1216 690C1216 640 '
  '1190 585 1143 540Z',
);
final _rim = _path(
  'M632 710C690 590 830 490 1000 490C1060 490 1110 505 1143 540C1100 515 1050 505 990 507C850 512 720 590 '
  '632 710Z',
);
final _eye1 = _path(
  'M787 688C800 630 840 607 880 607C915 607 938 630 944 653C920 642 900 640 870 642C835 646 808 662 787 '
  '688Z',
);
final _eye2 = _path(
  'M1040 633C1042 600 1065 577 1095 576C1125 577 1148 597 1154 620C1135 610 1115 607 1092 609C1070 611 1055 '
  '620 1040 633Z',
);
final _smile = _path(
  'M932 735C950 775 985 790 1025 789C1075 787 1118 755 1120 703C1118 695 1110 698 1104 706C1085 735 1055 '
  '748 1020 750C985 751 960 745 945 732C936 728 930 730 932 735Z',
);
final _tail = _path(
  'M635 860C560 800 450 780 370 783C200 790 90 870 92 985C94 1110 230 1180 400 1172C290 1150 195 1080 200 '
  '990C206 890 340 840 480 842C540 844 590 850 635 860Z',
);
final _tail2 = _path(
  'M365 760C200 755 60 830 56 975C54 1070 120 1150 215 1180C120 1130 72 1050 78 960C90 850 210 775 365 760Z',
);
final _folds = _path(
  'M520 536L605 570L590 595Z M568 476L655 520L632 545Z M662 416L720 478L700 492Z M693 404L748 466L738 472Z',
);
final _lobeArea = _path(
  'M200 440L560 440L620 760L200 760Z',
);
final _lobeArea2 = _path(
  'M1130 400L1330 400L1330 620L1130 620Z',
);

Path _star(double x, double y, double rx, double ry) {
  const k = .13;
  return Path()
    ..moveTo(x, y - ry)
    ..quadraticBezierTo(x + rx * k, y - ry * k, x + rx, y)
    ..quadraticBezierTo(x + rx * k, y + ry * k, x, y + ry)
    ..quadraticBezierTo(x - rx * k, y + ry * k, x - rx, y)
    ..quadraticBezierTo(x - rx * k, y - ry * k, x, y - ry)
    ..close();
}

final _stars = [_star(1478, 493, 104, 110), _star(1370, 612, 68, 70)];

Paint _line(Offset a, Offset b, List<int> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.linear(a, b, [for (final c in colors) Color(c)], stops);
Paint _round(Offset o, double r, List<int> colors, List<double> stops) =>
    Paint()..shader = ui.Gradient.radial(o, r, [for (final c in colors) Color(c)], stops);

final _hatInk = _line(const Offset(260, 560), const Offset(1310, 200), const [0xFF4A1206, 0xFF6E1E06, 0xFFB24A08, 0xFFE0740E], const [0, .35, .62, 1]);
final _chinInk = _line(const Offset(1180, 540), const Offset(760, 1040), const [0xFF7A2606, 0xFFD9660A, 0xFFF9A81B], const [0, .35, 1]);
final _cloth = _line(const Offset(800, 110), const Offset(760, 620), const [0xFFFFFFFF, 0xFFFFF9F3, 0xFFF1DCCB], const [0, .55, 1]);
final _faceInk = _line(const Offset(1000, 600), const Offset(720, 960), const [0xFFFFFFFF, 0xFFFFF8EF, 0xFFFFD978], const [0, .55, 1]);
final _gold = _line(const Offset(100, 1100), const Offset(620, 800), const [0xFFF08A00, 0xFFFDB813, 0xFFF9A602], const [0, .5, 1]);
final _starInk = _line(const Offset(1300, 400), const Offset(1580, 680), const [0xFFFFD84A, 0xFFF7A400]);
final _lobe = _round(const Offset(470, 430), 265, const [0x00FFFFFF, 0x40F6E3D2, 0xBFFFC64A, 0xFFFFB300], const [0, .55, .8, 1]);
final _lobe2 = _round(const Offset(1140, 390), 190, const [0x00FFFFFF, 0x4DF6E3D2, 0xE6FFC64A], const [0, .6, 1]);
final _dark = Paint()..color = const Color(0xFF561507);

class GeniePainter extends CustomPainter {
  final bool head;
  final double awake;
  const GeniePainter({this.head = false, this.awake = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final box = head ? _headBox : _fullBox;
    canvas.save();
    canvas.scale(size.width / box.width, size.height / box.height);
    canvas.translate(-box.left, -box.top);
    // A white rim, so that it stands out on every colour.
    final rim = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeJoin = StrokeJoin.round;
    for (final p in [if (!head) ...[_tail, _tail2, ..._stars], _hatOut, _chin, _face]) {
      canvas.drawPath(p, rim);
    }
    if (!head) {
      canvas.drawPath(_tail, _gold);
      canvas.drawPath(_tail2, _gold);
    }
    canvas.drawPath(_hatOut, _hatInk);
    canvas.drawPath(_hatIn, _cloth);
    canvas.save();
    canvas.clipPath(_hatIn);
    canvas.drawPath(_lobeArea, _lobe);
    canvas.drawPath(_lobeArea2, _lobe2);
    canvas.restore();
    canvas.drawPath(_folds, Paint()..color = const Color(0x8CE3C4AE));
    canvas.drawPath(_face, _faceInk);
    canvas.drawPath(_chin, _chinInk);
    canvas.drawPath(_band, _dark);
    canvas.drawPath(_rim, Paint()..color = const Color(0xFFD08A3E));
    if (awake < .5) {
      canvas.drawPath(_eye1, _dark);
      canvas.drawPath(_eye2, _dark);
    } else {
      for (final o in const [Offset(868, 650), Offset(1096, 618)]) {
        final h = 50 * awake;
        canvas.drawOval(Rect.fromCenter(center: o, width: 62, height: h * 1.7), _dark);
        canvas.drawCircle(o + Offset(12, -h * .36), 12, Paint()..color = Colors.white);
      }
    }
    canvas.drawPath(_smile, _dark);
    if (!head) {
      for (final s in _stars) {
        canvas.drawPath(s, _starInk);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GeniePainter old) => old.head != head || old.awake != awake;
}

/// The four-pointed sparkle of the logo.
Path star(Offset o, double r) {
  final p = Path()..moveTo(o.dx, o.dy - r);
  for (var i = 1; i <= 4; i++) {
    final a = -pi / 2 + i * pi / 2, m = a - pi / 4;
    p.quadraticBezierTo(o.dx + cos(m) * r * .18, o.dy + sin(m) * r * .18, o.dx + cos(a) * r, o.dy + sin(a) * r);
  }
  return p..close();
}
