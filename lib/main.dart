import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/l10n.dart';
import 'core/theme.dart';
import 'state.dart';
import 'ui/cook_tab.dart';
import 'ui/common.dart';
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
  PaintingBinding.instance.imageCache
    ..maximumSize = 40
    ..maximumSizeBytes = 40 << 20;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Anek'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final app = AppState(await SharedPreferences.getInstance());
  runApp(CookGenie(app, opening: true));
  app.loadKey();
  app.loadPhotos();
  app.loadAccount();
  app.loadNewDishes();
  app.refreshPhone();
}

class CookGenie extends StatelessWidget {
  final AppState state;

  /// Plays the opening first.
  final bool opening;
  const CookGenie(this.state, {super.key, this.opening = false});

  Widget _curtain(Widget page) => opening ? Opening(child: page) : page;

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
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
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion(
              value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                systemNavigationBarContrastEnforced: false,
              ),
              child: child!,
            );
          },
          home: _curtain(p.onboarded ? const Shell() : const Onboarding()),
        );
      },
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // Leaving the app: don't wait with the backup.
    // Coming back to it, perhaps days later: look for dishes that came meanwhile.
    _life = AppLifecycleListener(
      onHide: () => context.appRead.backUpIfNeeded(),
      onShow: () => context.appRead.loadNewDishes(),
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void _to(int i) {
    // A message left over from one tab would cover the buttons of the next.
    if (i != tab) ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final toBuy = context.app.shopping.where((s) => !s.done).length;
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
        floatingActionButton: tab < 3
            ? FloatingActionButton(
                tooltip: context.tr('Ask Genie', 'జీనీని అడగండి'),
                backgroundColor: const Color(0xFFFFF4DA),
                shape: const CircleBorder(side: BorderSide(color: Color(0xFFD59A1E), width: 2.5)),
                onPressed: () => go(context, const GenieScreen()),
                child: const GeniePic(width: 40),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: _to,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.kitchen_outlined),
              label: context.tr('Kitchen', 'వంటిల్లు'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.soup_kitchen_outlined),
              label: context.tr('Cook', 'వంటలు'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.calendar_month_outlined),
              label: context.tr('Plan', 'ప్లాన్'),
            ),
            NavigationDestination(
              icon: basket(Icons.shopping_basket_outlined),
              label: context.tr('Shop', 'కొనాలి'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline),
              label: context.tr('Profile', 'ప్రొఫైల్'),
            ),
          ],
        ),
      ),
    );
  }
}
