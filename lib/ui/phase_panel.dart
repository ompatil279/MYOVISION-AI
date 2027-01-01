import 'package:material_ui/material_ui.dart';

import '../vision/phase_lens.dart';
import 'design.dart';

class PhasePanel extends StatefulWidget {
  const PhasePanel(this.rows, this.index, {super.key});
  final List<Map> rows;
  final int index;

  @override
  State<PhasePanel> createState() => _PhasePanelState();
}

class _PhasePanelState extends State<PhasePanel> {
  int? pin;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows, index = widget.index;
    final split = RepSplit.read(rows[index]);
    if (split == null || split.variation == null) {
      return const Text('Phase comparison unavailable for this attempt.');
    }
    final ref = pin;
    final prior = ref == null || ref >= rows.length
        ? null
        : RepSplit.read(rows[ref]);
    final compare = prior != null && ref != index && prior.matches(split);
    final shift = phaseShift(rows, index);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final max = [
      split.down,
      split.up,
      if (compare) ...[prior.down, prior.up],
    ].reduce((a, b) => a > b ? a : b);
    String seconds(int n) => '${(n / 1000).toStringAsFixed(2)} s';

    Widget lane(String title, int value, int? baseline, Color ink) {
      final diff = value - (baseline ?? value);
      Widget bar(int n, double height, Color color) => LayoutBuilder(
        builder: (_, box) => Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            height: height,
            width: box.maxWidth * n / max,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(
                  title,
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                ),
                Text(seconds(value)),
              ],
            ),
            const SizedBox(height: 6),
            bar(value, 9, ink),
            if (baseline != null) ...[
              const SizedBox(height: 4),
              bar(baseline, 4, Colors.white60),
              const SizedBox(height: 4),
              Text(
                'Pinned ${seconds(baseline)} · ${diff == 0 ? "Same" : "${diff > 0 ? '+' : ''}${seconds(diff)}"}',
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xff364e62)),
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff142f37), midnight],
        ),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'PHASE LENS',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.8,
                color: aqua,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Attempt ${index + 1}${compare ? " vs pinned ${ref! + 1}" : ""}',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            lane('Lowering', split.down, compare ? prior.down : null, aqua),
            lane('Lifting', split.up, compare ? prior.up : null, lilac),
            if (shift != null) ...[
              const Divider(height: 26, color: Colors.white24),
              Text(
                shift.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Text(
                'Last two attempts through this rep vs the previous three (median).',
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Camera estimates include pauses.',
              style: TextStyle(color: Color(0xffc1d0dd)),
            ),
            if (ref == index)
              const Text('Select another attempt on the timeline to compare.')
            else if (ref != null && !compare)
              const Text(
                'Choose the same side and variation as the pinned attempt.',
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: aqua,
                foregroundColor: midnight,
              ),
              icon: Icon(
                ref == null ? Icons.push_pin_outlined : Icons.close_rounded,
              ),
              label: Text(ref == null ? 'Pin for comparison' : 'Clear pin'),
              onPressed: () {
                pulse(context);
                setState(() => pin = ref == null ? index : null);
              },
            ),
          ],
        ),
      ),
    );
  }
}
