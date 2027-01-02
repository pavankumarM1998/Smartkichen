import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/fonts.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'state.dart';
import 'ui/cook_tab.dart';
import 'ui/common.dart';
import 'ui/explore.dart';
import 'ui/frame.dart';
import 'ui/genie_art.dart';
import 'ui/genie_screen.dart';
import 'ui/kitchen_tab.dart';
import 'ui/onboarding.dart';
import 'ui/opening.dart';
import 'ui/plan_tab.dart';
import 'ui/profile_tab.dart';
import 'ui/shop_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keeps the photos of the last few pages; the rest load again from the app itself.
  // The number counts most: a small photo takes about three times its size on the graphics chip.
  // A computer shows many at once, and has the room.
  PaintingBinding.instance.imageCache
    ..maximumSize = kIsWeb ? 120 : 40
    ..maximumSizeBytes = (kIsWeb ? 120 : 40) << 20;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Anek'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final app = AppState(await SharedPreferences.getInstance());
  if (kIsWeb) await loadLetters(app.lang);
  // In a browser the opening is for the first visit: a page is opened far more often than an app is started.
  runApp(CookGenie(app, opening: !kIsWeb || !app.profile.onboarded && Uri.base.fragment.length < 2));
  app.loadKey();
  app.loadPhotos();
  app.loadAccount();
  app.loadNewDishes();
  app.refreshPhone();
  if (kIsWeb) Timer(const Duration(milliseconds: 1500), loadAllLetters);
}

class CookGenie extends StatefulWidget {
  final AppState state;

  /// Plays the opening first.
  final bool opening;
  const CookGenie(this.state, {super.key, this.opening = false});
  @override
  State<CookGenie> createState() => _CookGenieState();
}

class _CookGenieState extends State<CookGenie> {
  final pages = Pages();

  static Route<void> get _home =>
      MaterialPageRoute(settings: const RouteSettings(name: '/'), builder: (_) => const _Home());

  /// The page behind an address such as /dish/pongal.
  static Route<void>? _link(String? name) => switch (Uri.tryParse(name ?? '')?.pathSegments) {
    ['dish', final id] => MaterialPageRoute(
      settings: RouteSettings(name: name),
      builder: (_) => DishLink(id),
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) => AppScope(
    state: widget.state,
    child: Builder(
      builder: (context) {
        final p = context.app.profile;
        return MaterialApp(
          title: 'CookGenie',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Palette.light),
          darkTheme: buildTheme(Palette.night),
          themeMode: ThemeMode.values.byName(p.theme),
          locale: Locale(p.lang),
          supportedLocales: [for (final l in languages.keys) Locale(l)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // The phone's back and home buttons sit on the app's own colour.
          builder: (context, child) {
            final Widget page = Frame(pages: pages, child: child!);
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion(
              value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                systemNavigationBarContrastEnforced: false,
              ),
              child: widget.opening ? Opening(child: page) : page,
            );
          },
          navigatorObservers: [pages],
          // A link opens its dish on top of the kitchen, so that back leads there.
          onGenerateInitialRoutes: (name) => [_home, ?_link(name)],
          onGenerateRoute: (s) => s.name == '/' ? _home : _link(s.name),
          onUnknownRoute: (_) => MaterialPageRoute<void>(builder: (_) => const DishLink('')),
        );
      },
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home();
  @override
  Widget build(BuildContext context) => context.app.profile.onboarded ? const Shell() : const Onboarding();
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late final ValueNotifier<int> _tab = context.appRead.tab;
  int get tab => _tab.value;
  late final AppLifecycleListener _life;

  void _turned() => setState(() {});

  @override
  void initState() {
    super.initState();
    _tab.addListener(_turned);
    // Leaving the app: don't wait with the backup.
    // Coming back to it, perhaps days later: look for dishes that came meanwhile.
    _life = AppLifecycleListener(
      onHide: () => context.appRead.backUpIfNeeded(),
      onShow: () => context.appRead.loadNewDishes(),
    );
  }

  @override
  void dispose() {
    _tab.removeListener(_turned);
    _life.dispose();
    super.dispose();
  }

  void _to(int i) {
    // A message left over from one tab would cover the buttons of the next.
    if (i != tab) ScaffoldMessenger.of(context).clearSnackBars();
    _tab.value = i;
  }

  @override
  Widget build(BuildContext context) {
    final toBuy = context.app.shopping.where((s) => !s.done).length, desk = context.desk;
    Widget basket(IconData i) => Badge(
      isLabelVisible: toBuy > 0,
      label: Text('$toBuy'),
      backgroundColor: context.c.chilli,
      child: Icon(i),
    );
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) _to(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: tab,
          children: [
            KitchenTab(onCook: () => _to(1), onPlan: () => _to(2)),
            const CookTab(),
            PlanTab(onShop: () => _to(3)),
            ShopTab(onPlan: () => _to(2)),
            const ProfileTab(),
          ],
        ),
        // On a wide window both are in the side menu.
        floatingActionButton: tab < 3 && !desk
            ? FloatingActionButton(
                tooltip: context.tr('Ask Genie', 'జీనీని అడగండి'),
                backgroundColor: const Color(0xFFFFF4DA),
                shape: const CircleBorder(side: BorderSide(color: Color(0xFFD59A1E), width: 2.5)),
                onPressed: () => go(context, const GenieScreen()),
                child: const GeniePic(width: 40),
              )
            : null,
        bottomNavigationBar: desk
            ? null
            : NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: _to,
                destinations: [
                  for (final (i, (icon, name)) in tabs(context).indexed)
                    NavigationDestination(icon: i == 3 ? basket(icon) : Icon(icon), label: name),
                ],
              ),
      ),
    );
  }
}
