import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';

class Bar {
  final String label;
  final double value;
  const Bar(this.label, this.value);
}

/// One measure over time: thin bars, one goal line, and the picked bar's value
/// in words. Tapping a bar picks it; the last one is picked at first.
class BarChart extends StatefulWidget {
  final List<Bar> bars;

  /// 0 leaves the line out.
  final double goal;
  final String goalLabel;
  final String Function(double) format;

  /// For a limit (money), going over is a warning. For a target it is not.
  final bool limit;
  final String overLabel;
  const BarChart({
    super.key,
    required this.bars,
    required this.format,
    this.goal = 0,
    this.goalLabel = '',
    this.limit = false,
    this.overLabel = '',
  });
  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? picked;

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = Theme.of(context).textTheme, w = widget;
    final at = min(picked ?? w.bars.length - 1, w.bars.length - 1);
    final top = max(1.0, [...w.bars.map((b) => b.value), w.goal].reduce(max)) * 1.06;
    bool over(double v) => w.limit && w.goal > 0 && v > w.goal;
    final now = w.bars[at];
    const height = 132.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(w.format(now.value), style: t.headlineMedium),
            const SizedBox(width: 8),
            Expanded(child: Text(now.label, style: t.bodyMedium?.copyWith(color: c.soft))),
            if (over(now.value)) ...[
              Icon(Icons.warning_amber_rounded, size: 18, color: c.chilli),
              const SizedBox(width: 4),
              Text(w.overLabel, style: t.labelMedium?.copyWith(color: c.chilli)),
            ],
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: height,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, b) in w.bars.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == at,
                        label: '${b.label}: ${w.format(b.value)}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => picked = i),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: 22,
                              height: b.value <= 0 ? 2 : max(4, height * b.value / top),
                              decoration: BoxDecoration(
                                color: b.value <= 0
                                    ? c.line
                                    : (over(b.value) ? c.chilli : c.leaf).withValues(alpha: i == at ? 1 : .45),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (w.goal > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: height * w.goal / top,
                  child: IgnorePointer(child: Container(height: 1.5, color: c.soft)),
                ),
            ],
          ),
        ),
        Container(height: 1, color: c.line),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (i, b) in w.bars.indexed)
                Expanded(
                  child: Text(
                    b.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    softWrap: false,
                    style: t.labelSmall?.copyWith(color: i == at ? c.ink : c.soft),
                  ),
                ),
            ],
          ),
        ),
        if (w.goal > 0) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Container(width: 16, height: 1.5, color: c.soft),
              const SizedBox(width: 8),
              Expanded(child: Text('${w.goalLabel}: ${w.format(w.goal)}', style: t.bodySmall)),
            ],
          ),
        ],
      ],
    );
  }
}

/// A single amount against a single limit or target.
class Meter extends StatelessWidget {
  final double value, goal;
  final bool limit;
  const Meter({super.key, required this.value, required this.goal, this.limit = false});
  @override
  Widget build(BuildContext context) {
    final c = context.c, over = limit && value > goal;
    return ExcludeSemantics(
      child: Container(
        height: 12,
        decoration: BoxDecoration(color: c.leafTint, borderRadius: BorderRadius.circular(6)),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: goal <= 0 ? 0 : (value / goal).clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: over ? c.chilli : c.leaf,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
    );
  }
}
