import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../services/ai_service.dart';
import '../state.dart';
import 'common.dart';

/// True when AI can be used now; otherwise offers to set it up first.
Future<bool> ensureAi(BuildContext context) async {
  if (context.appRead.ai.ready) return true;
  await sheet(context, (_) => const AiSetupSheet());
  return context.mounted && context.appRead.ai.ready;
}

class AiSetupSheet extends StatefulWidget {
  const AiSetupSheet({super.key});
  @override
  State<AiSetupSheet> createState() => _AiSetupSheetState();
}

class _AiSetupSheetState extends State<AiSetupSheet> {
  final key = TextEditingController();
  bool busy = false, hidden = true;
  String? error;

  @override
  void dispose() {
    key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.appRead;
    final k = key.text.trim(), old = app.ai.apiKey;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      app.ai.apiKey = k;
      await app.ai.checkKey(app.profile.model);
      await app.setKey(k);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      app.ai.apiKey = old;
      if (mounted) {
        setState(() {
          busy = false;
          error = e is AiException
              ? aiErrorText(context, e)
              : (trIn(app.lang, 'Could not save the key on this device.', 'కీ సేవ్ కాలేదు.'));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme, c = context.c;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Turn on the AI', 'AI ఆన్ చేయండి'), style: t.headlineMedium),
          const SizedBox(height: 6),
          Text(
            context.tr('The recipe book, pantry, planner and voice work without it. AI adds photo scanning, new recipes made for your kitchen, and answers to your questions.', 'వంటల పుస్తకం, సరుకులు, ప్లాన్, వాయిస్ AI లేకుండానే పనిచేస్తాయి. AI తో ఫోటో స్కాన్, కొత్త వంటలు, మీ ప్రశ్నలకు సమాధానాలు వస్తాయి.'),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('1. Open platform.claude.com and sign in.\n2. Add a little credit under Billing.\n3. Create an API key and paste it here.', '1. platform.claude.com తెరిచి సైన్ ఇన్ చేయండి.\n2. Billing లో కొంచెం క్రెడిట్ జోడించండి.\n3. API key తయారు చేసి ఇక్కడ పేస్ట్ చేయండి.'),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: key,
            obscureText: hidden,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() => error = null),
            decoration: InputDecoration(
              labelText: context.tr('Claude API key', 'Claude API కీ'),
              errorText: error,
              errorMaxLines: 3,
              suffixIcon: IconButton(
                tooltip: hidden ? context.tr('Show key', 'కీ చూపించు') : context.tr('Hide key', 'కీ దాచు'),
                icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => hidden = !hidden),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('Stored securely on this device and sent only to the AI service. Each request costs you a small amount.', 'ఈ పరికరంలోనే సురక్షితంగా ఉంటుంది. AI సేవకు మాత్రమే పంపుతాం. ప్రతి ప్రశ్నకు కొద్దిగా ఖర్చు అవుతుంది.'),
            style: t.bodySmall?.copyWith(color: c.soft),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy || key.text.trim().isEmpty ? null : _save,
            child: Text(
              busy
                  ? context.tr('Checking…', 'సరిచూస్తున్నాం…')
                  : context.tr('Check and save', 'సరిచూసి సేవ్ చేయి'),
            ),
          ),
        ],
      ),
    );
  }
}
