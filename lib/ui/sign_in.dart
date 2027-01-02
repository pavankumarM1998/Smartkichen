import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../services/account.dart';
import '../state.dart';
import 'common.dart';

String accountErrorText(BuildContext c, Object e) => switch (e is AccountException ? e.kind : AccountError.failed) {
  AccountError.wrongLogin => c.tr('The mail or the password is not right.', 'మెయిల్ లేదా పాస్‌వర్డ్ సరికాదు.'),
  AccountError.mailUsed => c.tr('This mail already has an account. Sign in instead.', 'ఈ మెయిల్‌తో ఇప్పటికే ఖాతా ఉంది. సైన్ ఇన్ చేయండి.'),
  AccountError.weakPassword => c.tr('Choose a longer password, at least 8 letters or numbers.', 'కనీసం 8 అక్షరాలు లేదా అంకెలతో పెద్ద పాస్‌వర్డ్ పెట్టండి.'),
  AccountError.badMail => c.tr('Check the mail address.', 'మెయిల్ చిరునామా సరిచూడండి.'),
  AccountError.tooMany => c.tr('Too many tries. Wait a few minutes.', 'చాలాసార్లు ప్రయత్నించారు. కొన్ని నిమిషాలు ఆగండి.'),
  AccountError.offline => c.tr('No internet. Your kitchen still works, try this again later.', 'ఇంటర్నెట్ లేదు. యాప్ పనిచేస్తుంది, ఇది తర్వాత ప్రయత్నించండి.'),
  AccountError.tooBig => c.tr('There is too much data for one backup.', 'ఒక బ్యాకప్‌కు డేటా ఎక్కువైంది.'),
  AccountError.signedOut => c.tr('Please sign in again.', 'దయచేసి మళ్ళీ సైన్ ఇన్ చేయండి.'),
  AccountError.newerCopy => c.tr('Another device has saved something newer.', 'వేరే పరికరం కొత్త డేటా సేవ్ చేసింది.'),
  AccountError.failed => c.tr('That did not work. Try again in a while.', 'ఇది కుదరలేదు. కాసేపటి తర్వాత ప్రయత్నించండి.'),
};

/// Sign in, or make an account, with mail and password.
class SignInScreen extends StatefulWidget {
  final bool fresh;
  const SignInScreen({super.key, this.fresh = false});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late bool fresh = widget.fresh;
  final name = TextEditingController(), mail = TextEditingController(), password = TextEditingController();
  bool busy = false, hidden = true;
  String? error;

  @override
  void initState() {
    super.initState();
    name.text = context.appRead.profile.name;
  }

  @override
  void dispose() {
    name.dispose();
    mail.dispose();
    password.dispose();
    super.dispose();
  }

  bool get _mailOk => RegExp(r'^\S+@\S+\.\S+$').hasMatch(mail.text.trim());

  Future<void> _go() async {
    if (busy) return;
    final app = context.appRead;
    if (!_mailOk) return setState(() => error = accountErrorText(context, const AccountException(AccountError.badMail)));
    if (fresh ? password.text.length < 8 : password.text.isEmpty) {
      return setState(
        () => error = accountErrorText(context, AccountException(fresh ? AccountError.weakPassword : AccountError.wrongLogin)),
      );
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final a = fresh
          ? await app.cloud.signUp(mail.text.trim(), password.text, lang: app.lang)
          : await app.cloud.signIn(mail.text.trim(), password.text);
      if (fresh && name.text.trim().isNotEmpty) app.setProfile(app.profile.copyWith(name: name.text.trim()));
      final there = await app.signedIn(a);
      if (there != null && mounted) await chooseKitchen(context, there);
      if (!mounted) return;
      Navigator.pop(context);
      toast(
        context,
        fresh
            ? trIn(app.lang, 'Welcome! Open the mail we sent to confirm your address.', 'స్వాగతం! మేం పంపిన మెయిల్ తెరిచి మీ చిరునామా నిర్ధారించండి.')
            : trIn(app.lang, 'Welcome back!', 'మళ్ళీ స్వాగతం!'),
      );
    } catch (e) {
      debugPrint('Sign in: $e');
      if (!mounted) return;
      // Signed in, but the backup could not be reached: the profile tries again.
      if (app.account != null) {
        Navigator.pop(context);
        toast(context, accountErrorText(context, e));
        return;
      }
      setState(() {
        busy = false;
        error = accountErrorText(context, e);
        if (e is AccountException && e.kind == AccountError.mailUsed) fresh = false;
      });
    }
  }

  Future<void> _forgot() async {
    if (!_mailOk) {
      return setState(() => error = context.tr('Type your mail address first.', 'ముందు మీ మెయిల్ చిరునామా రాయండి.'));
    }
    final app = context.appRead;
    setState(() => busy = true);
    String? wrong;
    try {
      await app.cloud.resetPassword(mail.text.trim(), lang: app.lang);
    } catch (e) {
      if (mounted) wrong = accountErrorText(context, e);
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      error = wrong;
    });
    if (wrong == null) {
      toast(
        context,
        trIn(app.lang, 'If this mail has an account, a link to set a new password is on its way.', 'ఈ మెయిల్‌కు ఖాతా ఉంటే, కొత్త పాస్‌వర్డ్ పెట్టే లింక్ వస్తోంది.'),
        seconds: 7,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, c = context.c;
    return Scaffold(
      appBar: AppBar(
        title: Text(fresh ? context.tr('Create account', 'ఖాతా తెరవండి') : context.tr('Sign in', 'సైన్ ఇన్')),
      ),
      body: AutofillGroup(
        child: PageList(
          children: [
            const SizedBox(height: 6),
            GenieSays(
              fresh
                  ? context.tr('I will guard your recipes like my lamp.', 'మీ వంటలను నా దీపంలా కాపాడతా!')
                  : context.tr('The secret word, please!', 'రహస్య మంత్రం చెప్పండి!'),
              width: 116,
            ),
            const SizedBox(height: 20),
            if (fresh) ...[
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: InputDecoration(labelText: context.tr('Your name', 'మీ పేరు')),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: mail,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(labelText: context.tr('Mail address', 'మెయిల్ చిరునామా')),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: password,
              obscureText: hidden,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _go(),
              autofillHints: [fresh ? AutofillHints.newPassword : AutofillHints.password],
              decoration: InputDecoration(
                labelText: context.tr('Password', 'పాస్‌వర్డ్'),
                helperText: fresh ? context.tr('At least 8 letters or numbers', 'కనీసం 8 అక్షరాలు లేదా అంకెలు') : null,
                helperMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: hidden ? context.tr('Show password', 'పాస్‌వర్డ్ చూపించు') : context.tr('Hide password', 'పాస్‌వర్డ్ దాచు'),
                  icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => hidden = !hidden),
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(error!, style: t.titleSmall?.copyWith(color: c.chilli)),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: busy ? null : _go,
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(fresh ? context.tr('Create account', 'ఖాతా తెరవండి') : context.tr('Sign in', 'సైన్ ఇన్')),
            ),
            if (!fresh)
              TextButton(
                onPressed: busy ? null : _forgot,
                child: Text(context.tr('Forgot password?', 'పాస్‌వర్డ్ మర్చిపోయారా?')),
              ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      fresh = !fresh;
                      error = null;
                    }),
              child: Text(
                fresh
                    ? context.tr('I already have an account', 'నాకు ఇప్పటికే ఖాతా ఉంది')
                    : context.tr('New here? Create an account', 'కొత్తవారా? ఖాతా తెరవండి'),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.tr(
                'With an account, a copy of your kitchen (lists, plan, recipes, diary and food rules) is kept on Google’s servers, so you can bring it to another device. Only you can open it, and you can delete it any time. Photos and the AI key stay on this device.',
                'ఖాతా ఉంటే మీ వంటింటి కాపీ (జాబితాలు, ప్లాన్, వంటలు, డైరీ, ఆహార నియమాలు) గూగుల్ సర్వర్లలో ఉంటుంది, వేరే పరికరానికి తెచ్చుకోవచ్చు. దాన్ని మీరే తెరవగలరు, ఎప్పుడైనా తొలగించవచ్చు. ఫోటోలు, AI కీ ఈ పరికరంలోనే ఉంటాయి.',
              ),
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// This phone and the account both hold a kitchen: which one stays?
Future<void> chooseKitchen(BuildContext context, CloudCopy there) async {
  final app = context.appRead, l = MaterialLocalizations.of(context);
  final when = '${l.formatMediumDate(there.at)}, ${TimeOfDay.fromDateTime(there.at).format(context)}';
  final bring = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(c.tr('Two kitchens found', 'రెండు వంటిళ్ళు ఉన్నాయి')),
      content: Text(
        kIsWeb
            ? c.tr('Your account has a copy from {0}, and this browser has its own data. Which one do you want to keep? The other one is replaced.', 'మీ ఖాతాలో {0} నాటి కాపీ ఉంది, ఈ బ్రౌజర్‌లోనూ డేటా ఉంది. ఏది ఉంచాలి? రెండోది దీనితో మారిపోతుంది.', [when])
            : c.tr(
          'Your account has a copy from {0}, and this phone has its own data. Which one do you want to keep? The other one is replaced.',
          'మీ ఖాతాలో {0} నాటి కాపీ ఉంది, ఈ ఫోన్‌లోనూ డేటా ఉంది. ఏది ఉంచాలి? రెండోది దీనితో మారిపోతుంది.',
          [when],
        ),
      ),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(c.tr('Decide later', 'తర్వాత చెప్తా'))),
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(kIsWeb
            ? c.tr('Keep this browser’s', 'ఈ బ్రౌజర్‌ది ఉంచు')
            : c.tr('Keep this phone’s', 'ఈ ఫోన్‌ది ఉంచు'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(c.tr('Use the account’s', 'ఖాతాలోది వాడు'))),
      ],
    ),
  );
  if (bring == null) return;
  if (bring) return app.bringIn(there);
  await app.backUp(force: true, say: true);
}
