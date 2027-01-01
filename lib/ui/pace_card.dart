import 'package:material_ui/material_ui.dart';

import '../data/pace_history.dart';
import 'design.dart';

class PaceCard extends StatefulWidget {
  const PaceCard(this.sets, this.apply, {super.key});
  final List<PaceSet> sets;
  final ValueChanged<int> apply;
  @override
  State<PaceCard> createState() => _PaceCardState();
}

class _PaceCardState extends State<PaceCard> {
  int selected = 0;
  String seconds(double v) => '${(v / 1000).toStringAsFixed(2)} s';
  @override
  Widget build(BuildContext context) {
    final sets = widget.sets;
    if (sets.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Save a set with three well-tracked full reps to see your pace here.',
        ),
      );
    }
    final index = selected.clamp(0, sets.length - 1);
    final item = sets[index];
    final previous = sets.elementAtOrNull(index + 1);
    final mismatch = previous == null ? null : item.mismatch(previous);
    final difference = item.median - (previous?.median ?? item.median);
    final peak = sets.map((s) => s.median).reduce((a, b) => a > b ? a : b);
    final local = MaterialLocalizations.of(context);
    String stamp(PaceSet p) =>
        '${local.formatMediumDate(p.time)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(p.time))}';
    const detail = TextStyle(color: Color(0xffc0cedd), fontSize: 13);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff182d3e), midnight],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xff35475b)),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.multiline_chart_rounded, color: aqua),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'YOUR PACE   /   ${index == 0 ? "LATEST" : "$index BACK"}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: aqua,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(stamp(item), style: detail),
            Text(
              seconds(item.median),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 36,
                letterSpacing: -1,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text('Median per rep · ${item.variation}', style: detail),
            Text(
              '${item.load == null ? "Load unrecorded" : "${item.load} kg"} · ${item.view ?? "View unconfirmed"}',
              style: detail,
            ),
            if (sets.length > 1) ...[
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (ctx, box) {
                  final w = (box.maxWidth / sets.length).clamp(48.0, 72.0);
                  return SizedBox(
                    height: 106,
                    child: ListView.builder(
                      reverse: true,
                      scrollDirection: Axis.horizontal,
                      itemExtent: w,
                      itemCount: sets.length,
                      itemBuilder: (ctx, i) {
                        final p = sets[i];
                        final on = i == index;
                        return Semantics(
                          button: true,
                          selected: on,
                          label: '${stamp(p)}, ${seconds(p.median)}',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => selected = i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AnimatedContainer(
                                  duration: MediaQuery.disableAnimationsOf(ctx)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 230),
                                  curve: Curves.easeOut,
                                  height: 74 * p.median / peak,
                                  width: 24,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(9),
                                    color: on ? aqua : const Color(0xff617995),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      i == 0 ? 'Last' : '−$i',
                                      style: TextStyle(
                                        color: on ? aqua : Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              const Text(
                'Tap a bar to inspect a set · newest on right',
                style: detail,
              ),
            ],
            const Divider(height: 28, color: Colors.white24),
            if (previous != null)
              Text(
                mismatch != null
                    ? 'Change hidden · $mismatch'
                    : difference == 0
                    ? 'Same median as previous set'
                    : '${seconds(difference.abs())} ${difference > 0 ? "longer" : "shorter"} vs previous set',
                style: const TextStyle(
                  color: lilac,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              '${item.within} of ${item.count} tracked reps within 15% of this median',
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: item.within / item.count,
                minHeight: 7,
                color: aqua,
                backgroundColor: Colors.white12,
              ),
            ),
            const SizedBox(height: 12),
            if (item.target case final int n)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: aqua,
                  foregroundColor: midnight,
                ),
                onPressed: () => widget.apply(n),
                icon: const Icon(Icons.timer_outlined),
                label: Text('Use $n s for practice'),
              )
            else
              const Text(
                'No preset within 15%. Select a pace manually.',
                style: detail,
              ),
            const Text(
              'Includes pauses. Use your own comfortable pace.',
              style: detail,
            ),
          ],
        ),
      ),
    );
  }
}
