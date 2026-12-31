import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../state.dart';
import 'ai_setup.dart';
import 'common.dart';
import 'cook_tab.dart';
import 'scan_screen.dart';

class GenieScreen extends StatefulWidget {
  const GenieScreen({super.key});
  @override
  State<GenieScreen> createState() => _GenieScreenState();
}

class _GenieScreenState extends State<GenieScreen> {
  final text = TextEditingController();
  final scroll = ScrollController();
  bool busy = false;

  @override
  void dispose() {
    text.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _down() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (scroll.hasClients) {
      scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  });

  Future<void> _send(String msg) async {
    msg = msg.trim();
    if (msg.isEmpty || busy) return;
    if (!await ensureAi(context) || !mounted) return;
    final app = context.appRead;
    app.addChat(ChatMsg(true, msg));
    text.clear();
    setState(() => busy = true);
    _down();
    try {
      app.addChat(
        await app.ai.chat(
          profile: app.profile,
          history: app.chat,
          have: app.haveNames,
          useFirst: app.useSoonNames,
        ),
      );
    } catch (e) {
      debugPrint('Chat: $e');
      // Give the question back so it can be sent again.
      app.dropLastChat();
      if (mounted) {
        text.text = msg;
        toast(context, aiErrorText(context, e));
      }
    }
    if (mounted) {
      setState(() => busy = false);
      _down();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final soon = app.useSoon.where((p) => !p.expired).firstOrNull?.label(app.lang).toLowerCase();
    final asks = [
      if (soon != null) context.tr('What can I do with {0}?', '{0} తో ఏం చేయవచ్చు?', [soon]),
      context.tr('How long does cooked dal keep in the fridge?', 'వండిన పప్పు ఫ్రిజ్‌లో ఎన్ని రోజులు ఉంటుంది?'),
      context.tr('My curry is too salty. What now?', 'కూరలో ఉప్పు ఎక్కువైంది. ఏం చేయాలి?'),
      context.tr('What can I make for a school lunchbox?', 'స్కూల్ లంచ్ బాక్స్‌కు ఏం చేయవచ్చు?'),
    ];
    Widget tool(IconData i, String label, VoidCallback f) => Expanded(
      child: Panel(
        onTap: f,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(i, color: c.leaf, size: 28),
            const SizedBox(height: 6),
            Text(label, style: t.labelMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
    final foot = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: PageList(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(gap, 14, gap, 16),
              bar: TopBar(
                context.tr('Ask Genie', 'జీనీని అడగండి'),
                actions: [
                if (app.chat.isNotEmpty)
                  IconButton(
                    tooltip: context.tr('Clear chat', 'చాట్ తుడిచేయి'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: busy ? null : () => context.appRead.clearChat(),
                  ),
                ],
              ),
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      tool(
                        Icons.photo_camera_outlined,
                        context.tr('Scan fridge or bill', 'ఫ్రిజ్, బిల్లు ఫోటో'),
                        () => startScan(context),
                      ),
                      const SizedBox(width: 10),
                      tool(
                        Icons.auto_awesome,
                        context.tr('New recipe', 'కొత్త వంట'),
                        () => inventRecipe(context),
                      ),
                    ],
                  ),
                ),
                if (!app.ai.ready) ...[
                  const SizedBox(height: 14),
                  Panel(
                    color: c.leafTint,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.tr('Genie is off', 'జీనీ ఆఫ్‌లో ఉంది'), style: t.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          context.tr('Photos, new recipes and chat need an AI key. Everything else in the app works without it.', 'ఫోటోలు, కొత్త వంటలు, చాట్‌కు AI కీ కావాలి. మిగతా యాప్ అంతా అది లేకుండానే పనిచేస్తుంది.'),
                          style: t.bodyMedium,
                        ),
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: () => ensureAi(context),
                          child: Text(context.tr('Turn on', 'ఆన్ చేయండి')),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (app.chat.isEmpty) ...[
                  GenieSays(context.tr('No lamp needed. Just ask!', 'దీపం రుద్దక్కర్లేదు. అడిగేయండి!'), width: 130),
                  const SizedBox(height: 14),
                  for (final a in asks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        onTap: () => _send(a),
                        child: Text(a, style: t.titleSmall),
                      ),
                    ),
                ],
                for (final m in app.chat) _bubble(context, m),
                if (busy)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          context.tr('Thinking…', 'ఆలోచిస్తోంది…'),
                          style: t.bodyMedium?.copyWith(color: c.soft),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            ),
          ),
          Container(
            color: c.surface,
            padding: EdgeInsets.fromLTRB(gap, 10, 8, 10 + foot),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: text,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: context.tr('Ask about cooking or storing food', 'వంట గురించి ఏదైనా అడగండి'),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: context.tr('Send', 'పంపు'),
                  iconSize: 28,
                  color: c.leaf,
                  onPressed: busy || text.text.trim().isEmpty ? null : () => _send(text.text),
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(BuildContext context, ChatMsg m) {
    final t = Theme.of(context).textTheme, c = context.c;
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 10, left: m.mine ? 44 : 0, right: m.mine ? 0 : 20),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: m.mine ? c.leaf : c.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(m.mine ? 18 : 4),
            bottomRight: Radius.circular(m.mine ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(m.text, style: t.bodyLarge?.copyWith(color: m.mine ? c.onLeaf : c.ink)),
            if (m.dish.isNotEmpty)
              TextButton.icon(
                icon: const Icon(Icons.menu_book_outlined, size: 20),
                label: Text(context.tr('Full recipe: {0}', 'పూర్తి వంట: {0}', [m.dish])),
                onPressed: () => inventRecipe(context, wish: m.dish),
              ),
            if (m.shopping.isNotEmpty)
              TextButton.icon(
                icon: const Icon(Icons.add_shopping_cart, size: 20),
                label: Text(
                  context.tr('Add {0} to shopping list', '{0} జాబితాలో చేర్చు', [m.shopping.length]),
                ),
                onPressed: () {
                  final a = context.appRead;
                  a.addParsedToShopping(parseQuickAdd(m.shopping.join('\n')));
                  toast(context, trIn(a.lang, 'Added to your list', 'జాబితాలో చేర్చాం'));
                },
              ),
          ],
        ),
      ),
    );
  }
}
