import 'package:material_ui/material_ui.dart';

import '../vision/kinematics.dart';
import '../vision/motion.dart';
import '../data/journal.dart';
import '../data/motion_archive.dart';
import 'design.dart';
import 'lab.dart';

typedef Segment = ({int start, int end, int index});
List<Segment> segments(Map r) {
  final events = r['events'];
  if (events is! List) return [];
  return [
    for (int i = 0; i < events.length; i++)
      if (events[i] case {'start': int a, 'end': int b} when a >= 0 && b > a)
        (start: a, end: b, index: i + 1),
  ];
}

class Investigator extends StatefulWidget {
  const Investigator(
    this.report, {
    super.key,
    this.reference,
    this.lift,
    this.journal,
  });
  final Map report;
  final Map? reference;
  final Lift? lift;
  final Journal? journal;
  @override
  State<Investigator> createState() => _InvestigatorState();
}

class _InvestigatorState extends State<Investigator> {
  late final signal = Signal(widget.report), other = Signal(widget.reference);
  late final segmentsA = segments(widget.report),
      segmentsB = segments(widget.reference ?? {});
  late final spans = <Segment, Segment>{};
  late Segment section;
  late int t;
  AxisJoint chosen = AxisJoint.knee;
  Map? selection;
  @override
  void initState() {
    super.initState();
    final lift = widget.lift;
    chosen =
        AxisJoint.values
            .where((a) => a.name == lift?.metric.name)
            .firstOrNull ??
        chosen;
    if (widget.reference != null && lift != null) {
      final right = profilesFor(lift, DateTime(2000), widget.reference);
      for (final p in profilesFor(lift, DateTime(2000), widget.report)) {
        final b = right.where((v) => v.key == p.key).firstOrNull;
        if (b == null) continue;
        for (int i = 0; i < p.reps.length && i < b.reps.length; i++) {
          final first = segmentsA
              .where((s) => s.index == p.reps[i].attempt)
              .firstOrNull;
          final second = segmentsB
              .where((s) => s.index == b.reps[i].attempt)
              .firstOrNull;
          if (first != null && second != null) spans[first] = second;
        }
      }
    }
    section =
        spans.keys.firstOrNull ??
        segmentsA.firstOrNull ??
        (
          start: 0,
          end: signal.frames.lastOrNull?.ms.clamp(1, 2147483647) ?? 1,
          index: 0,
        );
    t = section.start;
  }

  void jump(Map cue) {
    setState(() {
      t = cue['ms'];
      selection = cue;
      section =
          segmentsA.where((s) => s.start <= t && s.end >= t).firstOrNull ??
          (start: 0, end: t + 1, index: 0);
      final ids = cue['ids'] as List;
      chosen =
          AxisJoint.values
              .where(
                (a) => ids.contains(a.center) || ids.contains(a.center + 1),
              )
              .firstOrNull ??
          chosen;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Segment? cached;
  List<ObservationFrame> rows = const [], ref = const [];
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  String angle(int? n) => n == null ? '—' : '$n°';
  @override
  Widget build(BuildContext context) {
    final a = section;
    final b = spans[a];
    if (a != cached) {
      rows = signal.window(a.start, a.end);
      ref = b == null ? const [] : other.window(b.start, b.end);
      cached = a;
    }
    final pos = (t - a.start) / (a.end - a.start);
    final near = signal.near(t);
    final f = near != null && near.ms >= a.start && near.ms <= a.end
        ? near
        : null;
    final pairedTime = b == null
        ? null
        : b.start + ((b.end - b.start) * pos).round();
    final match = pairedTime == null ? null : other.near(pairedTime);
    final previous =
        b != null && match != null && match.ms >= b.start && match.ms <= b.end
        ? match
        : null;
    final compare = b != null && ref.isNotEmpty;
    Widget pane(
      String label,
      ObservationFrame? sample,
      List<ObservationFrame> trace,
      Color ink,
    ) {
      return Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
            AspectRatio(
              aspectRatio: .8,
              child: sample == null
                  ? const Center(
                      child: Text(
                        'Tracking gap',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  : RepaintBoundary(
                      child: CustomPaint(
                        painter: _Bones(
                          sample,
                          {chosen.center, chosen.center + 1},
                          trace,
                          chosen,
                        ),
                      ),
                    ),
            ),
            Text(
              '${sample?.phase ?? "—"} · ${sample == null ? "—" : (sample.ms / 1000).toStringAsFixed(2)} s',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            Text(
              '${angle(sample?.angle(chosen, 0))}  /  ${angle(sample?.angle(chosen, 1))}',
              style: TextStyle(fontWeight: FontWeight.w700, color: ink),
            ),
          ],
        ),
      );
    }

    final focus =
        selection ??
        signal.cues.where((c) => (c['ms'] - t).abs() <= 100).firstOrNull;
    final markers = <int>{
      chosen.center,
      chosen.center + 1,
      if (focus != null) ...(focus['ids'] as List).whereType<int>(),
    };
    final k = peakTime(rows, chosen, 0), h = peakTime(rows, chosen, 1);
    final counts = <String, int>{};
    for (final c in signal.cues) {
      counts.update(c['title'], (n) => n + 1, ifAbsent: () => 1);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Form Investigator')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              children: [
                if (segmentsA.isNotEmpty)
                  SizedBox(
                    height: 54,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final item in segmentsA)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: a == item,
                              label: Text('Attempt ${item.index}'),
                              onSelected: (_) => setState(() {
                                section = item;
                                t = item.start;
                                selection = null;
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (widget.reference != null && !compare)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No compatible pose samples for this attempt. Showing the selected set alone.',
                    ),
                  ),
                if (signal.frames.isNotEmpty) ...[
                  TrainingSurface(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${(t / 1000).toStringAsFixed(2)} s  /  ${f?.phase ?? "Tracking gap"}',
                          style: const TextStyle(
                            color: aqua,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (compare) ...[
                          Text(
                            '${chosen.title} · left / right',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              pane('Selected', f, rows, aqua),
                              const SizedBox(width: 12),
                              pane('Previous', previous, ref, lilac),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Aligned by elapsed percentage. Movement phases can differ.',
                            style: TextStyle(color: Colors.white70),
                          ),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final j in AxisJoint.values)
                                ChoiceChip(
                                  label: Text(j.title),
                                  selected: j == chosen,
                                  onSelected: (_) => setState(() => chosen = j),
                                ),
                            ],
                          ),
                        ] else
                          Row(
                            children: [
                              Expanded(
                                child: AspectRatio(
                                  aspectRatio: .8,
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      painter: _Bones(f, markers, rows, chosen),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Left    /    Right',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                    for (final j in AxisJoint.values)
                                      InkWell(
                                        onTap: () => setState(() => chosen = j),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 5,
                                          ),
                                          child: Text(
                                            '${j.title}\n${angle(f?.angle(j, 0))}  /  ${angle(f?.angle(j, 1))}',
                                            style: TextStyle(
                                              color: j == chosen
                                                  ? aqua
                                                  : Colors.white,
                                              fontWeight: j == chosen
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        if (k != null && h != null)
                          Text(
                            'Peak change · left ${k - a.start} ms · right ${h - a.start} ms',
                            style: const TextStyle(color: Colors.white),
                          ),
                        if (focus != null)
                          Text(
                            focus['tip'],
                            style: const TextStyle(color: lilac),
                          ),
                        const Divider(color: Colors.white24),
                        Text(
                          'Mint · left    Indigo · right${ref.isEmpty ? "" : "\nThin lines · matched attempt ${b!.index}"}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        for (final j in {
                          chosen,
                          AxisJoint.hip,
                          AxisJoint.elbow,
                          AxisJoint.knee,
                          AxisJoint.torso,
                        }) ...[
                          Text(
                            j.title,
                            style: TextStyle(
                              color: j == chosen ? aqua : Colors.white70,
                            ),
                          ),
                          LayoutBuilder(
                            builder: (_, box) {
                              void seek(double x) => setState(() {
                                chosen = j;
                                selection = null;
                                t =
                                    a.start +
                                    ((a.end - a.start) *
                                            (x / box.maxWidth).clamp(0, 1))
                                        .round();
                              });
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (d) => seek(d.localPosition.dx),
                                onHorizontalDragUpdate: (d) =>
                                    seek(d.localPosition.dx),
                                child: SizedBox(
                                  height: 54,
                                  child: CustomPaint(
                                    painter: _Lines(rows, ref, a, b, pos, j),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        Slider(
                          value: pos.clamp(0.0, 1.0),
                          activeColor: aqua,
                          onChanged: (v) => setState(() {
                            t = a.start + ((a.end - a.start) * v).round();
                            selection = null;
                          }),
                        ),
                        const Text(
                          'Projected angles · 0–180° · scrub by elapsed time. Trails show observed paths. Missing readings are omitted.',
                          style: TextStyle(color: Colors.white70),
                        ),
                        if (signal.limited)
                          const Text(
                            'Recording cap reached.',
                            style: TextStyle(color: lilac),
                          ),
                      ],
                    ),
                    featured: true,
                  ),
                ] else
                  const Text(
                    'No saved pose samples. Enable Save 3D replay before starting a set to inspect the joint timeline.',
                  ),
                Text(
                  'Coach observations',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (signal.cues.isEmpty)
                  const Text('No timed coaching observations were recorded.'),
                for (final c in signal.cues)
                  Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          onTap: () => jump(c),
                          title: Text(
                            '${c["title"]} · ${(c["ms"] / 1000).toStringAsFixed(2)} s',
                          ),
                          subtitle: Text(
                            '${c["evidence"]}\n${region(c)} · ${c["reliable"] == true ? "Tracking accepted" : "Tracking uncertain"} · ${counts[c["title"]]} prompts\n${c["tip"]}',
                          ),
                          trailing: const Icon(Icons.my_location),
                        ),
                        if (widget.journal != null && widget.lift != null)
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => Lab(
                                  widget.journal!,
                                  initial: widget.lift,
                                  tip: c['tip'],
                                ),
                              ),
                            ),
                            child: Text(
                              'Practise ${widget.lift!.title} in Movement Lab',
                            ),
                          ),
                      ],
                    ),
                  ),
                const Text(
                  'Prompt counts reflect issued coaching cues. They are not a diagnosis or a count of every deviation.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String region(Map c) {
    final names = <String>{};
    for (final id in (c['ids'] as List).whereType<int>()) {
      final n = switch (id) {
        11 || 12 => 'Shoulder',
        13 || 14 => 'Elbow',
        15 || 16 => 'Wrist',
        23 || 24 => 'Hip',
        25 || 26 => 'Knee',
        _ => 'Ankle',
      };
      names.add(n);
    }
    return names.isEmpty ? 'Movement' : names.join(' + ');
  }
}

class _Lines extends CustomPainter {
  _Lines(this.rows, this.ref, this.a, this.b, this.pos, this.axis);
  final List<ObservationFrame> rows, ref;
  final Segment a;
  final Segment? b;
  final double pos;
  final AxisJoint axis;
  @override
  void paint(Canvas c, Size s) {
    final pen = Paint()..color = Colors.white24;
    c.drawLine(Offset(0, s.height / 2), Offset(s.width, s.height / 2), pen);
    c.drawLine(
      Offset(pos * s.width, 0),
      Offset(pos * s.width, s.height),
      pen..color = Colors.white,
    );
    void plot(List<ObservationFrame> list, Segment span, bool thin) {
      for (int side = 0; side < 2; side++) {
        Offset? prev;
        int last = 0;
        final color = side == 0 ? aqua : lilac;
        pen
          ..strokeWidth = thin ? 1 : 2.6
          ..color = thin ? color.withAlpha(160) : color;
        for (final frame in list) {
          final v = frame.angle(axis, side);
          if (v == null) {
            prev = null;
            continue;
          }
          final p = Offset(
            (frame.ms - span.start) / (span.end - span.start) * s.width,
            (1 - v / 180) * s.height,
          );
          if (prev != null && frame.ms - last <= 300) c.drawLine(prev, p, pen);
          prev = p;
          last = frame.ms;
        }
      }
    }

    if (b != null) plot(ref, b!, true);
    plot(rows, a, false);
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.rows != rows ||
      old.ref != ref ||
      old.a != a ||
      old.b != b ||
      old.pos != pos ||
      old.axis != axis;
}

class _Bones extends CustomPainter {
  _Bones(this.frame, this.ids, this.rows, this.axis);
  final ObservationFrame? frame;
  final Set<int> ids;
  final List<ObservationFrame> rows;
  final AxisJoint axis;
  @override
  void paint(Canvas c, Size s) {
    final f = frame;
    if (f == null) return;
    final scale = s.shortestSide / 1000;
    Offset? at(ObservationFrame p, int id) {
      final v = p.point(id);
      return v == null
          ? null
          : Offset(v.x * scale, (s.height - s.shortestSide) / 2 + v.y * scale);
    }

    final pen = Paint()..strokeCap = StrokeCap.round;
    for (final side in [0, 1]) {
      Offset? prev;
      int last = 0;
      for (final r in rows) {
        if (r.ms > f.ms) break;
        final v = at(r, axis.center + side);
        if (v != null && prev != null && r.ms - last <= 300) {
          c.drawLine(
            prev,
            v,
            pen
              ..color = (side == 0 ? aqua : lilac).withAlpha(140)
              ..strokeWidth = 2,
          );
        }
        prev = v;
        last = r.ms;
      }
    }
    for (final (i, j) in [
      (11, 12),
      (23, 24),
      (11, 23),
      (12, 24),
      (11, 13),
      (13, 15),
      (12, 14),
      (14, 16),
      (23, 25),
      (25, 27),
      (24, 26),
      (26, 28),
      (27, 31),
      (28, 32),
    ]) {
      final p = at(f, i), q = at(f, j);
      if (p != null && q != null) {
        c.drawLine(
          p,
          q,
          pen
            ..color = Colors.white60
            ..strokeWidth = 3,
        );
      }
    }
    for (final id in poseIds) {
      final p = at(f, id);
      if (p != null) {
        c.drawCircle(
          p,
          ids.contains(id) ? 6 : 3,
          pen
            ..color = ids.contains(id)
                ? (id.isOdd ? aqua : lilac)
                : Colors.white,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Bones old) =>
      old.frame != frame ||
      old.rows != rows ||
      old.axis != axis ||
      old.ids.length != ids.length ||
      !old.ids.containsAll(ids);
}
