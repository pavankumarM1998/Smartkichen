import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/units.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import '../services/photos.dart';
import '../state.dart';
import 'budget_screen.dart';
import 'common.dart';
import 'diary_screen.dart';
import 'family_screen.dart';
import 'festivals_screen.dart';
import 'genie_art.dart';
import 'impact_screen.dart';
import 'own_recipe_screen.dart';
import 'settings_screen.dart';
import 'sign_in.dart';

const appVersion = '1.3.0';

/// Titles to earn by cooking: dishes needed, name.
const ranks = [
  (0, 'Kitchen guest', 'వంటింటి అతిథి'),
  (1, 'Tadka trainee', 'తాలింపు శిష్యులు'),
  (10, 'Curry captain', 'కూరల కెప్టెన్'),
  (30, 'Masala master', 'మసాలా మాస్టర్'),
  (75, 'Kitchen legend', 'వంటింటి లెజెండ్'),
  (150, 'Genie’s own guru', 'జీనీకే గురువు'),
];

int rankFor(int cooked) => ranks.lastIndexWhere((r) => cooked >= r.$1);

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, c = context.c, t = Theme.of(context).textTheme;
    final cooked = app.log.where((e) => e.kind == LogKind.cooked).length;
    final saved = app.log.where((e) => e.kind == LogKind.used).fold<double>(0, (a, e) => a + e.rupees);

    Widget group(List<(IconData, String, String?, VoidCallback)> rows) => Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, (icon, title, sub, tap)) in rows.indexed) ...[
            if (i > 0) const Divider(),
            ListTile(
              leading: Icon(icon, color: c.leaf),
              title: Text(title, style: t.titleSmall),
              subtitle: sub == null ? null : Text(sub),
              trailing: Icon(Icons.chevron_right, color: c.soft),
              onTap: tap,
            ),
          ],
        ],
      ),
    );

    return SafeArea(
      top: false,
      bottom: false,
      child: PageList(
        wide: true,
        bar: TopBar(
          context.tr('Profile', 'ప్రొఫైల్'),
          actions: [
            IconButton(
              tooltip: context.tr('Settings', 'సెట్టింగ్స్'),
              onPressed: () => go(context, const SettingsScreen()),
              icon: const Icon(Icons.settings_outlined, size: 26),
            ),
          ],
        ),
        children: [
          ...columns(
            context,
            [
              _Me(cooked: cooked),
              const SizedBox(height: 12),
              if (app.cloud.available) ...[const _AccountPanel(), const SizedBox(height: 12)],
              _Numbers([
                ('$cooked', context.tr('dishes cooked', 'వండిన వంటలు'), () => go(context, const ImpactScreen())),
                (rupees(saved), context.tr('of food saved', 'ఆదా అయిన ఆహారం'), () => go(context, const ImpactScreen())),
                (
                  '${app.favourites.length}',
                  context.tr('saved dishes', 'నచ్చిన వంటలు'),
                  () => go(context, const MyDishesScreen(own: false)),
                ),
                (
                  '${app.myRecipes.length}',
                  context.tr('my recipes', 'నా వంటలు'),
                  () => go(context, const MyDishesScreen(own: true)),
                ),
              ]),
              Heading(context.tr('My food', 'నా ఆహారం')),
              group([
                (
                  Icons.favorite_border,
                  context.tr('Saved dishes', 'నచ్చిన వంటలు'),
                  null,
                  () => go(context, const MyDishesScreen(own: false)),
                ),
                (
                  Icons.menu_book_outlined,
                  context.tr('My recipes', 'నా వంటలు'),
                  context.tr('Write down the family’s own dishes', 'మీ ఇంటి వంటలు రాసి పెట్టుకోండి'),
                  () => go(context, const MyDishesScreen(own: true)),
                ),
                (
                  Icons.restaurant_outlined,
                  context.tr('Food diary', 'నేను తిన్నది'),
                  null,
                  () => go(context, const DiaryScreen()),
                ),
                (
                  Icons.eco_outlined,
                  context.tr('Food you saved', 'మీరు ఆదా చేసిన ఆహారం'),
                  null,
                  () => go(context, const ImpactScreen()),
                ),
              ]),
            ],
            [
              Heading(context.tr('My household', 'నా ఇల్లు'), top: context.two ? 4 : 26),
              group([
                (
                  Icons.home_outlined,
                  context.tr('People and food rules', 'మనుషులు, ఆహార నియమాలు'),
                  [
                    p.people == 1 ? context.tr('1 person', '1 మనిషి') : context.tr('{0} people', '{0} మంది', [p.people]),
                    dietName(context, p.diet),
                    for (final a in p.allergies) context.tr('no {0}', '{0} వద్దు', [allergyName(context, a).toLowerCase()]),
                    if (p.health != HealthMode.none) healthName(context, p.health),
                  ].join(' · '),
                  () => go(context, const HouseholdScreen()),
                ),
                (
                  Icons.group_outlined,
                  context.tr('Each person', 'ఒక్కొక్కరి అవసరాలు'),
                  p.family.isEmpty
                      ? context.tr('Diabetes, a child, no onion or garlic', 'మధుమేహం, పిల్లలు, ఉల్లి వెల్లుల్లి తిననివారు')
                      : p.family.map((f) => f.name).join(', '),
                  () => go(context, const FamilyScreen()),
                ),
                (
                  Icons.event_outlined,
                  context.tr('Festivals and fasting', 'పండుగలు, ఉపవాసాలు'),
                  null,
                  () => go(context, const FestivalsScreen()),
                ),
                (
                  Icons.savings_outlined,
                  context.tr('Grocery budget', 'సరుకుల బడ్జెట్'),
                  p.budget > 0 ? context.tr('{0} a month', 'నెలకు {0}', [rupees(p.budget)]) : null,
                  () => go(context, const BudgetScreen()),
                ),
              ]),
              Heading(context.tr('The app', 'యాప్')),
              group([
                (
                  Icons.tune,
                  context.tr('Settings', 'సెట్టింగ్స్'),
                  context.tr('Language, look, voice, reminders, Genie AI', 'భాష, రూపం, వాయిస్, గుర్తు చేయడం, జీనీ AI'),
                  () => go(context, const SettingsScreen()),
                ),
                (
                  Icons.info_outline,
                  context.tr('About CookGenie', 'CookGenie గురించి'),
                  appVersion,
                  () => showAboutDialog(
                    context: context,
                    applicationName: 'CookGenie',
                    applicationVersion: appVersion,
                    applicationIcon: const GeniePic(width: 64),
                    children: [
                      Text(
                        context.tr(
                          'The dish pictures are made with AI to show how each dish looks. Yours may look a little different.',
                          'ప్రతి వంట ఎలా ఉంటుందో చూపే చిత్రాలు AI తో చేసినవి. మీ వంట కొంచెం వేరుగా ఉండవచ్చు.',
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
              if (app.account != null) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _signOut(context),
                        child: Text(context.tr('Sign out', 'సైన్ అవుట్')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton(
                        style: TextButton.styleFrom(foregroundColor: c.chilli),
                        onPressed: () => showDialog<void>(context: context, builder: (_) => const _DeleteAccount()),
                        child: Text(context.tr('Delete account', 'ఖాతా తొలగించు'), textAlign: TextAlign.center),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final app = context.appRead;
    await app.backUp();
    await app.signOut();
    if (context.mounted) {
      toast(
        context,
        kIsWeb
            ? trIn(app.lang, 'Signed out. Your data stays in this browser.', 'సైన్ అవుట్ అయింది. మీ డేటా ఈ బ్రౌజర్‌లోనే ఉంది.')
            : trIn(app.lang, 'Signed out. Your data stays on this phone.', 'సైన్ అవుట్ అయింది. మీ డేటా ఈ ఫోన్‌లోనే ఉంది.'),
      );
    }
  }
}

/// Picture, name and the title earned so far.
class _Me extends StatelessWidget {
  final int cooked;
  const _Me({required this.cooked});

  Future<void> _rename(BuildContext context) async {
    final app = context.appRead;
    final s = await showDialog<String>(context: context, builder: (_) => _NameDialog(app.profile.name));
    if (s != null) app.setProfile(app.profile.copyWith(name: s));
  }

  Future<void> _picture(BuildContext context) async {
    final app = context.appRead, old = app.profile.photo;
    final what = await sheet<String>(
      context,
      (c) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (v, i, s) in [
              ('camera', Icons.photo_camera_outlined, c.tr('Take a photo', 'ఫోటో తీయండి')),
              ('gallery', Icons.photo_library_outlined, c.tr('Choose from gallery', 'గ్యాలరీ నుండి')),
              if (old != null) ('none', Icons.delete_outline, c.tr('Remove the photo', 'ఫోటో తీసేయి')),
            ])
              ListTile(leading: Icon(i), title: Text(s), onTap: () => Navigator.pop(c, v)),
          ],
        ),
      ),
    );
    if (what == null) return;
    String? name;
    if (what != 'none') {
      try {
        final f = await ImagePicker().pickImage(
          source: what == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 480,
          maxHeight: 480,
          imageQuality: 85,
        );
        if (f == null) return;
        name = await app.addPhoto(await f.readAsBytes());
      } catch (e) {
        debugPrint('Profile photo: $e');
        if (context.mounted) {
          toast(context, trIn(app.lang, 'Could not open the photo', 'ఫోటో తెరవలేకపోయాం'));
        }
        return;
      }
    }
    app.setProfile(app.profile.copyWith(photo: name ?? ''));
    if (old != null) deletePhoto(old);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, c = context.c, t = Theme.of(context).textTheme;
    final at = rankFor(cooked), next = at + 1 < ranks.length ? ranks[at + 1] : null;
    final pic = p.photo == null ? null : photoCache[p.photo];
    final first = p.name.trim().characters.firstOrNull?.toUpperCase();
    return Panel(
      child: Column(
        children: [
          Row(
            children: [
              Semantics(
                container: true,
                button: true,
                label: context.tr('Change picture', 'ఫోటో మార్చు'),
                onTap: () => _picture(context),
                excludeSemantics: true,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _picture(context),
                  child: SizedBox(
                    width: 92,
                    height: 92,
                    child: Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: SweepGradient(
                              colors: [
                                Color(0xFFB9783F),
                                Color(0xFFF6D9A0),
                                Color(0xFFA9622C),
                                Color(0xFFF0C27C),
                                Color(0xFFB9783F),
                              ],
                            ),
                          ),
                          child: ClipOval(
                            child: SizedBox.expand(
                              child: pic != null
                                  ? Image.memory(pic, fit: BoxFit.cover, cacheWidth: 280)
                                  : ColoredBox(
                                      color: const Color(0xFFFFF4DA),
                                      child: Center(
                                        child: first == null
                                            ? const GeniePic(width: 60)
                                            : Text(
                                                first,
                                                textScaler: TextScaler.noScaling,
                                                style: t.displaySmall?.copyWith(color: const Color(0xFF0A5D40)),
                                              ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: c.leaf,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.surface, width: 2),
                            ),
                            child: Icon(Icons.photo_camera, size: 15, color: c.onLeaf),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      button: true,
                      child: InkWell(
                        onTap: () => _rename(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  p.name.trim().isEmpty
                                      ? context.tr('Add your name', 'మీ పేరు పెట్టండి')
                                      : p.name.trim(),
                                  style: t.headlineMedium,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: c.soft,
                                semanticLabel: context.tr('Change name', 'పేరు మార్చు'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (app.account != null)
                      Text(app.account!.mail, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.workspace_premium, size: 20, color: Color(0xFFD59A1E)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            context.tr(ranks[at].$2, ranks[at].$3),
                            style: t.titleSmall?.copyWith(color: c.goldInk),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: next == null ? 1 : (cooked - ranks[at].$1) / (next.$1 - ranks[at].$1),
              minHeight: 8,
              color: c.gold,
              backgroundColor: c.line,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              next == null
                  ? context.tr('Even the genie takes notes from you.', 'జీనీ కూడా మీ దగ్గరే నేర్చుకుంటుంది.')
                  : next.$1 - cooked == 1
                  ? context.tr('Cook 1 more dish to become: {0}', 'ఇంకో 1 వంట చేస్తే మీరు: {0}', [
                      context.tr(next.$2, next.$3),
                    ])
                  : context.tr('Cook {1} more dishes to become: {0}', 'ఇంకో {1} వంటలు చేస్తే మీరు: {0}', [
                      context.tr(next.$2, next.$3),
                      next.$1 - cooked,
                    ]),
              style: t.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  final String name;
  const _NameDialog(this.name);
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final text = TextEditingController(text: widget.name);
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Your name', 'మీ పేరు')),
    content: TextField(
      controller: text,
      autofocus: true,
      maxLength: 40,
      textCapitalization: TextCapitalization.words,
      onSubmitted: (s) => Navigator.pop(context, s.trim()),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel', 'రద్దు'))),
      TextButton(onPressed: () => Navigator.pop(context, text.text.trim()), child: Text(context.tr('Save', 'సేవ్'))),
    ],
  );
}

/// Four numbers side by side, two by two when the text is large.
class _Numbers extends StatelessWidget {
  final List<(String, String, VoidCallback)> items;
  const _Numbers(this.items);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget cell((String, String, VoidCallback) x) => Expanded(
      child: Panel(
        onTap: x.$3,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(x.$1, style: t.headlineMedium?.copyWith(color: context.c.leaf)),
            Text(x.$2, style: t.bodySmall),
          ],
        ),
      ),
    );
    Widget row(int a) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [cell(items[a]), const SizedBox(width: 10), cell(items[a + 1])],
      ),
    );
    return Column(children: [row(0), const SizedBox(height: 10), row(2)]);
  }
}

/// Sign in, or how the backup is doing.
class _AccountPanel extends StatelessWidget {
  const _AccountPanel();

  Future<void> _try(
    BuildContext context,
    Future<void> Function(AppState) work, [
    String Function(String lang)? done,
  ]) async {
    final app = context.appRead;
    try {
      await work(app);
      if (done != null && context.mounted) toast(context, done(app.lang));
    } catch (e) {
      debugPrint('Account: $e');
      if (context.mounted) toast(context, accountErrorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, a = app.account, c = context.c, t = Theme.of(context).textTheme;
    if (a == null) {
      return Panel(
        color: c.leafTint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr('Never lose your kitchen', 'మీ వంటిల్లు పోకుండా'), style: t.titleMedium),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Sign in with your mail and everything is backed up by itself. A new phone? Sign in and it is all there.',
                'మీ మెయిల్‌తో సైన్ ఇన్ చేస్తే అంతా దానంతటదే బ్యాకప్ అవుతుంది. కొత్త ఫోన్‌లో సైన్ ఇన్ చేస్తే అన్నీ వచ్చేస్తాయి.',
              ),
              style: t.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => go(context, const SignInScreen()),
              icon: const Icon(Icons.mail_outline),
              label: Text(context.tr('Sign in with mail', 'మెయిల్‌తో సైన్ ఇన్')),
            ),
            TextButton(
              onPressed: () => go(context, const SignInScreen(fresh: true)),
              child: Text(context.tr('Create account', 'ఖాతా తెరవండి')),
            ),
          ],
        ),
      );
    }
    final at = app.backedUp, l = MaterialLocalizations.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                app.newerCopy ? Icons.sync_problem : Icons.cloud_done_outlined,
                color: app.newerCopy ? c.chilli : c.leaf,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  app.newerCopy
                      ? context.tr('Another device has saved something newer.', 'వేరే పరికరం కొత్త డేటా సేవ్ చేసింది.')
                      : at == null
                      ? context.tr('No backup yet', 'ఇంకా బ్యాకప్ లేదు')
                      : context.tr('Backed up {0}', 'బ్యాకప్ అయింది: {0}', [
                          '${l.formatShortMonthDay(at)}, ${TimeOfDay.fromDateTime(at).format(context)}',
                        ]),
                  style: t.titleSmall,
                ),
              ),
              if (app.backingUp)
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              else if (app.newerCopy)
                TextButton(
                  onPressed: () => _try(context, (app) async {
                    final there = await app.cloud.load(app.account!);
                    if (there == null) return app.backUp(force: true, say: true);
                    if (context.mounted) await chooseKitchen(context, there);
                  }),
                  child: Text(context.tr('Choose', 'ఎంచుకోండి')),
                )
              else
                TextButton(
                  onPressed: () => _try(
                    context,
                    (app) => app.backUp(say: true),
                    (lang) => trIn(lang, 'Your kitchen is backed up', 'మీ వంటిల్లు బ్యాకప్ అయింది'),
                  ),
                  child: Text(context.tr('Back up now', 'ఇప్పుడే బ్యాకప్')),
                ),
            ],
          ),
          if (!a.verified) ...[
            const Divider(height: 24),
            Text(
              context.tr(
                'Please confirm your mail address with the link we sent. Look in the spam folder too.',
                'మేం పంపిన లింక్‌తో మీ మెయిల్ చిరునామా నిర్ధారించండి. స్పామ్ ఫోల్డర్ కూడా చూడండి.',
              ),
              style: t.bodyMedium,
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => _try(context, (app) async {
                    await app.checkMail();
                    if (!context.mounted) return;
                    toast(
                      context,
                      app.account?.verified ?? false
                          ? trIn(app.lang, 'Thank you, it is confirmed', 'ధన్యవాదాలు, నిర్ధారణ అయింది')
                          : trIn(app.lang, 'Not confirmed yet', 'ఇంకా నిర్ధారణ కాలేదు'),
                    );
                  }),
                  child: Text(context.tr('I have done it', 'చేశాను')),
                ),
                TextButton(
                  onPressed: () => _try(
                    context,
                    (app) => app.cloud.confirmMail(app.account!, lang: app.lang),
                    (lang) => trIn(lang, 'Mail sent', 'మెయిల్ పంపాం'),
                  ),
                  child: Text(context.tr('Send again', 'మళ్ళీ పంపు')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DeleteAccount extends StatefulWidget {
  const _DeleteAccount();
  @override
  State<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends State<_DeleteAccount> {
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final app = context.appRead;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await app.deleteAccount(password.text);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      debugPrint('Delete account: $e');
      if (mounted) {
        setState(() {
          busy = false;
          error = accountErrorText(context, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Delete account?', 'ఖాతా తొలగించాలా?')),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            kIsWeb
                ? context.tr('The account and its backup are removed for good. The data in this browser stays.', 'ఖాతా, దాని బ్యాకప్ శాశ్వతంగా పోతాయి. ఈ బ్రౌజర్‌లోని డేటా ఉంటుంది.')
                : context.tr(
              'The account and its backup are removed for good. The data on this phone stays.',
              'ఖాతా, దాని బ్యాకప్ శాశ్వతంగా పోతాయి. ఈ ఫోన్‌లోని డేటా ఉంటుంది.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: password,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: context.tr('Password', 'పాస్‌వర్డ్'),
              errorText: error,
              errorMaxLines: 3,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(context.tr('Cancel', 'రద్దు'))),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: context.c.chilli),
        onPressed: busy || password.text.isEmpty ? null : _delete,
        child: Text(context.tr('Delete account', 'ఖాతా తొలగించు')),
      ),
    ],
  );
}

/// The dishes someone marked, or wrote down.
class MyDishesScreen extends StatelessWidget {
  final bool own;
  const MyDishesScreen({super.key, required this.own});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final list = [
      if (own)
        for (final r in app.myRecipes) matchRecipe(r, app.pantry, app.profile)
      else
        for (final id in app.favourites)
          if (app.recipe(id) case final r?) matchRecipe(r, app.pantry, app.profile),
    ];
    void write() => go(context, const OwnRecipeScreen());
    return Scaffold(
      appBar: AppBar(
        title: Text(own ? context.tr('My recipes', 'నా వంటలు') : context.tr('Saved dishes', 'నచ్చిన వంటలు')),
        actions: [
          if (own && list.isNotEmpty)
            IconButton(
              tooltip: context.tr('Write a recipe', 'వంట రాయండి'),
              onPressed: write,
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      body: PageList(
        wide: true,
        children: [
          if (list.isEmpty)
            Empty(
              icon: own ? Icons.menu_book_outlined : Icons.favorite_border,
              says: own
                  ? context.tr('Grandmother’s secrets are safe with me.', 'అమ్మమ్మ రహస్యాలు నా దగ్గర భద్రం.')
                  : context.tr('My heart is an empty plate.', 'నా గుండె ఖాళీ పళ్ళెంలా ఉంది.'),
              title: own
                  ? context.tr('No recipes of your own yet', 'మీ సొంత వంటలు ఇంకా లేవు')
                  : context.tr('No saved dishes yet', 'నచ్చినవి ఇంకా లేవు'),
              body: own
                  ? context.tr(
                      'Write down a family dish and it joins the search, the plan and the shopping list.',
                      'ఇంటి వంట రాసి పెడితే వెతుకులాట, ప్లాన్, కొనాల్సిన జాబితాలో అదీ ఉంటుంది.',
                    )
                  : context.tr(
                      'Touch the heart on a dish to keep it here.',
                      'వంటపై గుండె గుర్తు తాకితే అది ఇక్కడ ఉంటుంది.',
                    ),
              actions: [
                if (own) FilledButton(onPressed: write, child: Text(context.tr('Write a recipe', 'వంట రాయండి'))),
              ],
            ),
          ...dishRows(context, list, big: false),
        ],
      ),
    );
  }
}

/// How many people, what they eat and what they must not eat.
class HouseholdScreen extends StatelessWidget {
  const HouseholdScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.app.profile, t = Theme.of(context).textTheme;
    void set(Profile n) => context.appRead.setProfile(n);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('People and food rules', 'మనుషులు, ఆహార నియమాలు'))),
      body: PageList(
        children: [
          HouseholdForm(profile: p, onChanged: set),
          Heading(context.tr('Health goal', 'ఆరోగ్య లక్ష్యం')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final h in HealthMode.values)
                ChoiceChip(
                  label: Text(healthName(context, h)),
                  selected: p.health == h,
                  onSelected: (_) => set(p.copyWith(health: h)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Puts dishes that fit first, using estimated nutrition. It is not medical advice.',
              'అంచనా పోషక విలువలతో సరిపోయే వంటలు ముందు చూపిస్తాం. ఇది వైద్య సలహా కాదు.',
            ),
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
