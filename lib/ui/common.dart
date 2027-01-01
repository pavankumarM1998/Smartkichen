import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../logic/calendar.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../services/ai_service.dart';
import '../state.dart';
import 'art.dart';
import 'cook_screen.dart';
import 'frame.dart';
import 'genie_art.dart';
import 'recipe_screen.dart';

const gap = 16.0;

/// Room at the end of a tab for the genie button that floats above it.
const tabRoom = EdgeInsets.fromLTRB(gap, 14, gap, 104);

/// Whether the pages stand beside the side menu.
class Desk extends InheritedWidget {
  final bool on;
  const Desk({super.key, required this.on, required super.child});
  @override
  bool updateShouldNotify(Desk old) => on != old.on;
}

extension Room on BuildContext {
  bool get desk => dependOnInheritedWidgetOfExactType<Desk>()?.on ?? false;

  /// What [PageList] leaves free on the left and right. Lines stay short enough
  /// to read; cards side by side may use more of the page.
  EdgeInsets sides({bool wide = false, bool middle = false}) {
    final width = MediaQuery.sizeOf(this).width, most = wide ? 1272.0 : 640.0;
    if (!desk || middle) return EdgeInsets.symmetric(horizontal: max(0, (width - most) / 2));
    final left = deskEdge(width) - gap;
    return EdgeInsets.only(left: left, right: max(left, width - left - most));
  }

  /// The width for the content of a wide page.
  double get room => MediaQuery.sizeOf(this).width - sides(wide: true).horizontal - 2 * gap;

  /// Room for two columns. Phones held upright never have it.
  bool get two => room >= 720;

  /// How many cards fit side by side.
  int get cols => two ? ((room + 16) / 252).floor().clamp(2, 4) : 1;
}

/// Two columns where there is room, otherwise one below the other.
List<Widget> columns(BuildContext context, List<Widget> a, List<Widget> b, {int left = 1, int right = 1}) => !context.two
    ? [...a, ...b]
    : [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: left,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: a),
            ),
            const SizedBox(width: 36),
            Expanded(
              flex: right,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: b),
            ),
          ],
        ),
      ];

/// Rows of [n] cards, each row as tall as its tallest card. Separate rows, so
/// that of a long list only those in view are built.
List<Widget> gridRows(int n, List<Widget> cards, {double space = 16}) => n < 2
    ? cards
    : [
        for (var i = 0; i < cards.length; i += n)
          Padding(
            padding: EdgeInsets.only(bottom: space),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var k = 0; k < n; k++) ...[
                    if (k > 0) SizedBox(width: space),
                    Expanded(child: i + k < cards.length ? cards[i + k] : const SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          ),
      ];

/// Dishes one below the other, or as a wall of cards on a wide page.
List<Widget> dishRows(BuildContext context, List<Match> list, {void Function(Recipe)? onPick, bool big = true}) {
  final n = context.cols;
  return gridRows(n, [
    for (final (i, m) in list.indexed)
      RecipeRow(
        m,
        key: ValueKey(m.recipe.id),
        big: big && n == 1 && i == 0,
        card: n > 1,
        onTap: onPick == null ? null : () => onPick(m.recipe),
      ),
  ]);
}

/// Something wider than the page. A mouse can pull it as a finger does.
class Sideways extends StatelessWidget {
  final Widget child;
  const Sideways({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(
      scrollbars: false,
      dragDevices: {...ScrollConfiguration.of(context).dragDevices, PointerDeviceKind.mouse},
    ),
    child: child,
  );
}

/// Brings a photo a little closer while the mouse is on it.
class Closer extends StatefulWidget {
  final Widget Function(BuildContext context, double scale) builder;
  const Closer({super.key, required this.builder});
  @override
  State<Closer> createState() => _CloserState();
}

class _CloserState extends State<Closer> {
  bool on = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => on = true),
    onExit: (_) => setState(() => on = false),
    child: widget.builder(context, on && !MediaQuery.disableAnimationsOf(context) ? 1.05 : 1),
  );
}

class Close extends StatelessWidget {
  final double scale;
  final Widget child;
  const Close(this.scale, {super.key, required this.child});
  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedScale(scale: scale, duration: const Duration(milliseconds: 240), curve: Curves.easeOut, child: child),
  );
}

class PageList extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets padding;
  final ScrollController? controller;

  /// The green bar of a tab. It stays in view while the page scrolls.
  final Widget? bar;

  /// Uses the width of a large window, for cards side by side.
  final bool wide;

  /// Stays in the middle of a large window, like a chat.
  final bool middle;
  const PageList({
    super.key,
    this.wide = false,
    this.middle = false,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(gap, 14, gap, 32),
    this.controller,
    this.bar,
  });
  @override
  Widget build(BuildContext context) {
    final foot = MediaQuery.paddingOf(context).bottom;
    final list = CustomScrollView(
      controller: controller,
      slivers: [
        ?bar,
        SliverPadding(
          padding: padding + context.sides(wide: wide, middle: middle) + EdgeInsets.only(bottom: foot),
          sliver: SliverList.list(children: children),
        ),
      ],
    );
    // Text scrolls behind the phone's own buttons: soften it there, so that the
    // buttons stay easy to see. The strip is always in the tree, empty while the
    // keyboard is open: adding and removing it would rebuild the list, losing
    // the place on the page and the field being typed in.
    return Stack(
      children: [
        Positioned.fill(child: list),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: foot,
          child: IgnorePointer(child: ColoredBox(color: context.c.bg.withValues(alpha: .88))),
        ),
      ],
    );
  }
}

/// The green bar at the top of each tab, with the chef genie.
class TopBar extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  const TopBar(this.title, {super.key, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    final c = context.c, scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final back = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    if (context.desk) {
      return SliverAppBar(
        pinned: true,
        toolbarHeight: 44 + 32 * scale,
        titleSpacing: back ? null : deskEdge(MediaQuery.sizeOf(context).width),
        title: Semantics(header: true, child: Text(title)),
        actions: actions,
      );
    }
    return SliverAppBar(
      pinned: true,
      toolbarHeight: 40 + 26 * scale,
      titleSpacing: back ? 0 : gap,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
            decoration: BoxDecoration(color: const Color(0xFFFFF4DA), borderRadius: BorderRadius.circular(14)),
            child: const GeniePic(width: 42),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: c.onBar, fontSize: 24),
              ),
            ),
          ),
        ],
      ),
      actions: [...actions, const SizedBox(width: 6)],
    );
  }
}

/// A button with words in the green bar.
class BarButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  const BarButton(this.text, {super.key, required this.onPressed});
  @override
  Widget build(BuildContext context) {
    final on = Theme.of(context).appBarTheme.foregroundColor ?? context.c.onBar;
    return TextButton(
      style: TextButton.styleFrom(foregroundColor: on, disabledForegroundColor: on.withValues(alpha: .7)),
      onPressed: onPressed,
      child: Text(text),
    );
  }
}

/// Lets a card glide in the first time it is seen, not again on every scroll.
class Appear extends StatefulWidget {
  final String id;
  final int order;
  final Widget child;
  const Appear({super.key, required this.id, this.order = 0, required this.child});
  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> {
  static final _seen = <String>{};
  late final _first = _seen.add(widget.id);

  @override
  Widget build(BuildContext context) => !_first || MediaQuery.disableAnimationsOf(context)
      ? widget.child
      : widget.child
            .animate()
            .fadeIn(delay: (60 * widget.order).ms, duration: 320.ms, curve: Curves.easeOut)
            .slideY(begin: .08, end: 0, duration: 320.ms, curve: Curves.easeOutCubic);
}

/// A button bar at the bottom, clear of the phone's own back and home buttons.
class BottomBar extends StatelessWidget {
  final Widget child;
  const BottomBar({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(gap, 10, gap, MediaQuery.paddingOf(context).bottom + 12),
    child: child,
  );
}

class Heading extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;

  /// Space above it. None at the head of a column.
  final double top;
  const Heading(this.text, {super.key, this.action, this.onAction, this.top = 26});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
        ),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(gap),
    this.color,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? context.c.surface,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A page with nothing on it yet. With [says], the genie turns up and says it.
class Empty extends StatelessWidget {
  final IconData icon;
  final String title, body;
  final String? says;
  final List<Widget> actions;
  const Empty({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
    this.says,
  });
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(
        children: [
          if (says != null) GenieSays(says!) else Icon(icon, size: 46, color: context.c.leaf),
          const SizedBox(height: 12),
          Text(title, style: t.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            body,
            style: t.bodyMedium?.copyWith(color: context.c.soft),
            textAlign: TextAlign.center,
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 18),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: actions),
          ],
        ],
      ),
    );
  }
}

/// The chef genie pops up with a speech bubble.
class GenieSays extends StatelessWidget {
  final String text;
  final double width;
  const GenieSays(this.text, {super.key, this.width = 168});
  @override
  Widget build(BuildContext context) {
    final c = context.c, still = MediaQuery.disableAnimationsOf(context);
    final Widget genie = GeniePic(width: width);
    final Widget bubble = Container(
      constraints: const BoxConstraints(maxWidth: 300),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: ShapeDecoration(
        color: c.dark ? c.raised : const Color(0xFFFFF4DA),
        shape: const _Bubble(),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: c.goldInk),
      ),
    );
    return Column(
      children: [
        if (still) bubble else bubble.animate().fadeIn(delay: 260.ms, duration: 260.ms),
        const SizedBox(height: 12),
        if (still)
          genie
        else
          genie
              .animate()
              .fadeIn(duration: 200.ms)
              .scaleXY(begin: .5, end: 1, duration: 620.ms, curve: Curves.elasticOut, alignment: Alignment.bottomCenter),
      ],
    );
  }
}

/// A rounded box with a small tail in the middle of its lower edge.
class _Bubble extends OutlinedBorder {
  const _Bubble();
  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) => Path()
    ..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(18)))
    ..moveTo(r.center.dx - 9, r.bottom - 1)
    ..lineTo(r.center.dx + 2, r.bottom + 10)
    ..lineTo(r.center.dx + 9, r.bottom - 1)
    ..close();
  @override
  Path getInnerPath(Rect r, {TextDirection? textDirection}) => getOuterPath(r);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  _Bubble copyWith({BorderSide? side}) => this;
  @override
  _Bubble scale(double t) => this;
}

class CountStepper extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  final String semantic;
  const CountStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semantic,
    this.min = 1,
    this.max = 20,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$semantic: $value',
    child: Container(
      decoration: BoxDecoration(
        color: context.c.raised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.c.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
            tooltip: context.tr('Fewer', 'తగ్గించు'),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
            tooltip: context.tr('More', 'పెంచు'),
          ),
        ],
      ),
    ),
  );
}

void toast(BuildContext context, String text, {String? action, VoidCallback? onAction, int? seconds}) {
  final m = ScaffoldMessenger.of(context);
  m.clearSnackBars();
  m.showSnackBar(
    SnackBar(
      content: Text(text),
      persist: false,
      duration: Duration(seconds: seconds ?? (action == null ? 3 : 6)),
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction!),
    ),
  );
}

const _cuisines = {
  'Indian': 'భారతీయ వంట',
  'Andhra': 'ఆంధ్ర వంట',
  'Telangana': 'తెలంగాణ వంట',
  'Tamil': 'తమిళ వంట',
  'Karnataka': 'కర్ణాటక వంట',
  'Kerala': 'కేరళ వంట',
  'South Indian': 'దక్షిణాది వంట',
  'North Indian': 'ఉత్తరాది వంట',
  'Punjabi': 'పంజాబీ వంట',
  'Uttar Pradesh': 'ఉత్తరప్రదేశ్ వంట',
  'Rajasthani': 'రాజస్థానీ వంట',
  'Goan': 'గోవా వంట',
  'Odia': 'ఒడియా వంట',
  'Bihari': 'బిహారీ వంట',
  'Kashmiri': 'కశ్మీరీ వంట',
  'Madhya Pradesh': 'మధ్యప్రదేశ్ వంట',
  'North East': 'ఈశాన్య రాష్ట్రాల వంట',
  'Everyday': 'రోజువారీ వంట',
  'Gujarati': 'గుజరాతీ వంట',
  'Bengali': 'బెంగాలీ వంట',
  'Maharashtrian': 'మహారాష్ట్ర వంట',
  'Indo-Chinese': 'ఇండో చైనీస్',
  'Italian': 'ఇటాలియన్',
  'Mediterranean': 'మెడిటరేనియన్',
  'Asian': 'ఆసియా వంట',
  'Global': 'విదేశీ వంట',
  'Home': 'ఇంటి వంట',
};
String cuisineName(BuildContext context, String c) => context.tr(c, _cuisines[c] ?? c);

/// Hands text to another app. A browser without a share menu copies it.
Future<void> shareText(BuildContext context, String text) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, mailToFallbackEnabled: !kIsWeb));
  } catch (_) {
    if (!kIsWeb) rethrow;
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, trIn(context.appRead.lang, 'Copied. Paste it into a message.', 'కాపీ అయింది. సందేశంలో పేస్ట్ చేయండి.'));
  }
}

/// Turning reminders on needs the phone's permission first.
Future<void> setReminders(BuildContext context, bool on) async {
  final a = context.appRead;
  if (on && !await a.reminders.askPermission()) {
    if (context.mounted) {
      toast(
        context,
        trIn(a.lang, 'Allow notifications for CookGenie in phone settings', 'ఫోన్ సెట్టింగ్స్‌లో CookGenie నోటిఫికేషన్లు ఆన్ చేయండి'),
      );
    }
    return;
  }
  a.setProfile(a.profile.copyWith(reminders: on, offered: true));
}

/// Comes up from the bottom edge, or opens in the middle of a large window.
Future<T?> sheet<T>(BuildContext context, Widget Function(BuildContext) builder) => context.desk
    ? showDialog<T>(
        context: context,
        builder: (c) => Dialog(
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(padding: const EdgeInsets.only(top: 26, bottom: 4), child: builder(c)),
        ),
      )
    : showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 640),
        builder: (c) => Padding(
          // The keyboard, or the phone's back and home buttons.
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom + MediaQuery.paddingOf(c).bottom),
          child: builder(c),
        ),
      );

/// For a page that needs the whole window, without the side menu.
const fullWindow = Object();

/// A page with its address, if it has one: a dish can be opened by a link.
MaterialPageRoute<T> pageRoute<T>(Widget page, {Object? about}) => MaterialPageRoute<T>(
  settings: RouteSettings(
    name: page is RecipeScreen ? '/dish/${Uri.encodeComponent(page.recipe.id)}' : null,
    arguments: page is CookScreen ? fullWindow : about,
  ),
  builder: (_) => page,
);

Future<T?> go<T>(BuildContext context, Widget page) {
  // Otherwise the keyboard comes back up on return, over the results.
  FocusManager.instance.primaryFocus?.unfocus();
  return Navigator.of(context).push<T>(pageRoute(page));
}

String mealIn(String lang, Meal m, {bool ramadan = false}) => switch (m) {
  Meal.breakfast when ramadan => trIn(lang, 'Suhoor', 'సహరీ'),
  Meal.dinner when ramadan => trIn(lang, 'Iftar', 'ఇఫ్తార్'),
  Meal.breakfast => trIn(lang, 'Breakfast', 'అల్పాహారం'),
  Meal.tiffin => trIn(lang, 'Tiffin box', 'టిఫిన్ బాక్స్'),
  Meal.lunch => trIn(lang, 'Lunch', 'మధ్యాహ్నం'),
  Meal.snack => trIn(lang, 'Snack', 'చిరుతిండి'),
  Meal.dinner => trIn(lang, 'Dinner', 'రాత్రి'),
};

/// [day] matters in Ramadan, when the meals have their own names.
String mealName(BuildContext c, Meal m, [DateTime? day]) =>
    mealIn(c.app.lang, m, ramadan: day != null && ramadanOn(c.app.profile, day));

const _days = [
  ('Mon', 'సోమ'), ('Tue', 'మంగళ'), ('Wed', 'బుధ'), ('Thu', 'గురు'), ('Fri', 'శుక్ర'), ('Sat', 'శని'), ('Sun', 'ఆది'), //
];
const _months = [
  ('Jan', 'జన'), ('Feb', 'ఫిబ్ర'), ('Mar', 'మార్చి'), ('Apr', 'ఏప్రి'), ('May', 'మే'), ('Jun', 'జూన్'), //
  ('Jul', 'జులై'), ('Aug', 'ఆగ'), ('Sep', 'సెప్టె'), ('Oct', 'అక్టో'), ('Nov', 'నవం'), ('Dec', 'డిసెం'),
];

/// 1 is Monday.
String weekdayName(BuildContext c, int d) => c.tr(_days[d - 1].$1, _days[d - 1].$2);
String monthName(BuildContext c, DateTime m) => c.tr(_months[m.month - 1].$1, _months[m.month - 1].$2);

String dayMonth(BuildContext c, DateTime d) => '${d.day} ${monthName(c, d)}';

String dayLabel(BuildContext c, DateTime d) => switch (daysBetween(DateTime.now(), d)) {
  0 => c.tr('Today', 'ఈరోజు'),
  1 => c.tr('Tomorrow', 'రేపు'),
  _ => '${weekdayName(c, d.weekday)} ${d.day}',
};

/// What to do differently for one person, or null when nothing is needed.
String? fitText(PersonFit f, String lang) {
  final what = f.because.map((i) => i.label(lang).toLowerCase()).join(', ');
  return switch (f.fit) {
    Fit.ok => null,
    Fit.never => trIn(lang, 'cannot have this ({0})', 'ఇది తినకూడదు ({0})', [what]),
    Fit.leaveOut => trIn(lang, 'leave out {0}', '{0} వేయకండి', [what]),
    Fit.mild => trIn(lang, 'set some aside before the chilli goes in', 'కారం వేసే ముందు కొంచెం పక్కన తీయండి'),
    Fit.smallPortion => trIn(lang, 'less rice or roti, more vegetables', 'అన్నం లేదా రొట్టె తగ్గించి కూర ఎక్కువ పెట్టండి'),
    Fit.notSweet => trIn(lang, 'sweet, better to skip', 'ఇది తీపి, తినకపోవడం మంచిది'),
    Fit.extraProtein => trIn(lang, 'add a bowl of dal or sprouts', 'ఒక గిన్నె పప్పు లేదా మొలకలు కలపండి'),
  };
}

String levelName(BuildContext c, int l) => switch (l) {
  1 => c.tr('Easy', 'సులభం'),
  2 => c.tr('Medium', 'మధ్యస్థం'),
  _ => c.tr('Needs practice', 'కొంచెం కష్టం'),
};

String minutes(BuildContext c, int m) => m < 60
    ? c.tr('{0} min', '{0} ని.', [m])
    : m % 60 == 0
    ? c.tr('{0} h', '{0} గం.', [m ~/ 60])
    : c.tr('{0} h {1} min', '{0} గం. {1} ని.', [m ~/ 60, m % 60]);

String daysText(BuildContext c, int d) => d < 0
    ? c.tr('Expired', 'గడువు దాటింది')
    : d == 0
    ? c.tr('Use today', 'ఈరోజే వాడండి')
    : d == 1
    ? c.tr('1 day left', '1 రోజు ఉంది')
    : c.tr('{0} days left', '{0} రోజులు ఉంది', [d]);

String dietName(BuildContext c, Diet d) => switch (d) {
  Diet.everything => c.tr('Everything', 'అన్నీ తింటాం'),
  Diet.eggetarian => c.tr('Veg + egg', 'శాకాహారం + గుడ్డు'),
  Diet.vegetarian => c.tr('Vegetarian', 'శాకాహారం'),
  Diet.vegan => c.tr('Vegan', 'వీగన్'),
  Diet.jain => c.tr('Jain', 'జైన్'),
};

String healthName(BuildContext c, HealthMode h) => switch (h) {
  HealthMode.none => c.tr('No goal', 'ఏమీ లేదు'),
  HealthMode.highProtein => c.tr('High protein', 'ఎక్కువ ప్రోటీన్'),
  HealthMode.lowCarb => c.tr('Low carb', 'తక్కువ పిండి పదార్థాలు'),
  HealthMode.diabetic => c.tr('Diabetic friendly', 'మధుమేహానికి అనుకూలం'),
  HealthMode.light => c.tr('Light meals', 'తేలికపాటి భోజనం'),
};

String allergyName(BuildContext c, String a) => switch (a) {
  'dairy' => c.tr('Milk', 'పాలు'),
  'gluten' => c.tr('Gluten', 'గ్లూటెన్'),
  'nuts' => c.tr('Tree nuts', 'జీడిపప్పు, బాదం'),
  'peanut' => c.tr('Peanut', 'వేరుశనగ'),
  'egg' => c.tr('Egg', 'గుడ్డు'),
  'soy' => c.tr('Soy', 'సోయా'),
  'fish' => c.tr('Fish', 'చేపలు'),
  'shellfish' => c.tr('Prawns, crab', 'రొయ్యలు, పీతలు'),
  'sesame' => c.tr('Sesame', 'నువ్వులు'),
  _ => c.tr('Mustard', 'ఆవాలు'),
};

String aiErrorText(BuildContext c, Object e) {
  final kind = e is AiException ? e.kind : AiError.failed;
  return switch (kind) {
    AiError.noKey => c.tr('Turn on AI in Settings first.', 'ముందు సెట్టింగ్స్‌లో AI ఆన్ చేయండి.'),
    AiError.badKey => c.tr('That key was not accepted. Check it in Settings.', 'ఈ కీ పనిచేయలేదు. సెట్టింగ్స్‌లో సరిచూడండి.'),
    AiError.credit => c.tr('Your Claude account is out of credit. Add credit on the Claude Console.', 'మీ Claude ఖాతాలో క్రెడిట్ అయిపోయింది. Claude Console‌లో జోడించండి.'),
    AiError.busy => c.tr('The AI is busy. Try again in a minute.', 'AI బిజీగా ఉంది. ఒక నిమిషం తర్వాత ప్రయత్నించండి.'),
    AiError.offline => c.tr('No internet connection.', 'ఇంటర్నెట్ లేదు.'),
    AiError.refused => c.tr('The AI could not answer that. Try different words.', 'దీనికి AI సమాధానం ఇవ్వలేదు. వేరేలా అడగండి.'),
    AiError.limit => c.tr(
      'The free AI has done all it can for today. It starts again tomorrow morning.',
      'ఈరోజు ఉచిత AI పని అయిపోయింది. రేపు ఉదయం మళ్ళీ మొదలవుతుంది.',
    ),
    AiError.yours => c.tr(
      'You have used today\'s share of the free AI. Try again tomorrow.',
      'ఈరోజు మీ వంతు ఉచిత AI అయిపోయింది. రేపు మళ్ళీ ప్రయత్నించండి.',
    ),
    AiError.failed => c.tr('Something went wrong with the AI. Try again.', 'AI లో సమస్య వచ్చింది. మళ్ళీ ప్రయత్నించండి.'),
  };
}

/// Runs an AI request behind a dialog that can be cancelled.
Future<T?> withGenie<T>(BuildContext context, String doing, Future<T> Function() work) async {
  var open = true;
  final nav = Navigator.of(context, rootNavigator: true);
  final shown = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text(doing, textAlign: TextAlign.center, style: Theme.of(c).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            c.tr('This can take up to a minute.', 'దీనికి ఒక నిమిషం పట్టవచ్చు.'),
            textAlign: TextAlign.center,
            style: Theme.of(c).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [TextButton(onPressed: () => nav.pop(), child: Text(c.tr('Cancel', 'రద్దు')))],
    ),
  ).then((_) => open = false);
  try {
    final r = await work();
    if (!open) return null;
    nav.pop();
    await shown;
    return r;
  } catch (e) {
    debugPrint('AI: $e');
    if (!open) return null;
    nav.pop();
    await shown;
    if (context.mounted) toast(context, aiErrorText(context, e));
    return null;
  }
}

/// One dish in a list: drawing, name, time and what is missing.
/// The flame and, on the recipe page, the time of a step.
class StepFacts extends StatelessWidget {
  final RecipeStep step;
  final bool time;
  const StepFacts(this.step, {super.key, this.time = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme, h = step.heat;
    Widget fact(IconData icon, Color col, String s) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: col),
        const SizedBox(width: 4),
        Flexible(child: Text(s, style: t.labelMedium?.copyWith(color: col))),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        if (h != null)
          fact(
            Icons.local_fire_department,
            c.chilli,
            switch (h) {
              Heat.low => context.tr('Low flame', 'సన్న మంట'),
              Heat.medium => context.tr('Medium flame', 'మధ్యస్థ మంట'),
              Heat.high => context.tr('High flame', 'పెద్ద మంట'),
            },
          ),
        if (time && step.minutes != null) fact(Icons.timer_outlined, c.leaf, minutes(context, step.minutes!)),
      ],
    );
  }
}

/// How to tell that a step went right.
class StepSign extends StatelessWidget {
  final String text;
  final bool large;
  const StepSign(this.text, {super.key, this.large = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.turmeric.withValues(alpha: c.dark ? .14 : .18), c.surface),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.visibility_outlined, size: large ? 24 : 19, color: c.soft),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: large ? t.titleMedium : t.bodyMedium)),
        ],
      ),
    );
  }
}

class RecipeRow extends StatelessWidget {
  final Match match;
  final VoidCallback? onTap;

  /// The first dish of a list is shown large.
  final bool big;

  /// The photo above the words, for cards side by side.
  final bool card;
  const RecipeRow(this.match, {super.key, this.onTap, this.big = false, this.card = false});

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, t = Theme.of(context).textTheme;
    final r = match.recipe, lang = app.lang;
    final String line;
    final Color col;
    if (match.ready) {
      line = context.tr('You have everything', 'అన్నీ ఉన్నాయి');
      col = c.leaf;
    } else {
      final some = {for (final p in match.rescues) ingKey(p.ingId, p.name)};
      final names = match.missing
          .take(2)
          .map((i) {
            final name = i.label(lang).toLowerCase();
            return some.contains(ingKey(i.ingId, i.name)) ? context.tr('more {0}', 'ఇంకా {0}', [name]) : name;
          })
          .join(', ');
      final more = match.missing.length - 2;
      line = more > 0
          ? context.tr('Need {0} + {1}', '{0} + {1} కావాలి', [names, more])
          : context.tr('Need {0}', '{0} కావాలి', [names]);
      col = c.soft;
    }
    final open = onTap ?? () => go(context, RecipeScreen(r));
    final uses = match.rescues.isEmpty
        ? null
        : context.tr('Uses up {0}', '{1} వాడేయవచ్చు', [match.rescues.first.label(lang).toLowerCase(), match.rescues.first.label(lang)]);
    final facts = '${minutes(context, r.minutes)}  ·  ${perServing(r).kcal.round()} kcal';
    if (big) {
      return Appear(
        id: 'big-${r.id}',
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: DishCard(r, facts: facts, onTap: open, line: line, lineColor: col, warn: uses),
        ),
      );
    }
    final words = [
      Text(r.title(lang), style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 3),
      Text(facts, style: t.bodySmall),
      const SizedBox(height: 5),
      Text(line, style: t.labelMedium?.copyWith(color: col), maxLines: 1, overflow: TextOverflow.ellipsis),
      if (uses != null)
        Text(uses, style: t.labelMedium?.copyWith(color: c.chilli), maxLines: 1, overflow: TextOverflow.ellipsis),
    ];
    if (card) {
      return Appear(
        id: r.id,
        child: Lifted(
          child: Closer(
            builder: (context, scale) => Panel(
              padding: EdgeInsets.zero,
              onTap: open,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: 4 / 3, child: Close(scale, child: DishArt(r, size: 230))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: words),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Appear(
      id: r.id,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Lifted(
          child: Panel(
            padding: const EdgeInsets.all(10),
            onTap: open,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 112,
                      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 100), child: DishArt(r, size: 118)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: words,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A soft shadow under a card. At night cards stand out by colour instead.
class Lifted extends StatelessWidget {
  final Widget child;
  const Lifted({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        if (!context.c.dark)
          const BoxShadow(color: Color(0x140B3B2A), blurRadius: 18, offset: Offset(0, 6)),
      ],
    ),
    child: child,
  );
}

/// The large recipe card: photo, facts, name in gold, who it is for.
class DishCard extends StatelessWidget {
  final Recipe recipe;
  final String facts;
  final VoidCallback onTap;
  final String? line, warn;
  final Color? lineColor;
  final int? people;

  /// Sits on the corner of the photo.
  final Widget? corner;
  final List<Widget> actions;
  const DishCard(
    this.recipe, {
    super.key,
    required this.facts,
    required this.onTap,
    this.line,
    this.lineColor,
    this.warn,
    this.people,
    this.corner,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, t = Theme.of(context).textTheme, r = recipe;
    Widget fact(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 16, backgroundColor: c.leaf, child: Icon(icon, size: 18, color: c.onLeaf)),
        const SizedBox(width: 8),
        Flexible(child: Text(text, style: t.titleSmall)),
      ],
    );
    return Lifted(
      child: Panel(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: DecoratedBox(
          // The colour of the dish shines through behind the photo.
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: const Alignment(0, .1),
              colors: [Color(r.color).withValues(alpha: c.dark ? .30 : .38), Color(r.color).withValues(alpha: 0)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(aspectRatio: 1.55, child: DishArt(r, size: 330)),
                    ),
                    if (corner != null) PositionedDirectional(top: 6, end: 6, child: corner!),
                  ],
                ),
                const SizedBox(height: 12),
                Text(facts, style: t.bodySmall?.copyWith(color: c.ink)),
                const SizedBox(height: 4),
                Text(r.title(app.lang), style: t.titleLarge?.copyWith(color: c.goldInk, fontSize: 23)),
                if (line != null) ...[
                  const SizedBox(height: 4),
                  Text(line!, style: t.bodyMedium?.copyWith(color: lineColor), maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                if (warn != null) ...[
                  const SizedBox(height: 2),
                  Text(warn!, style: t.labelMedium?.copyWith(color: c.chilli)),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  children: [
                    fact(Icons.people_outline, context.tr('For {0}', '{0} మందికి', [people ?? app.profile.people])),
                    fact(Icons.checklist, context.tr('{0} ingredients', '{0} పదార్థాలు', [r.ings.length])),
                  ],
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (_Slim.of(context))
                    for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(height: 8), SizedBox(width: double.infinity, child: a)]
                  else
                    Row(
                      children: [
                        for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: a)],
                      ],
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cards side by side that come to rest one at a time. As tall as the tallest,
/// so that long names and large letters always fit.
class CardRail extends StatelessWidget {
  final List<Widget> cards;
  const CardRail(this.cards, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (cards.isEmpty) return const SizedBox.shrink();
      // All of them in view where there is room.
      if (box.maxWidth >= 720) {
        final n = max(3, cards.length);
        final w = (box.maxWidth - 16 * (n - 1)) / n;
        if (w >= 250) return _Slim(on: w < 330, child: gridRows(n, cards, space: 16).single);
      }
      if (cards.length < 2) return cards.single;
      final w = (box.maxWidth * .9).clamp(0.0, 400.0);
      return Sideways(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          physics: _Snap(w + 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, card) in cards.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  SizedBox(width: w, child: card),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Says whether the cards of a rail are too narrow for two buttons in a row.
class _Slim extends InheritedWidget {
  final bool on;
  const _Slim({required this.on, required super.child});
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Slim>()?.on ?? false;
  @override
  bool updateShouldNotify(_Slim old) => old.on != on;
}

class _Snap extends ScrollPhysics {
  final double extent;
  const _Snap(this.extent, {super.parent});
  @override
  _Snap applyTo(ScrollPhysics? ancestor) => _Snap(extent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if (position.outOfRange) return super.createBallisticSimulation(position, velocity);
    final tol = toleranceFor(position);
    var page = position.pixels / extent;
    if (velocity < -tol.velocity) page -= .5;
    if (velocity > tol.velocity) page += .5;
    final to = (page.roundToDouble() * extent).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((to - position.pixels).abs() < tol.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, to, velocity, tolerance: tol);
  }

  @override
  bool get allowImplicitScrolling => false;
}
