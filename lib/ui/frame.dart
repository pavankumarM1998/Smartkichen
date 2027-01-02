import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../services/browser.dart';
import '../state.dart';
import 'common.dart';
import 'genie_art.dart';
import 'genie_screen.dart';

/// Whether there is room for a side menu: on computers, and on tablets held
/// sideways. A phone on its side is wide too, but hardly higher than a hand.
bool isDesk(Size s) => s.width >= 900 && s.height >= 480;

/// The five tabs, in the order of the bottom bar.
List<(IconData, String)> tabs(BuildContext c) => [
  (Icons.kitchen_outlined, c.tr('Kitchen', 'వంటిల్లు')),
  (Icons.soup_kitchen_outlined, c.tr('Cook', 'వంటలు')),
  (Icons.calendar_month_outlined, c.tr('Plan', 'ప్లాన్')),
  (Icons.shopping_basket_outlined, c.tr('Shop', 'కొనాలి')),
  (Icons.person_outline, c.tr('Profile', 'ప్రొఫైల్')),
];

/// What the side menu needs to know about the pages beside it.
class Pages extends NavigatorObserver with ChangeNotifier {
  final _open = <Route<dynamic>>[];

  Route<dynamic>? get top => _open.lastOrNull;

  /// A dialog or a sheet is open, which darkens what is behind it.
  bool get dimmed => _open.any((r) => r is ModalRoute && r.barrierColor != null);

  /// A page that wants the whole window, such as cooking step by step.
  bool get full => _open.any((r) => r.settings.arguments == fullWindow);

  /// The dish that is open, by its address.
  String? get dish => [
    for (final r in _open)
      if (Uri.tryParse(r.settings.name ?? '')?.pathSegments case ['dish', final id]) id,
  ].lastOrNull;

  // Pages also open while the app is being built, when nobody may be told.
  void _changed() => scheduleMicrotask(notifyListeners);

  @override
  void didPush(Route route, Route? previousRoute) {
    _open.add(route);
    _changed();
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    _open.remove(route);
    _changed();
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    _open.remove(route);
    _changed();
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    final i = oldRoute == null ? -1 : _open.indexOf(oldRoute);
    if (newRoute != null) i < 0 ? _open.add(newRoute) : _open[i] = newRoute;
    _changed();
  }

  /// Goes back to the tabs. A page with unsaved words asks first, and then it
  /// stays: false.
  Future<bool> home() async {
    while (_open.length > 1) {
      final n = _open.length;
      await navigator?.maybePop();
      if (_open.length >= n) return false;
    }
    return true;
  }
}

/// The order in which the Tab key goes through a page: as people read. A browser
/// may ask for it before anything has its place, and then it is the order of
/// the widgets.
class _Order extends ReadingOrderTraversalPolicy {
  @override
  Iterable<FocusNode> sortDescendants(Iterable<FocusNode> descendants, FocusNode currentNode) =>
      descendants.every(
        (n) => switch (n.context?.findRenderObject()) {
          final RenderBox b => b.hasSize,
          null => false,
          _ => true,
        },
      )
      ? super.sortDescendants(descendants, currentNode)
      : descendants;
}

/// Puts the side menu beside the pages when the window is wide. The tree keeps
/// its shape either way, so that nothing is lost when a window is made smaller.
class Frame extends StatelessWidget {
  final Pages pages;
  final Widget child;
  const Frame({super.key, required this.pages, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context), desk = isDesk(media.size) && context.app.profile.onboarded;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: pages,
      builder: (context, _) {
        if (kIsWeb) {
          final app = context.app, dish = pages.dish == null ? null : app.recipe(pages.dish!);
          // After Flutter has written its own title.
          scheduleMicrotask(() {
            nameWindow(dish == null ? 'CookGenie' : '${dish.title(app.lang)} · CookGenie');
            final bar = desk ? SideMenu.ground(context.c) : theme.appBarTheme.backgroundColor ?? context.c.bar;
            tintWindow((app.profile.onboarded ? bar : context.c.bg).toARGB32() & 0xffffff);
          });
        }
        final menu = desk && !pages.full;
        final side = menu ? 236 * media.textScaler.scale(1).clamp(1.0, 1.35) + media.padding.left : 0.0;
        final inside = media.removePadding(removeLeft: menu);
        final width = media.size.width - side;
        return Theme(
          data: desk ? deskTheme(theme, deskEdge(width)) : theme,
          child: FocusTraversalGroup(
            policy: _order,
            child: Desk(
              on: desk,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: side, child: menu ? SideMenu(pages) : null),
                  Expanded(
                    // A page hides what was painted before it from screen readers.
                    // That must end here, or it hides the side menu too.
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      child: MediaQuery(
                        data: inside.copyWith(size: Size(width, media.size.height)),
                        child: CallbackShortcuts(
                          bindings: {
                            // Back, as people expect from a program.
                            const SingleActivator(LogicalKeyboardKey.escape): () {
                              if (pages._open.length > 1) pages.navigator?.maybePop();
                            },
                          },
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static final _order = _Order();
}

class SideMenu extends StatelessWidget {
  final Pages pages;
  const SideMenu(this.pages, {super.key});

  static Color ground(Palette c) => c.dark ? const Color(0xFF0F2A21) : const Color(0xFF0B5C41);

  Future<void> _to(BuildContext context, int i) async {
    final app = context.appRead;
    // A message left over from one page would cover the buttons of the next.
    ScaffoldMessenger.of(context).clearSnackBars();
    if (await pages.home()) app.tab.value = i;
  }

  void _genie() {
    if (pages.top?.settings.arguments == GenieScreen) return;
    pages.navigator?.push(pageRoute<void>(const GenieScreen(), about: GenieScreen));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme, app = context.app;
    final toBuy = app.shopping.where((s) => !s.done).length;
    const ink = Color(0xFFF3FAF6);
    final top = pages.top, dim = pages.dimmed;
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            excluding: dim,
            child: Material(
              color: ground(c),
              child: SafeArea(
                right: false,
                child: ValueListenableBuilder(
                  valueListenable: app.tab,
                  builder: (context, at, _) => CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 16, 22),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF4DA),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: const GeniePic(width: 42),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    'CookGenie',
                                    style: t.headlineMedium?.copyWith(color: const Color(0xFFFFE9B0), fontSize: 25),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverList.list(
                        children: [
                          for (final (i, (icon, name)) in tabs(context).indexed)
                            _Item(
                              icon: icon,
                              name: name,
                              on: i == at,
                              count: i == 3 ? toBuy : 0,
                              onTap: () => _to(context, i),
                            ),
                        ],
                      ),
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 20, 14, 18),
                            child: Semantics(
                              button: true,
                              child: Material(
                                color: const Color(0xFFFFF4DA),
                                shape: const StadiumBorder(side: BorderSide(color: Color(0xFFD59A1E), width: 2)),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _genie,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(14, 6, 16, 6),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const GeniePic(width: 40),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            context.tr('Ask Genie', 'జీనీని అడగండి'),
                                            style: t.labelLarge?.copyWith(color: const Color(0xFF4A1206)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // A dialog darkens the whole window, not only the page.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !dim,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () {
                if (top is ModalRoute && top.barrierDismissible) pages.navigator?.maybePop();
              },
              child: AnimatedOpacity(
                opacity: dim ? 1 : 0,
                duration: const Duration(milliseconds: 160),
                child: const ColoredBox(color: Colors.black54),
              ),
            ),
          ),
        ),
        if (c.dark)
          Positioned(top: 0, bottom: 0, right: 0, width: 1, child: ColoredBox(color: ink.withValues(alpha: .08))),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String name;
  final bool on;
  final int count;
  final VoidCallback onTap;
  const _Item({required this.icon, required this.name, required this.on, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, c = context.c;
    final ink = on ? Colors.white : const Color(0xFFD5E9E0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? Colors.white.withValues(alpha: .15) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: Colors.white.withValues(alpha: .07),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(
                children: [
                  Icon(icon, color: on ? const Color(0xFFFFD873) : ink, size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      name,
                      style: t.labelLarge?.copyWith(color: ink, fontWeight: on ? FontWeight.w700 : FontWeight.w600),
                    ),
                  ),
                  if (count > 0)
                    Container(
                      constraints: const BoxConstraints(minWidth: 24),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(color: c.turmeric, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        '$count',
                        textAlign: TextAlign.center,
                        style: t.labelSmall?.copyWith(color: const Color(0xFF2A1D05)),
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

/// How far the words of a page stand from the side menu. Beside a back button
/// they start at the same place.
double deskEdge(double width) => width >= 960 ? 64 : max(24, (width - 832) / 2);
