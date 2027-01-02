import 'dart:math';

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../logic/genie.dart';
import '../logic/kitchen.dart';
import '../logic/quick_add.dart';
import '../models.dart';
import '../services/ai_service.dart';
import '../state.dart';
import 'ai_setup.dart';
import 'common.dart';
import 'cook_tab.dart';
import 'recipe_screen.dart';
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

  /// The last question. It goes to the top of the page, or as near as it can,
  /// so that a long answer is read from its start.
  var asked = GlobalKey();

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) async {
    // The list builds only what is near and guesses the rest of its length, so
    // this takes a few goes: to the end, then up to the question.
    for (var i = 0; i < 9 && mounted && scroll.hasClients; i++) {
      final q = asked.currentContext, from = scroll.offset, page = scroll.position;
      if (q == null) {
        scroll.jumpTo(i < 2 ? page.maxScrollExtent : max(0, from - page.viewportDimension * .8));
      } else if (q.mounted) {
        await Scrollable.ensureVisible(q, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
      await WidgetsBinding.instance.endOfFrame;
      if (q != null && (!scroll.hasClients || scroll.offset == from)) return;
    }
  });

  Future<void> _send(String msg) async {
    msg = msg.trim();
    if (msg.isEmpty || busy) return;
    final app = context.appRead;
    app.addChat(ChatMsg(true, msg));
    asked = GlobalKey();
    text.clear();
    if (app.ai.ready && wantsNew(msg)) return _new(msg);
    // The book answers first: at once, for free and without internet.
    final known = genieAnswer(msg, app) ?? (app.ai.ready ? null : genieCannot(app));
    if (known != null) {
      app.addChat(known);
      setState(() {});
      return _show();
    }
    await _ask(msg);
  }

  /// Suggests dishes that are not in the book.
  Future<void> _new(String wish, [String? said]) => _wait(said ?? wish, () async {
    final app = context.appRead;
    final shown = [
      for (final m in app.chat)
        for (final i in m.ideas) i.title,
    ];
    final fresh = <Idea>[], old = <String>[];
    // Many of its ideas are in the book already. With too few left, it looks once more.
    for (var go = 0; go < 2 && fresh.length < 3; go++) {
      try {
        for (final i in await app.ai.ideas(
          profile: app.today,
          have: app.haveNames,
          useFirst: app.useSoonNames,
          known: [...old, ...shown.reversed.take(15), ...knownDishes(wish, app)],
          wish: wish,
        )) {
          final known = shown.contains(i.title) || inTheBook(i.title, app) || inTheBook(i.local, app) || fresh.any((f) => f.title == i.title);
          known ? old.add(i.title) : fresh.add(i);
        }
      } on AiException {
        if (fresh.isEmpty) rethrow;
        break;
      }
    }
    if (fresh.isEmpty) throw const AiException(AiError.failed, 'only known dishes');
    return ChatMsg(
      false,
      app.tr(
        'These are not in the app yet. Choose one and I will write the recipe.',
        'ఇవి యాప్‌లో ఇంకా లేవు. ఒకటి ఎంచుకోండి, వంట రాసి ఇస్తాను.',
      ),
      ideas: fresh.take(5).toList(),
    );
  });

  /// More for the last question, whatever was shown for it so far.
  Future<void> _more() async {
    final app = context.appRead, others = app.tr('Show me others', 'ఇంకా చూపించు');
    final wish = app.chat.where((m) => m.mine && m.text != others).lastOrNull?.text;
    if (busy || wish == null) return;
    app.addChat(ChatMsg(true, others));
    asked = GlobalKey();
    await _new(wish, others);
  }

  Future<void> _make(Idea i) async {
    final app = context.appRead, have = app.recipe(i.made);
    if (have != null) return go(context, RecipeScreen(have));
    final r = await inventRecipe(context, wish: '${i.title}. ${i.about}');
    if (r != null) app.ideaMade(i, r);
  }

  /// Sends the last question to the AI as well.
  Future<void> _askAi() async {
    final app = context.appRead;
    if (busy || app.chat.length < 2) return;
    final free = app.chat.last, msg = app.chat[app.chat.length - 2].text;
    app.dropLastChat();
    await _ask(msg, orElse: free);
  }

  Future<void> _ask(String msg, {ChatMsg? orElse}) {
    final app = context.appRead;
    return _wait(
      msg,
      () => app.ai.chat(profile: app.profile, history: app.chat, have: app.haveNames, useFirst: app.useSoonNames),
      orElse: orElse,
    );
  }

  Future<void> _wait(String msg, Future<ChatMsg> Function() work, {ChatMsg? orElse}) async {
    final app = context.appRead;
    setState(() => busy = true);
    _show();
    try {
      app.addChat(await work());
    } catch (e) {
      debugPrint('Chat: $e');
      if (orElse != null) {
        app.addChat(orElse);
      } else {
        // Give the question back so it can be sent again.
        app.dropLastChat();
        if (mounted && msg != app.tr('Show me others', 'ఇంకా చూపించు')) text.text = msg;
      }
      if (mounted) toast(context, aiErrorText(context, e));
    }
    if (mounted) {
      setState(() => busy = false);
      _show();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final soon = app.useSoon.where((p) => !p.expired).firstOrNull?.label(app.lang).toLowerCase();
    final asks = [
      if (app.ai.ready) context.tr('Show me new dishes', 'కొత్త వంటలు చూపించు'),
      context.tr('What can I cook now?', 'ఇప్పుడు ఏం వండవచ్చు?'),
      if (soon != null) context.tr('What can I do with {0}?', '{0}తో ఏం చేయవచ్చు?', [soon]),
      context.tr('What should I use first?', 'ముందు ఏవి వాడాలి?'),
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
              middle: true,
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
                        Text(context.tr('Genie answers for free', 'జీనీ ఉచితంగా జవాబిస్తుంది'), style: t.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(
                            'Ask about dishes, your kitchen, what to use first, swaps, or a dish that went wrong. It works without internet. Photos, new recipes and other questions need an AI key.',
                            'వంటలు, మీ వంటిల్లు, ముందు వాడాల్సినవి, దేనికి బదులు ఏది, పాడైన వంట గురించి అడగండి. ఇంటర్నెట్ లేకుండా పనిచేస్తుంది. ఫోటోలు, కొత్త వంటలు, మిగతా ప్రశ్నలకు AI కీ కావాలి.',
                          ),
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
                for (final (i, m) in app.chat.indexed) ...[
                  _bubble(context, m, key: i == app.chat.lastIndexWhere((m) => m.mine) ? asked : null),
                  for (final id in m.dishes)
                    if (app.recipe(id) case final r?)
                      RecipeRow(matchRecipe(r, app.pantry, app.today)),
                  for (final idea in m.ideas) _idea(context, idea),
                  if ((m.free || m.ideas.isNotEmpty) && app.ai.ready && !busy && i == app.chat.length - 1)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: m.dishes.isEmpty && m.ideas.isEmpty
                          ? TextButton.icon(
                              icon: const Icon(Icons.auto_awesome, size: 20),
                              label: Text(context.tr('Ask the AI too', 'AI ని కూడా అడగండి')),
                              onPressed: _askAi,
                            )
                          : TextButton.icon(
                              icon: const Icon(Icons.auto_awesome, size: 20),
                              label: Text(
                                m.ideas.isEmpty
                                    ? context.tr('Show me new dishes', 'కొత్త వంటలు చూపించు')
                                    : context.tr('Show me others', 'ఇంకా చూపించు'),
                              ),
                              onPressed: _more,
                            ),
                    ),
                ],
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
            padding: EdgeInsets.fromLTRB(gap, 10, 8, 10 + foot) + context.sides(middle: true),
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

  Widget _idea(BuildContext context, Idea i) {
    final t = Theme.of(context).textTheme, c = context.c, made = context.app.recipe(i.made) != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        onTap: busy ? null : () => _make(i),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i.local, style: t.titleMedium),
                  const SizedBox(height: 2),
                  Text(i.about, style: t.bodyMedium),
                  const SizedBox(height: 6),
                  Text(
                    made ? context.tr('Open the recipe', 'వంట తెరువు') : context.tr('Write the recipe', 'వంట రాసివ్వు'),
                    style: t.labelLarge?.copyWith(color: c.leaf),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(made ? Icons.chevron_right : Icons.auto_awesome, color: c.leaf),
          ],
        ),
      ),
    );
  }

  Widget _bubble(BuildContext context, ChatMsg m, {Key? key}) {
    final t = Theme.of(context).textTheme, c = context.c;
    return Align(
      key: key,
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
