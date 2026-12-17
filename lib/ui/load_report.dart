import 'package:material_ui/material_ui.dart';

import '../vision/biomechanics.dart';
import '../vision/motion.dart';

class LoadReport extends StatelessWidget {
  const LoadReport(this.r, {super.key});
  final Report r;
  String n(num? v) => v?.toStringAsFixed(1) ?? '—';
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), groups = r['groups'] as List;
    final paired = r['paired'],
        moments = r['moments'] as List,
        trend = r['trend'] as List;
    final lift = Lift.values.byName(r['lift']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Relative loading · ${lift.title}',
              style: theme.textTheme.titleMedium,
            ),
            Text(r['setup']),
            const SizedBox(height: 8),
            const Text(
              'Model estimate only. A phone cannot measure muscle tension, electrical activation, internal tissue stress or damage.',
            ),
            if (r['reason'] != null)
              Text(
                r['reason'],
                style: TextStyle(color: theme.colorScheme.primary),
              )
            else ...[
              const SizedBox(height: 12),
              Text(
                '${n(r['seconds'])} s estimated under load',
                style: theme.textTheme.titleMedium,
              ),
              const Text(
                '0–100 index within this exercise and setup. Higher means more estimated demand. Scores are not percentages of capacity. Mean and peak use the higher visible side at each instant.',
              ),
              if (trend.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 72,
                  child: CustomPaint(
                    painter: DemandPlot(trend, theme.colorScheme.primary),
                  ),
                ),
                const Text(
                  'Highest primary score · recent loaded samples, oldest first. Gaps omitted.',
                ),
              ],
              for (final row in r['phases'])
                Text(
                  '${row[0]} · ${n(row[1])} s · mean ${n(row[2])} · peak ${n(row[3])}',
                ),
            ],
            for (final row in groups) ...[
              const SizedBox(height: 12),
              Text('${row[0]} · ${row[1]}', style: theme.textTheme.titleSmall),
              if (row[2] != null) ...[
                const SizedBox(height: 4),
                LinearProgressIndicator(value: (row[2] / 100).clamp(0.0, 1.0)),
                if (r['byMuscle']?[row[0]] != null)
                  Text(
                    (r['byMuscle'][row[0]] as Map).entries
                        .map((e) => '${e.key} ${n(e.value)}')
                        .join('  ·  '),
                    style: theme.textTheme.bodySmall,
                  ),
                if (r['sides']?[row[0]] != null)
                  Text(
                    "Matched demand  L ${n(r['sides'][row[0]][0])}  ·  R ${n(r['sides'][row[0]][1])}",
                  ),
                Text(
                  'Mean ${n(row[2])} · peak ${n(row[3])} · ${row[4]} confidence',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
            const Divider(height: 28),
            if (moments.any((x) => x != null)) ...[
              Text(
                '${r['joint']} · external gravity moment',
                style: theme.textTheme.titleSmall,
              ),
              Text('Peak L ${n(moments[0])} · R ${n(moments[1])} N·m'),
              const Text(
                'Low confidence. Dumbbells only, using the wrist as the load point. Excludes limb weight, inertia and joint contact forces.',
              ),
              if (paired != null)
                Text(
                  'Matched means L ${n(paired[0])} · R ${n(paired[1])} N·m. Relative gap ${n(paired[2].abs())}% of the sum${paired[2].abs() < .05 ? "" : " • larger on the ${paired[2] > 0 ? "left" : "right"}"}.',
                )
              else
                const Text(
                  'Both sides need at least one second of matched tracking to compare.',
                ),
            ] else
              const Text(
                'Joint moments and side differences unavailable. They require paired dumbbells, height calibration, camera alignment and clear arm landmarks during a supported arm exercise.',
              ),
          ],
        ),
      ),
    );
  }
}

class DemandPlot extends CustomPainter {
  DemandPlot(this.samples, this.color);
  final List samples;
  final Color color;
  @override
  void paint(Canvas c, Size size) {
    final pen = Paint()..color = color.withAlpha(60);
    for (final level in [0.0, .5, 1.0]) {
      c.drawLine(
        Offset(0, size.height * level),
        Offset(size.width, size.height * level),
        pen,
      );
    }
    final path = Path();
    for (int i = 0; i < samples.length; i++) {
      final x = size.width * i / (samples.length - 1),
          y = size.height * (1 - samples[i] / 100);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    c.drawPath(
      path,
      pen
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(DemandPlot old) =>
      old.samples != samples || old.color != color;
}
