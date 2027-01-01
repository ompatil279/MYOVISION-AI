import '../vision/phase_lens.dart';
import 'phase_panel.dart';
import '../vision/rhythm.dart';
import 'rhythm_strip.dart';
import 'rhythm_review.dart';
import '../vision/trace_reference.dart';
import '../vision/tempo.dart';

import 'package:material_ui/material_ui.dart';

import '../vision/twin.dart';
import 'body.dart';

class Attempts extends StatefulWidget {
  const Attempts(this.data, {super.key});
  final Map data;
  @override
  State<Attempts> createState() => _AttemptsState();
}

class _AttemptsState extends State<Attempts> {
  int selected = 0;
  final strip = ScrollController();
  @override
  void dispose() {
    strip.dispose();
    super.dispose();
  }

  void select(int next) {
    setState(() => selected = next);
    if (!strip.hasClients) return;
    final position = strip.position;
    final offset = (60.0 * next + 30 - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      strip.jumpTo(offset);
    } else {
      strip.animateTo(
        offset,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> review(Rhythm stats, List<Map> rows) async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Best timing streak',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            const Text(
              'Consecutive reps within your timing targets. Tap a rep to inspect its recorded details.',
            ),
            for (int i = stats.start; i < stats.start + stats.best; i++)
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text('Rep ${rows[i]["rep"]}'),
                subtitle: Text(seconds(rows[i]['ms'])),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    );
    if (mounted && chosen != null) select(chosen);
  }

  Widget jump(String title, List<int> matches, int current) {
    final next = matches.firstWhere(
      (i) => i > current,
      orElse: () => matches.first,
    );
    return OutlinedButton(
      onPressed: () => select(next),
      child: Text('$title (${matches.length})'),
    );
  }

  String seconds(num n) => '${(n / 1000).toStringAsFixed(2)} s';
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data['eventVersion'] != 1) return const SizedBox.shrink();
    final rows = (data['events'] as List).cast<Map>();
    if (rows.isEmpty) return const SizedBox.shrink();
    final index = selected.clamp(0, rows.length - 1);
    final row = rows[index];
    final target = data['tempoSeconds'] is int
        ? data['tempoSeconds'] as int
        : 0;
    final lowering = data['loweringSeconds'] is int
        ? data['loweringSeconds'] as int
        : 0;
    final stats = Rhythm(rows, target, lowering);
    final splits = rows.map((r) => loweringPace(r, target, lowering)).toList();
    final eligible = splits.whereType<Pace>().length;
    final matched = splits.where((p) => p == Pace.matched).length;
    final partials = <int>[], misses = <int>[], shifts = <int>[];
    bool hasSplit = false;
    bool missed(Pace? pace) => pace != null && pace != Pace.matched;
    for (int i = 0; i < rows.length; i++) {
      if (phaseShift(rows, i) != null) shifts.add(i);
      if (rows[i]['eccMs'] != null) hasSplit = true;
      if (rows[i]['full'] == false) partials.add(i);
      if (missed(splits[i]) || missed(paceFor(rows[i], target))) misses.add(i);
    }
    final full = rows.where((r) => r['full'] == true).toList();
    final maxMs = rows
        .map((r) => r['ms'] as int)
        .reduce((a, b) => a > b ? a : b);
    final key = row['rep']?.toString();
    final tape = data['heat'];
    final clip = key == null ? null : tape?['clips']?[key];
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rep timeline', style: Theme.of(context).textTheme.titleLarge),
            if (paceSummary(rows, target) case final String summary)
              Text(summary),
            if (lowering > 0 && lowering < target)
              Text(
                eligible == 0
                    ? 'Lowering · no eligible phase estimates'
                    : 'Lowering · $matched/$eligible estimated phases within 15% of $lowering s',
              ),
            if (partials.isNotEmpty || misses.isNotEmpty || shifts.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  if (shifts.isNotEmpty)
                    jump('Next phase change', shifts, index),
                  if (partials.isNotEmpty)
                    jump('Next partial', partials, index),
                  if (misses.isNotEmpty)
                    jump('Next timing miss', misses, index),
                ],
              ),
            const Text(
              'Select an attempt. Bar height shows duration within this set.',
            ),
            SizedBox(
              height: 110,
              child: ListView.builder(
                controller: strip,
                itemExtent: 60,
                scrollDirection: Axis.horizontal,
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final r = rows[i];
                  final beat = classifyBeat(r, target, lowering);
                  final ink = scheme.brightness == Brightness.dark
                      ? beat.ink
                      : Color.lerp(beat.ink, Colors.black, .48)!;
                  final label = r['full'] == true ? 'R${r["rep"]}' : 'Part';
                  return Semantics(
                    selected: index == i,
                    label:
                        'Attempt ${i + 1}, ${seconds(r["ms"])}, ${beat.title}',
                    child: InkWell(
                      onTap: () => setState(() => selected = i),
                      child: SizedBox(
                        width: 60,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Icon(beat.icon, size: 16, color: ink),
                            const SizedBox(height: 3),
                            AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              width: index == i ? 34 : 22,
                              height: 46 * r['ms'] / maxMs,
                              decoration: BoxDecoration(
                                color: index == i ? ink : ink.withAlpha(155),
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontWeight: index == i
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            RhythmReview(stats, () => review(stats, rows)),
            const Divider(),
            Text(
              'Attempt ${index + 1} · ${row["full"] ? "Full" : "Partial"} · ${seconds(row["ms"])}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${row["variation"]} · ${row["side"] == 0 ? "Left" : "Right"} · minimum landmark quality ${(100 * row["quality"]).round()}%',
            ),
            if (paceFor(row, target) case final Pace pace)
              Text('${pace.label} · $target s target'),
            if (splits[index] case final Pace phase)
              Text('Lowering · ${phase.label} · $lowering s target'),
            if (row['tracked'] == true)
              Text(
                'Range ${row["range"].round()}° · ${row["min"].round()}° to ${row["max"].round()}°',
              )
            else
              const Text('Limited tracking · range unavailable'),
            if (row['tracked'] == true &&
                row['trace'] is List &&
                row['trace'].length >= 2)
              AngleTrace(
                row['trace'],
                reference: earlierTrace(rows, index),
                key: ValueKey(index),
              ),
            if (hasSplit)
              PhasePanel(rows, index, key: ObjectKey(data['events'])),
            if (row['conMs'] != null && RepSplit.read(row) != null)
              Text(
                'Estimated concentric ${seconds(row["conMs"])} · eccentric ${seconds(row["eccMs"])}\nSplit at the furthest angle. Pauses included.',
              ),
            for (final cue in row['cues'])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: Text(cue),
              ),
            if (clip != null)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HeatReplay({
                      ...tape as Map,
                      'clips': {key: clip},
                    }, twin: Twin.read(data['twin'] ?? {})),
                  ),
                ),
                child: const Text('Replay this rep'),
              ),
            if (full.length >= 2) ...[
              const Divider(),
              Text(
                'First → last full · ${seconds(full.first["ms"])} → ${seconds(full.last["ms"])}',
              ),
              if (full.first['side'] == full.last['side'] &&
                  full.first['range'] != null &&
                  full.last['range'] != null)
                Text(
                  'Range · ${full.first["range"].round()}° → ${full.last["range"].round()}°',
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class AngleTrace extends StatefulWidget {
  const AngleTrace(this.points, {this.reference, super.key});
  final Map? reference;
  final List points;
  @override
  State<AngleTrace> createState() => _TraceState();
}

class _TraceState extends State<AngleTrace> {
  int index = 0;
  bool compare = false;
  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final i = index.clamp(0, points.length - 1);
    final reference = widget.reference;
    final List? other = compare && reference != null
        ? reference['trace']
        : null;
    final fraction = points[i][0] / points.last[0];
    final j = other == null ? 0 : nearestSample(other, fraction);
    final label =
        '${points[i][1]}° at ${(points[i][0] / 1000).toStringAsFixed(2)} s';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          'Joint angle · $label',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (reference != null)
          FilterChip(
            label: Text('Compare with rep ${reference["rep"]}'),
            selected: compare,
            onSelected: (v) => setState(() => compare = v),
          ),
        if (other != null) ...[
          Text(
            'Rep ${reference!["rep"]} · ${other[j][1]}° at ${(other[j][0] / 1000).toStringAsFixed(2)} s',
          ),
          Text(
            'Dotted line · nearest sample at ${(fraction * 100).round()}% of each rep. Pauses included.',
          ),
        ] else
          const Text('0–180° · elapsed time →'),
        RepaintBoundary(
          child: CustomPaint(
            size: const Size(double.infinity, 108),
            painter: _AnglePlot(
              points,
              i,
              Theme.of(context).colorScheme.primary,
              other,
              j,
              Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        Slider(
          value: i.toDouble(),
          max: points.length - 1.0,
          divisions: points.length - 1,
          semanticFormatterCallback: (v) =>
              '${points[v.round()][1]} degrees at ${points[v.round()][0]} milliseconds',
          onChanged: (v) => setState(() => index = v.round()),
        ),
      ],
    );
  }
}

class _AnglePlot extends CustomPainter {
  _AnglePlot(this.rows, this.i, this.color, this.other, this.j, this.ink);
  final List? other;
  final int j;
  final Color ink;
  final List rows;
  final int i;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - 12, h = size.height - 12;
    final paint = Paint()..color = color.withValues(alpha: .25);
    for (final f in [0, .5, 1]) {
      canvas.drawLine(Offset(6, 6 + h * f), Offset(w + 6, 6 + h * f), paint);
    }
    Offset point(int k) => Offset(
      6 + w * rows[k][0] / rows.last[0],
      6 + h * (1 - rows[k][1] / 180),
    );
    paint
      ..color = color
      ..strokeWidth = 2;
    for (int k = 1; k < rows.length; k++) {
      canvas.drawLine(point(k - 1), point(k), paint);
    }
    canvas.drawCircle(point(i), 5, paint);
    final ref = other;
    if (ref == null) return;
    Offset at(int k) =>
        Offset(6 + w * ref[k][0] / ref.last[0], 6 + h * (1 - ref[k][1] / 180));
    paint.color = ink;
    for (int k = 1; k < ref.length; k++) {
      final a = at(k - 1), b = at(k);
      final steps = ((b - a).distance / 6).ceil();
      for (int n = 0; n < steps; n++) {
        canvas.drawCircle(Offset.lerp(a, b, n / steps)!, 1.25, paint);
      }
    }
    paint.style = PaintingStyle.stroke;
    canvas.drawCircle(at(j), 7, paint);
  }

  @override
  bool shouldRepaint(_AnglePlot old) =>
      old.other != other ||
      old.ink != ink ||
      old.j != j ||
      old.rows != rows ||
      old.i != i ||
      old.color != color;
}
