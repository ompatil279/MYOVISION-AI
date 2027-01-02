import 'investigator.dart';
import '../vision/motion.dart';
import 'attempts.dart';
import '../vision/cadence.dart';
import '../vision/twin.dart';
import 'performance_report.dart';
import 'coaching.dart';
import 'body.dart';
import '../vision/loading.dart';
import 'load_report.dart';

import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../vision/biomechanics.dart';

Future<bool?> editBody(BuildContext context, Journal j) async {
  final key = GlobalKey<FormState>();
  final values = [j.height, j.weight, j.resistance];
  bool busy = false;
  var equipment = j.setup;
  bool aligned = false;
  String? error;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          24,
          22,
          MediaQuery.viewInsetsOf(ctx).bottom + 32,
        ),
        child: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Body & resistance',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const Text(
                'Optional. Height scales camera motion after calibration. Weight and total external load are saved with each set. Clear a field to remove its default.',
              ),
              for (int i = 0; i < 3; i++) ...[
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: values[i]?.toString(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: [
                      'Height (cm)',
                      'Body weight (kg)',
                      'Resistance (kg)',
                    ][i],
                  ),
                  validator: (s) {
                    final v = s!.trim().replaceAll(',', '.');
                    if (v.isEmpty) {
                      values[i] = null;
                      return null;
                    }
                    final n = double.tryParse(v);
                    if (n == null ||
                        !n.isFinite ||
                        n < 0 ||
                        i != 2 && n == 0 ||
                        n > [300, 1000, 5000][i]) {
                      return 'Enter a valid value';
                    }
                    values[i] = n;
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<Setup>(
                initialValue: equipment,
                itemHeight: null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Resistance setup',
                ),
                items: [
                  for (final x in Setup.values)
                    DropdownMenuItem(value: x, child: Text(x.label)),
                ],
                onChanged: (v) => refresh(() {
                  equipment = v!;
                  aligned = false;
                }),
              ),
              if (equipment == Setup.pair)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: aligned,
                  title: const Text(
                    'Level camera, fixed distance, both weights moving parallel to the image',
                  ),
                  subtitle: const Text(
                    'Confirm for this set only to enable projected moments after calibration.',
                  ),
                  onChanged: (v) => refresh(() => aligned = v!),
                ),
              if (error != null) Text(error!),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!key.currentState!.validate()) return;
                        refresh(() => busy = true);
                        try {
                          if (equipment == Setup.body &&
                              values[2] != null &&
                              values[2] != 0) {
                            refresh(() {
                              error = 'Clear resistance or enter zero for body weight only.';
                              busy = false;
                            });
                            return;
                          }
                          await j.measurements(
                            values[0],
                            values[1],
                            values[2],
                            equipment: equipment,
                            aligned: aligned,
                          );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (_) {
                          if (ctx.mounted) {
                            refresh(() {
                              busy = false;
                              error = 'Unable to save. Try again.';
                            });
                          }
                        }
                      },
                child: const Text('Save measurements'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String fmt(num? x, [String suffix = '', int digits = 1]) =>
    x == null ? '—' : '${x.toStringAsFixed(digits)}$suffix';
Future<void> showMetrics(
  BuildContext context,
  Report r, {
  Journal? journal,
  Lift? lift,
}) async {
  final scale = r['scale'] as double?;
  final paths = r['paths'] as Map,
      trails = r['trails'] as Map,
      joints = r['joints'] as Map;
  String? chosen = trails.isEmpty ? null : trails.keys.first;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      Widget title(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(text, style: Theme.of(ctx).textTheme.titleMedium),
      );
      Widget table(List<String> headers, List<List<String>> rows) =>
          rows.isEmpty
          ? const Text('Insufficient tracking data')
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                horizontalMargin: 0,
                dataRowMinHeight: 46,
                dataRowMaxHeight: double.infinity,
                columns: [for (final h in headers) DataColumn(label: Text(h))],
                rows: [
                  for (final row in rows)
                    DataRow(cells: [for (final v in row) DataCell(Text(v))]),
                ],
              ),
            );
      Widget motion(double k, String unit) => table(
        ['Point', 'Path $unit', 'Peak $unit/s', 'Peak $unit/s²'],
        [
          for (final e in paths.entries)
            [
              e.key,
              for (final n in e.value) fmt(n == null ? null : n * k, '', 2),
            ],
        ],
      );
      return FractionallySizedBox(
        heightFactor: .91,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Movement report',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(
              'Observed • ${r['frames']} usable frames\nSampled brightness (0–255)   ${fmt(r['lightMin'])}–${fmt(r['lightMax'])}\nFrame arrival interval   ${fmt(r['gapMin'])}–${fmt(r['gapMax'])} ms\n\nThe pose model estimates all joint positions. A dash means insufficient data.',
            ),
            if (r['plannedTarget'] != null)
              Text(
                "Routine target · ${r['plannedTarget']} ${r['targetUnit'] ?? ''}",
              ),
            if (r['effort'] != null)
              Text("Self-rated effort · ${r['effort']}/10"),
            if (r['note'] != null) Text("Your note · ${r['note']}"),
            if (r['signals'] != null)
              FilledButton.icon(
                onPressed: () => Navigator.push(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) =>
                        Investigator(r, lift: lift, journal: journal),
                  ),
                ),
                icon: const Icon(Icons.timeline),
                label: const Text('Form Investigator'),
              ),
            Attempts(r),
            if (r['performance'] != null) PerformanceReport(r['performance']),
            if (r['partialReps'] != null)
              Text(
                "${r['fullReps']} full reps  ·  ${r['partialReps']} partial reps",
              ),
            if (r['coach'] != null) TechniqueReport(r['coach']),
            if (r['processing'] case final Map timing)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(timingText(timing)),
                ),
              ),
            if (r['heat'] != null)
              FilledButton.icon(
                icon: const Icon(Icons.view_in_ar),
                label: const Text('Replay muscle heatmap'),
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        HeatReplay(r['heat'], twin: Twin.read(r['twin'] ?? {})),
                  ),
                ),
              ),
            if (r['stability'] != null) StabilityReport(r['stability']),
            if (r['loading'] != null) LoadReport(r['loading']),
            title('Projected movement · 2D'),
            const Text(
              'Angles use the camera view. ROM is the largest minus smallest angle. Negative velocity means the angle is closing. Swipe tables sideways for more.',
            ),
            table(
              ['Joint', 'Min °', 'Max °', 'ROM °', 'Min °/s', 'Max °/s'],
              [
                for (final e in joints.entries)
                  [e.key, for (final v in (e.value as List).take(5)) fmt(v)],
              ],
            ),
            title('Alignment & symmetry'),
            Text(
              "Peak trunk tilt from image vertical   ${fmt(r['lean'], '°')}",
            ),
            const Text(
              'Largest simultaneous left–right angle gap. Asymmetry can be intentional during alternating movements.',
            ),
            table(
              ['Joint', 'Gap °'],
              [
                for (final e in (r['difference'] as Map).entries)
                  [e.key, fmt(e.value)],
              ],
            ),
            title('Rep timing'),
            Text(
              "${fmt(r['consistency'], '%')} consistency across ${r['intervals']} intervals. Needs three complete reps. Equal spacing scores 100%.",
            ),
            title('Trajectory & movement'),
            const Text(
              'One unit equals the longer image edge. Peak acceleration is sensitive to landmark noise.',
            ),
            motion(1, 'u'),
            if (chosen != null)
              StatefulBuilder(
                builder: (ctx, set) => Column(
                  children: [
                    DropdownButton<String>(
                      value: chosen,
                      items: [
                        for (final k in trails.keys)
                          DropdownMenuItem(value: k, child: Text(k)),
                      ],
                      onChanged: (v) => set(() => chosen = v),
                    ),
                    SizedBox(
                      height: 180,
                      width: double.infinity,
                      child: CustomPaint(painter: Trace(trails[chosen])),
                    ),
                    const Text(
                      'Last continuous samples • white start, mint end',
                    ),
                  ],
                ),
              ),
            title('Segment rotation · 2D'),
            table(
              ['Segment', 'Peak °/s'],
              [
                for (final e in (r['turns'] as Map).entries)
                  [e.key, fmt(e.value)],
              ],
            ),
            title('Model-based estimates · 3D'),
            Text(
              "Peak shoulder–pelvis twist   ${fmt(r['rotation'], '°')}\nCalculated from model depth around the camera vertical axis.",
            ),
            if (r['calibrated'] == true) ...[
              title('Inverse kinematics'),
              const Text(
                'Estimated bending range from calibrated limb lengths and 3D endpoint separation.',
              ),
              table(
                ['Joint', 'Estimated ROM °'],
                [
                  for (final e in joints.entries)
                    if (e.value[5] != null) [e.key, fmt(e.value[5])],
                ],
              ),
            ] else
              const Text(
                'Calibrate before tracking to enable inverse kinematics.',
              ),
            if (scale != null) ...[
              title('Estimated motion · metres'),
              const Text(
                'Height-scaled projection assumes fixed camera distance and movement parallel to the image.',
              ),
              motion(scale, 'm'),
            ],
            title('Entered values'),
            Text(
              "Height ${fmt(r['height'], ' cm')}   •   Weight ${fmt(r['weight'], ' kg')}\nResistance ${fmt(r['resistance'], ' kg')}\nThe camera cannot measure muscle force.",
            ),
          ],
        ),
      );
    },
  );
}

class Trace extends CustomPainter {
  Trace(this.points);
  final List points;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = const Color(0xff101d28);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      pen,
    );
    final k = (size.shortestSide - 20) / 1000;
    Offset pos(List p) => Offset(
      size.width / 2 + (p[0] - 500) * k,
      size.height / 2 + (p[1] - 500) * k,
    );
    for (int i = 1; i < points.length; i++) {
      canvas.drawLine(
        pos(points[i - 1]),
        pos(points[i]),
        pen
          ..strokeWidth = 2
          ..color = Color.lerp(
            Colors.blueGrey,
            const Color(0xff52ffd3),
            i / points.length,
          )!,
      );
    }
    canvas.drawCircle(pos(points.first), 5, pen..color = Colors.white);
    canvas.drawCircle(
      pos(points.last),
      3,
      pen..color = const Color(0xff52ffd3),
    );
  }

  @override
  bool shouldRepaint(Trace old) => old.points != points;
}

class StabilityReport extends StatelessWidget {
  const StabilityReport(this.data, {super.key});
  final Report data;
  @override
  Widget build(BuildContext context) {
    final score = data['score'] as num?;
    final parts = List<Report>.from(data['parts'])
      ..sort((a, b) => (b['lost'] as num).compareTo(a['lost']));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Movement stability · experimental',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (score == null)
              const Text(
                'Insufficient movement or tracking quality. Keep the phone still and the whole moving side visible.',
              )
            else ...[
              Text(
                '${score.toStringAsFixed(1)} / 100   ·   ${(data['ms'] / 1000).toStringAsFixed(1)} s scored',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Text(
                'Start at 100. Subtract the points lost below. Each row shows the loss and its maximum, averaged over scored time. Unavailable checks carry no weight.',
              ),
              for (final item in parts)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    "${item['label']}   −${item['lost'].toStringAsFixed(1)} of ${item['weight'].toStringAsFixed(1)}",
                  ),
                ),
            ],
            const SizedBox(height: 10),
            const Text(
              'Orange rings mark possible deviations. Camera angle, tracking errors and intentional technique changes can affect this estimate. It has no validated cutoff and cannot measure physiological muscle stability or diagnose balance problems.',
            ),
          ],
        ),
      ),
    );
  }
}
