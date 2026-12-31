import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/dish_photos.dart';
import '../state.dart';
import 'art.dart';
import 'common.dart';

/// Who took the dish photos, and under which licence they may be used.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = Theme.of(context).textTheme, c = context.c;
    final licences = {for (final p in dishPhotos.values) p.license: p.licenseUrl};
    final shown = [
      for (final MapEntry(key: id, value: p) in dishPhotos.entries)
        if (app.recipe(id) case final r?) (r, p),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Photo credits', 'ఫోటోల వివరాలు'))),
      body: PageList(
        children: [
          Text(
            context.tr(
              'The dish photos are free photos from Wikimedia Commons. They were cropped and their colours adjusted. The changed photos keep the licence of the original.',
              'వంటల ఫోటోలు Wikimedia Commons నుండి తీసుకున్న ఉచిత ఫోటోలు. వాటిని కత్తిరించి, రంగులు సరిచేశాం. మార్చిన ఫోటోలకు కూడా అసలు ఫోటో లైసెన్సే వర్తిస్తుంది.',
            ),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'A few dishes borrow the photo of a very similar dish. Under each photo is the name its photographer gave it.',
              'కొన్ని వంటలకు అదే వంటలా కనిపించే మరో వంట ఫోటో పెట్టాం. ప్రతి ఫోటో కింద ఫోటో తీసినవారు పెట్టిన పేరు ఉంది.',
            ),
            style: t.bodyMedium,
          ),
          const SizedBox(height: 10),
          SelectableText(
            [
              for (final MapEntry(key: name, value: url) in licences.entries)
                url.isEmpty ? name : '$name: $url',
            ].join('\n'),
            style: t.bodySmall,
          ),
          const SizedBox(height: 14),
          for (final (r, p) in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(width: 72, height: 60, child: DishArt(r, size: 72)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title(app.lang), style: t.titleSmall),
                          Text('“${p.title}”', style: t.bodySmall?.copyWith(color: c.ink)),
                          Text('${p.author} · ${p.license}', style: t.bodySmall?.copyWith(color: c.ink)),
                          SelectableText(p.page, style: t.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
