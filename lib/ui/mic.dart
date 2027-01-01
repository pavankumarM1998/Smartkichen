import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../state.dart';
import 'common.dart';

/// Speak instead of typing. [onText] gets the words so far, again and again,
/// until the person pauses.
class MicBar extends StatefulWidget {
  final String hint;
  final void Function(String text, bool last) onText;
  const MicBar({super.key, required this.hint, required this.onText});
  @override
  State<MicBar> createState() => _MicBarState();
}

class _MicBarState extends State<MicBar> {
  bool on = false;

  /// Shown in the bar itself: a toast would sit behind the sheet this is on.
  String? problem;
  late final AppState app = context.appRead;

  @override
  void dispose() {
    if (on) app.ears.stop();
    super.dispose();
  }

  String get _lang => app.profile.speakLang.isEmpty ? app.lang : app.profile.speakLang;

  Future<void> _toggle() async {
    if (on) {
      await app.ears.stop();
      if (mounted) setState(() => on = false);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      on = true;
      problem = null;
    });
    var heard = false;
    final ok = await app.ears.listen(
      _lang,
      (t, last) {
        heard = heard || t.isNotEmpty;
        if (mounted) widget.onText(t, last);
      },
      () {
        if (!mounted) return;
        setState(() {
          on = false;
          if (!heard) problem = app.tr('Did not hear anything. Try again.', 'ఏమీ వినిపించలేదు. మళ్ళీ చెప్పండి.');
        });
      },
    );
    if (ok || !mounted) return;
    setState(() {
      on = false;
      problem = kIsWeb
          ? app.tr('Could not listen. Allow the microphone for this site, or try Chrome or Edge.', 'వినలేకపోయాం. ఈ సైట్‌కు మైక్ అనుమతి ఇవ్వండి, లేదా Chrome, Edge లో ప్రయత్నించండి.')
          : app.tr(
        'Could not listen. Allow the microphone for CookGenie in phone settings.',
        'వినలేకపోయాం. ఫోన్ సెట్టింగ్స్‌లో CookGenie కి మైక్ అనుమతి ఇవ్వండి.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme;
    final speak = context.app.profile.speakLang.isEmpty ? context.app.lang : context.app.profile.speakLang;
    return Panel(
      color: on ? c.leafTint : c.raised,
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      child: Row(
        children: [
          IconButton.filled(
            tooltip: on ? context.tr('Stop listening', 'వినడం ఆపు') : context.tr('Speak', 'మాట్లాడండి'),
            iconSize: 28,
            padding: const EdgeInsets.all(12),
            style: IconButton.styleFrom(
              backgroundColor: on ? c.chilli : c.leaf,
              foregroundColor: on ? c.surface : c.onLeaf,
            ),
            onPressed: _toggle,
            icon: Icon(on ? Icons.stop : Icons.mic),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  on ? context.tr('Listening…', 'వింటున్నాం…') : context.tr('Speak', 'మాట్లాడండి'),
                  style: t.titleSmall,
                ),
                Semantics(
                  liveRegion: problem != null,
                  child: Text(
                    problem ?? widget.hint,
                    style: problem == null ? t.bodySmall : t.bodySmall?.copyWith(color: c.chilli),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: context.tr('Language you speak', 'మీరు మాట్లాడే భాష'),
            initialValue: speak,
            enabled: !on,
            onSelected: (l) => app.setProfile(app.profile.copyWith(speakLang: l)),
            itemBuilder: (_) => [
              for (final l in languages.entries) PopupMenuItem(value: l.key, child: Text(l.value)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Text(languages[speak]!, style: t.labelMedium?.copyWith(color: c.leaf)),
                  Icon(Icons.arrow_drop_down, color: c.leaf),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
