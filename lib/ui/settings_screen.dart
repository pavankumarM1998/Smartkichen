import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/ai_service.dart';
import '../services/home_screen.dart';
import '../state.dart';
import 'ai_setup.dart';
import 'common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.profile, t = Theme.of(context).textTheme, c = context.c;
    void set(Profile n) => context.appRead.setProfile(n);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Settings', 'సెట్టింగ్స్'))),
      body: PageList(
        children: [
          Heading(context.tr('Language', 'భాష')),
          LanguageChoice(profile: p, onChanged: set),
          Heading(context.tr('Voice and reminders', 'వాయిస్, గుర్తు చేయడం')),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(context.tr('Read steps aloud', 'దశలు చదివి వినిపించు'), style: t.titleSmall),
                  value: p.voice,
                  onChanged: (v) => set(p.copyWith(voice: v)),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(context.tr('Hands-free cooking', 'చేతులు వాడకుండా వంట'), style: t.titleSmall),
                  subtitle: Text(
                    context.tr('Say “next”, “repeat” or “timer” while you cook', 'వండుతూ “తర్వాత”, “మళ్ళీ”, “టైమర్” అని చెప్పండి'),
                  ),
                  value: p.handsFree,
                  onChanged: (v) => set(p.copyWith(handsFree: v)),
                ),
                if (app.reminders.supported) ...[
                  const Divider(),
                  SwitchListTile(
                    title: Text(
                      context.tr('Use-soon reminders', 'త్వరగా వాడమని గుర్తు చేయి'),
                      style: t.titleSmall,
                    ),
                    subtitle: Text(
                      context.tr('In the morning, when something is about to expire', 'ఏదైనా పాడయ్యే ముందు, ఉదయం పూట'),
                    ),
                    value: p.reminders,
                    onChanged: (v) => setReminders(context, v),
                  ),
                  if (p.reminders)
                    ListTile(
                      title: Text(context.tr('Reminder time', 'గుర్తు చేసే సమయం')),
                      trailing: Text(
                        TimeOfDay(hour: p.reminderHour, minute: p.reminderMinute).format(context),
                        style: t.titleSmall,
                      ),
                      onTap: () async {
                        final x = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(hour: p.reminderHour, minute: p.reminderMinute),
                        );
                        if (x != null) set(p.copyWith(reminderHour: x.hour, reminderMinute: x.minute));
                      },
                    ),
                ],
                if (canPinWidget) ...[
                  const Divider(),
                  ListTile(
                    title: Text(context.tr('Home screen widget', 'హోమ్ స్క్రీన్ విడ్జెట్'), style: t.titleSmall),
                    subtitle: Text(
                      context.tr('See today’s meals without opening the app', 'యాప్ తెరవకుండానే ఈరోజు వంటలు చూడండి'),
                    ),
                    trailing: Icon(Icons.add, color: c.leaf),
                    onTap: () async {
                      final asked = await pinWidget(context.appRead);
                      if (asked || !context.mounted) return;
                      toast(
                        context,
                        context.appRead.tr('Long-press your home screen, choose Widgets, then CookGenie.', 'హోమ్ స్క్రీన్‌ను నొక్కి పట్టుకుని, విడ్జెట్లు, తర్వాత CookGenie ఎంచుకోండి.'),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          Heading(context.tr('Appearance', 'రూపం')),
          Wrap(
            spacing: 8,
            children: [
              for (final (v, en, te) in const [
                kIsWeb ? ('system', 'Same as this device', 'ఈ పరికరం లాగే') : ('system', 'Same as phone', 'ఫోన్ లాగే'),
                ('light', 'Light', 'లైట్'),
                ('dark', 'Dark', 'డార్క్'),
              ])
                ChoiceChip(
                  label: Text(context.tr(en, te)),
                  selected: p.theme == v,
                  onSelected: (_) => set(p.copyWith(theme: v)),
                ),
            ],
          ),
          Heading(context.tr('Genie (AI)', 'జీనీ (AI)')),
          _ai(context),
          Heading(context.tr('Your data', 'మీ డేటా')),
          Text(
            context.tr('Everything is kept on this device, and in your account when you are signed in. You can also copy a backup and keep it yourself. It does not include your AI key or photos.', 'అంతా ఈ పరికరంలో ఉంటుంది, సైన్ ఇన్ చేస్తే మీ ఖాతాలో కూడా. బ్యాకప్ కాపీ చేసి మీరే దాచుకోవచ్చు. AI కీ, ఫోటోలు అందులో ఉండవు.'),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: context.appRead.exportBackup()));
                    if (context.mounted) {
                      toast(
                        context,
                        trIn(app.lang, 'Backup copied. Paste it somewhere safe.', 'బ్యాకప్ కాపీ అయింది. ఎక్కడైనా పేస్ట్ చేసి దాచండి.'),
                      );
                    }
                  },
                  child: Text(context.tr('Copy backup', 'బ్యాకప్ కాపీ')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _restore(context),
                  child: Text(context.tr('Restore', 'తిరిగి తెచ్చుకో')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _restore(BuildContext context) async {
    final app = context.appRead;
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.tr('Restore a backup', 'బ్యాకప్ తెచ్చుకో')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.tr('This replaces everything in the app now.', 'ఇప్పుడు యాప్‌లో ఉన్నదంతా దీనితో మారిపోతుంది.'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: c.tr('Paste the backup here', 'బ్యాకప్ ఇక్కడ పేస్ట్ చేయండి'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(c.tr('Cancel', 'రద్దు'))),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.tr('Replace my data', 'డేటా మార్చు')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    var said = trIn(app.lang, 'Backup restored', 'బ్యాకప్ వచ్చేసింది');
    try {
      app.importBackup(text.text);
    } on FormatException {
      said = trIn(app.lang, 'That is not a complete CookGenie backup. Nothing was changed.', 'ఇది CookGenie బ్యాకప్ కాదు. ఏమీ మారలేదు.');
    }
    if (context.mounted) toast(context, said);
  }

  Widget _ai(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme;
    if (!app.ai.ready) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Off. Turn it on for photo scanning, new recipes and chat.', 'ఆఫ్‌లో ఉంది. ఫోటో స్కాన్, కొత్త వంటలు, చాట్ కోసం ఆన్ చేయండి.'),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => ensureAi(context), child: Text(context.tr('Turn on', 'ఆన్ చేయండి'))),
        ],
      );
    }
    if (!app.ai.ownKey) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'On, and free for everyone, so each person can use it a certain amount a day. Your question or photo, your food rules and what is in your kitchen go to our server without your name.',
              'ఆన్‌లో ఉంది, అందరికీ ఉచితం. అందుకే ఒక్కొక్కరికీ రోజుకు కొంత వాడుక ఉంటుంది. మీ ప్రశ్న లేదా ఫోటో, మీ ఆహార నియమాలు, మీ వంటింట్లో ఉన్నవి మీ పేరు లేకుండా మా సర్వర్‌కు వెళ్తాయి.',
            ),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => sheet(context, (_) => const AiSetupSheet()),
              child: Text(context.tr('Use my own Claude key instead', 'నా సొంత Claude కీ వాడతాను')),
            ),
          ),
        ],
      );
    }
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          RadioGroup<String>(
            groupValue: app.profile.model,
            onChanged: (v) => context.appRead.setProfile(app.profile.copyWith(model: v)),
            child: Column(
              children: [
                for (final m in aiModels.entries)
                  RadioListTile<String>(
                    value: m.key,
                    title: Text(m.value, style: t.titleSmall),
                    subtitle: Text(switch (m.key) {
                      'claude-opus-5-6' => context.tr('Best recipes, costs the most', 'ఉత్తమ వంటలు, ఖర్చు ఎక్కువ'),
                      'claude-sonnet-5-6' => context.tr('Good recipes, about half the cost', 'మంచి వంటలు, సగం ఖర్చు'),
                      _ => context.tr('Quick and very cheap', 'వేగం, చాలా తక్కువ ఖర్చు'),
                    }),
                  ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            title: Text(context.tr('Remove key from this device', 'ఈ పరికరం నుండి కీ తీసేయి')),
            trailing: const Icon(Icons.logout),
            onTap: () => context.appRead.setKey(null),
          ),
        ],
      ),
    );
  }
}

class LanguageChoice extends StatelessWidget {
  final Profile profile;
  final ValueChanged<Profile> onChanged;
  const LanguageChoice({super.key, required this.profile, required this.onChanged});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final MapEntry(key: v, value: n) in languages.entries)
        ChoiceChip(
          label: Text(n),
          selected: profile.lang == v,
          onSelected: (_) => onChanged(profile.copyWith(lang: v)),
        ),
    ],
  );
}

/// Shared by first-run setup and settings.
class HouseholdForm extends StatelessWidget {
  final Profile profile;
  final ValueChanged<Profile> onChanged;
  const HouseholdForm({super.key, required this.profile, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = profile, t = Theme.of(context).textTheme;
    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(s, style: t.titleMedium),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(context.tr('People you cook for', 'ఎంతమందికి వండుతారు'), style: t.titleMedium),
            ),
            CountStepper(
              value: p.people,
              semantic: context.tr('People', 'మనుషులు'),
              onChanged: (v) => onChanged(p.copyWith(people: v)),
            ),
          ],
        ),
        label(context.tr('What you eat', 'మీ ఆహారం')),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final d in Diet.values)
              ChoiceChip(
                label: Text(dietName(context, d)),
                selected: p.diet == d,
                onSelected: (_) => onChanged(p.copyWith(diet: d)),
              ),
          ],
        ),
        label(context.tr('Allergies in the family', 'ఇంట్లో అలర్జీలు')),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final a in allergens)
              FilterChip(
                label: Text(allergyName(context, a)),
                selected: p.allergies.contains(a),
                onSelected: (v) =>
                    onChanged(p.copyWith(allergies: v ? {...p.allergies, a} : ({...p.allergies}..remove(a)))),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          context.tr('Dishes with these are hidden. Always read the label on packed food.', 'ఇవి ఉన్న వంటలు చూపించము. ప్యాకెట్ ఆహారంపై లేబుల్ తప్పక చదవండి.'),
          style: t.bodySmall,
        ),
        label(context.tr('Spice level', 'కారం')),
        Wrap(
          spacing: 8,
          children: [
            for (final (i, en, te) in const [
              (0, 'Mild', 'తక్కువ'),
              (1, 'Medium', 'మధ్యస్థం'),
              (2, 'Hot', 'ఎక్కువ'),
            ])
              ChoiceChip(
                label: Text(context.tr(en, te)),
                selected: p.spice == i,
                onSelected: (_) => onChanged(p.copyWith(spice: i)),
              ),
          ],
        ),
      ],
    );
  }
}
