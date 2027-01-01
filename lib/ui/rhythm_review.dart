import 'package:material_ui/material_ui.dart';

import '../vision/rhythm.dart';
import 'design.dart';

class RhythmReview extends StatelessWidget {
  const RhythmReview(this.stats, this.onReplay, {super.key});
  final Rhythm stats;
  final VoidCallback onReplay;
  @override
  Widget build(BuildContext context) {
    final median = stats.median, shift = stats.shift;
    if (median == null && stats.best < 2) return const SizedBox.shrink();
    Widget metric(String name, String value, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: const TextStyle(color: Color(0xffb8c9de), fontSize: 13),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: midnight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xff304457)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.graphic_eq_rounded, color: aqua),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Set rhythm · ${stats.count} tracked',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 22,
            runSpacing: 8,
            children: [
              if (median != null)
                metric(
                  'Median rep',
                  '${(median / 1000).toStringAsFixed(2)} s',
                  aqua,
                ),
              if (shift != null)
                metric(
                  'Time change',
                  '${shift > 0 ? "+" : ""}${(shift / 1000).toStringAsFixed(2)} s',
                  lilac,
                ),
            ],
          ),
          if (shift != null)
            const Text(
              'Last three vs first three · median time including pauses',
              style: TextStyle(color: Color(0xffbdccdd), fontSize: 13),
            ),
          if (stats.best >= 2) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: aqua,
                foregroundColor: midnight,
              ),
              onPressed: onReplay,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('Review best streak · ${stats.best} reps'),
            ),
          ],
        ],
      ),
    );
  }
}
