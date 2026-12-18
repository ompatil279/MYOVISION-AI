import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/analytics.dart';
import '../data/journal.dart';
import '../vision/loading.dart';
import '../vision/motion.dart';
import 'body.dart';
import 'atlas.dart' show palette, band;

const _ink = Color(0xff08141e),
    _panel = Color(0xff112534),
    _dim = Color(0xffaec2d2),
    _line = Color(0xff294150);
const _sub = TextStyle(color: _dim, fontSize: 12, height: 1.45);
const _titles = ['Workout', 'Exercise', 'Set', 'Rep', 'Cycle'];
const _channel = MethodChannel('myovision/reports');

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage(this.journal, {super.key});
  final Journal journal;
  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  late final data = readAnalytics(widget.journal);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<SetSummary>>(
    future: data,
    builder: (context, s) {
      if (!s.hasData) {
        return Scaffold(
          appBar: AppBar(title: const Text('Workout analytics')),
          body: Center(
            child: s.hasError
                ? const Text('Could not read workout history.')
                : const CircularProgressIndicator(),
          ),
        );
      }
      return Dashboard(s.requireData, DateTime.now());
    },
  );
}

Widget _card(List<Widget> content) => Container(
  padding: const EdgeInsets.all(17),
  margin: const EdgeInsets.only(bottom: 14),
  decoration: BoxDecoration(
    color: _panel,
    borderRadius: BorderRadius.circular(22),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: content,
  ),
);
Widget _title(String label) => Text(
  label,
  style: const TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -.4,
  ),
);
Widget _choice(String label, bool selected, VoidCallback onTap) => Padding(
  padding: const EdgeInsets.only(right: 6),
  child: ChoiceChip(
    label: Text(label),
    showCheckmark: false,
    selected: selected,
    onSelected: (_) => onTap(),
    selectedColor: mint,
    backgroundColor: _panel,
    side: BorderSide(color: selected ? mint : _line),
    labelStyle: TextStyle(
      fontSize: 12,
      color: selected ? _ink : Colors.white,
      fontWeight: FontWeight.w600,
    ),
  ),
);
Widget _strip(List<Widget> children) => SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(children: children),
);
const _space = SizedBox(height: 12);

class Dashboard extends StatefulWidget {
  const Dashboard(this.history, this.now, {super.key});
  final List<SetSummary> history;
  final DateTime now;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int days = 0;
  Lift? exercise;
  String metric = 'reps';
  bool bars = false, busy = false;
  int? focus;
  void reset() {
    focus = null;
  }

  Future<void> export(List<SetSummary> sets) async {
    setState(() => busy = true);
    String message;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'saveCsv',
        analyticsCsv(sets),
      );
      message = ok == true ? 'CSV saved' : 'Export cancelled';
    } on PlatformException {
      message = 'Could not save CSV. Choose another location.';
    } on MissingPluginException {
      message = 'File export needs the Android or iOS app.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now;
    final start = DateTime(now.year, now.month, now.day - days + 1);
    final sets = widget.history
        .where(
          (e) =>
              (exercise == null || e.lift == exercise) &&
              (days == 0 || !e.time.isBefore(start)),
        )
        .toList();
    final stats = aggregate('Total', sets).values;
    final active = activity(sets, now, days == 0 ? 28 : days);
    final current = focus ?? 0;
    final selected = sets.isEmpty ? null : sets[current];
    return Theme(
      data: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: mint,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: _ink,
      ),
      child: Scaffold(
        backgroundColor: _ink,
        appBar: AppBar(
          backgroundColor: _ink,
          foregroundColor: Colors.white,
          title: const Text(
            'Analytics',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            TextButton.icon(
              onPressed: busy || sets.isEmpty ? null : () => export(sets),
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('CSV'),
              style: TextButton.styleFrom(foregroundColor: mint),
            ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: exercise?.index ?? -1,
                            items: [
                              const DropdownMenuItem(
                                value: -1,
                                child: Text('All exercises'),
                              ),
                              for (final l in Lift.values)
                                DropdownMenuItem(
                                  value: l.index,
                                  child: Text(
                                    l.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() {
                              exercise = v == -1 ? null : Lift.values[v!];
                              reset();
                            }),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: days,
                          items: [
                            for (final n in [7, 28, 90, 0])
                              DropdownMenuItem(
                                value: n,
                                child: Text(n == 0 ? 'All time' : '$n days'),
                              ),
                          ],
                          onChanged: (n) => setState(() {
                            days = n!;
                            reset();
                          }),
                        ),
                      ),
                    ],
                  ),
                  if (selected == null)
                    _card([
                      _title('No sets in this view'),
                      _space,
                      const Text(
                        'Save a workout or change the filters to see trends.',
                        style: _sub,
                      ),
                    ])
                  else ...[
                    _card([
                      Row(
                        children: [
                          for (final k in ['reps', 'sets', 'duration'])
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    child: Text(
                                      displayValue(k, stats[k]),
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1,
                                        color: mint,
                                      ),
                                    ),
                                  ),
                                  Text(measures[k]!.$1, style: _sub),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const Divider(color: _line, height: 28),
                      Text(
                        '${active.where((v) => v).length} active days in the last ${active.length}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      _space,
                      for (int i = 0; i < active.length; i += 30)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              for (final v in active.skip(i).take(30))
                                Expanded(
                                  child: Container(
                                    height: 11,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: v ? mint : _line,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ]),
                    _card([
                      Row(
                        children: [
                          Expanded(child: _title('Set history')),
                          IconButton(
                            tooltip: 'Line chart',
                            onPressed: () => setState(() => bars = false),
                            icon: Icon(
                              Icons.show_chart,
                              color: bars ? _dim : mint,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Bar chart',
                            onPressed: () => setState(() => bars = true),
                            icon: Icon(
                              Icons.bar_chart,
                              color: bars ? mint : _dim,
                            ),
                          ),
                        ],
                      ),
                      _strip([
                        for (final k in measures.keys.where((k) => k != 'sets'))
                          _choice(
                            measures[k]!.$1,
                            k == metric,
                            () => setState(() => metric = k),
                          ),
                      ]),
                      _space,
                      Text(
                        '${displayValue(metric, selected.values[metric])}   ·   ${selected.label}',
                        style: const TextStyle(
                          color: mint,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      _space,
                      HistoryGraph(
                        [for (final s in sets.reversed) s.values[metric]],
                        sets.length - 1 - current,
                        bars,
                        (i) => setState(() => focus = sets.length - 1 - i),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            stamp(sets.last.time).substring(0, 10),
                            style: _sub,
                          ),
                          Text(
                            stamp(sets.first.time).substring(0, 10),
                            style: _sub,
                          ),
                        ],
                      ),
                      const Divider(height: 26, color: _line),
                      _title('Selected set'),
                      _space,
                      LayoutBuilder(
                        builder: (context, c) => Wrap(
                          runSpacing: 13,
                          children: [
                            for (final k in [
                              'range',
                              'speed',
                              'form',
                              'stability',
                              'symmetry',
                              'gap',
                              'tempo',
                              'demand',
                              'loaded',
                              'duration',
                            ])
                              SizedBox(
                                width: c.maxWidth / (c.maxWidth > 470 ? 4 : 2),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayValue(k, selected.values[k]),
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(measures[k]!.$1, style: _sub),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      _space,
                      const Text(
                        'Form is the average percentage of scored movement time without technique flags. L/R gap is the largest visible angle difference for paired movements. Symmetry scales this gap from 100% at 0° to 0% at 180°.',
                        style: _sub,
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Scores and demand are experimental estimates out of 100. A dash means unavailable.',
                        style: _sub,
                      ),
                    ]),
                    Timeline(selected, key: ValueKey(selected.id)),
                    ComparePanel(sets, key: ValueKey((days, exercise))),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HistoryGraph extends StatelessWidget {
  const HistoryGraph(
    this.values,
    this.focus,
    this.bars,
    this.onSelect, {
    super.key,
  });
  final List<double?> values;
  final int focus;
  final bool bars;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    if (values.every((v) => v == null)) {
      return const Text('No measurements for this metric.', style: _sub);
    }
    final top = values.whereType<double>().reduce(max);
    return LayoutBuilder(
      builder: (context, c) {
        void select(double x) => onSelect(
          (x / c.maxWidth * values.length).floor().clamp(0, values.length - 1),
        );
        return Semantics(
          label: 'Set history, oldest to newest',
          onIncrease: focus + 1 < values.length
              ? () => onSelect(focus + 1)
              : null,
          onDecrease: focus > 0 ? () => onSelect(focus - 1) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => select(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => select(d.localPosition.dx),
            child: SizedBox(
              height: 140,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _Plot(values, focus, bars, max(1, top))),
                  Align(
                    alignment: Alignment.topLeft,
                    child: Text(top.toStringAsFixed(1), style: _sub),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Plot extends CustomPainter {
  _Plot(this.values, this.focus, this.bars, this.top);
  final List<double?> values;
  final int focus;
  final bool bars;
  final double top;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width / values.length, h = size.height - 6;
    final pen = Paint()
      ..color = _line
      ..strokeWidth = 1;
    for (int i = 0; i < 4; i++) {
      final y = h - (h - 23) * i / 3;
      c.drawLine(Offset(0, y), Offset(size.width, y), pen);
    }
    final x = (focus + .5) * w;
    c.drawLine(Offset(x, 16), Offset(x, h), pen..color = Colors.white30);
    final path = Path();
    int first = -1;
    void finish(int i) {
      if (first < 0) return;
      c.drawPath(
        path,
        pen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = mint,
      );
      path
        ..lineTo((i + .5) * w, h)
        ..lineTo((first + .5) * w, h)
        ..close();
      c.drawPath(
        path,
        pen
          ..style = PaintingStyle.fill
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x5558eed0), Color(0x0058eed0)],
          ).createShader(Offset.zero & size),
      );
      pen.shader = null;
      path.reset();
      first = -1;
    }

    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) {
        finish(i - 1);
        continue;
      }
      final point = Offset((i + .5) * w, h - v / top * (h - 23));
      if (bars) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              point.dx - min(16, w * .33),
              min(point.dy, h - 2),
              point.dx + min(16, w * .33),
              h,
            ),
            const Radius.circular(5),
          ),
          pen..color = i == focus ? violet : mint,
        );
      } else {
        if (first < 0) {
          first = i;
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
        c.drawCircle(point, 3, pen..color = mint);
      }
    }
    finish(values.length - 1);
    final v = values[focus];
    if (v != null && !bars) {
      final pt = Offset(x, h - v / top * (h - 23));
      c.drawCircle(pt, 7, pen..color = violet);
      c.drawCircle(pt, 3, pen..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Plot old) => true;
}

class Timeline extends StatefulWidget {
  const Timeline(this.set, {super.key});
  final SetSummary set;
  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  int? index;
  @override
  Widget build(BuildContext context) {
    final set = widget.set;
    final clips = set.repetitions;
    final item = index == null ? set : clips[index!];
    final ranked = item.muscles.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return _card([
      _title('Repetition timeline'),
      _space,
      if (clips.isEmpty)
        const Text('No retained rep clips for this set.', style: _sub)
      else ...[
        _strip([
          _choice(
            'Set mean',
            index == null,
            () => setState(() => index = null),
          ),
          for (int i = 0; i < clips.length; i++)
            _choice(
              clips[i].label,
              index == i,
              () => setState(() => index = i),
            ),
        ]),
        _space,
        Text(
          '${displayValue('duration', item.values['duration'])} ${index == null
              ? "active"
              : item.values["range"] == null
              ? "sampled"
              : "per rep"}   ·   ${displayValue('loaded', item.values['loaded'])} estimated under load',
          style: _sub,
        ),
        if (index != null && item.values['range'] != null)
          Text(
            "Range ${displayValue('range', item.values['range'])}   ·   Speed ${displayValue('speed', item.values['speed'])}",
            style: _sub,
          ),
      ],
      if (ranked.isEmpty)
        const Text(
          'No muscle estimates available. Check load settings and visibility.',
          style: _sub,
        )
      else ...[
        const Divider(color: _line, height: 28),
        _title('Muscle demand'),
        _space,
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 462,
            child: Body(
              set.lift,
              guide: false,
              frame: HeatFrame(0, List<int?>.filled(36, null), {
                for (final e in ranked) e.key: [e.value.round()],
              }),
            ),
          ),
        ),
        _space,
        for (final e in ranked)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(flex: 3, child: Text(e.key, style: _sub)),
                Expanded(
                  flex: 2,
                  child: LinearProgressIndicator(
                    value: (e.value / 100).clamp(0, 1),
                    color: Color(palette[band(e.value.round())]),
                    backgroundColor: _line,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                SizedBox(
                  width: 38,
                  child: Text('${e.value.round()}', textAlign: TextAlign.right),
                ),
              ],
            ),
          ),
        _space,
        const Text(
          'Estimated demand by muscle in a neutral pose. Red means very high demand, not injury. Clip means use available samples.',
          style: _sub,
        ),
      ],
    ]);
  }
}

class ComparePanel extends StatefulWidget {
  const ComparePanel(this.sets, {super.key});
  final List<SetSummary> sets;
  @override
  State<ComparePanel> createState() => _ComparePanelState();
}

class _ComparePanelState extends State<ComparePanel> {
  CompareBy mode = CompareBy.workout;
  int a = 0, b = 1;
  int axis = 0;
  @override
  Widget build(BuildContext context) {
    final options = comparisons(widget.sets, mode);
    Widget picker(int id, Color color, ValueChanged<int> select) => Row(
      children: [
        Icon(Icons.circle, size: 11, color: color),
        const SizedBox(width: 9),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              isExpanded: true,
              value: id,
              items: [
                for (int i = 0; i < options.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      options[i].label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
              ],
              onChanged: (v) => select(v!),
            ),
          ),
        ),
      ],
    );
    final items = options.length < 2
        ? <SummaryItem>[]
        : [options[a], options[b]];
    final points = [
      for (final item in items) [for (final k in _axes.keys) item.values[k]],
    ];
    return _card([
      _title('Compare performance'),
      _space,
      Wrap(
        children: [
          for (final m in CompareBy.values)
            _choice(
              _titles[m.index],
              m == mode,
              () => setState(() {
                mode = m;
                a = 0;
                b = 1;
                axis = 0;
              }),
            ),
        ],
      ),
      if (items.isEmpty) ...[
        _space,
        Text(
          'Select a wider range or save two ${_titles[mode.index].toLowerCase()} records to compare.',
          style: _sub,
        ),
      ] else ...[
        picker(
          a,
          mint,
          (v) => setState(() {
            if (b == v) b = a;
            a = v;
          }),
        ),
        picker(
          b,
          violet,
          (v) => setState(() {
            if (a == v) a = b;
            b = v;
          }),
        ),
        if (mode == CompareBy.cycle)
          const Text(
            'Side-specific movement cycles can include partial reps and hold windows.',
            style: _sub,
          ),
        if (mode == CompareBy.rep)
          const Text(
            'Rep speed uses twice the angular range divided by total rep time, including pauses. Older clips show sampled duration. Choose Cycle for phase timing.',
            style: _sub,
          ),
        if (points.any((r) => r.whereType<double>().length >= 3)) ...[
          SizedBox(
            height: 235,
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  final v =
                      d.localPosition -
                      Offset(box.maxWidth / 2, box.maxHeight / 2);
                  setState(
                    () => axis =
                        ((atan2(v.dy, v.dx) + pi / 2) * 5 / (2 * pi)).round() %
                        5,
                  );
                },
                child: CustomPaint(painter: _Radar(points, axis)),
              ),
            ),
          ),
          Text(
            '${_axes.values.elementAt(axis)}   ·   ${[for (final item in items) displayValue(_axes.keys.elementAt(axis), item.values[_axes.keys.elementAt(axis)])].join("   /   ")}',
            textAlign: TextAlign.center,
          ),
          _space,
          const Text(
            'Tap an axis. Each scale runs from 0 to 100. A larger load indicates more estimated demand. Missing axes stay blank.',
            style: _sub,
          ),
        ],
        const Divider(height: 26, color: _line),
        for (final k in measures.keys.where(
          (k) => items.any((e) => e.values[k] != null),
        ))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(flex: 2, child: Text(measures[k]!.$1, style: _sub)),
                for (int i = 0; i < 2; i++)
                  Expanded(
                    child: Text(
                      displayValue(k, items[i].values[k]),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: i == 0 ? mint : violet,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        for (final k in items.expand((i) => i.muscles.keys).toSet())
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(flex: 2, child: Text(k, style: _sub)),
                for (int i = 0; i < 2; i++)
                  Expanded(
                    child: Text(
                      items[i].muscles[k]?.toStringAsFixed(1) ?? '—',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: i == 0 ? mint : violet),
                    ),
                  ),
              ],
            ),
          ),
        _space,
        const Text(
          'Totals for counts and time under load or duration. Other values average available measurements. Compare like movements and camera views.',
          style: _sub,
        ),
      ],
    ]);
  }
}

const _axes = {
  'form': 'Form',
  'stability': 'Stability',
  'tempo': 'Tempo',
  'demand': 'Load',
  'symmetry': 'Symmetry',
};

class _Radar extends CustomPainter {
  _Radar(this.data, this.axis);
  final List<List<double?>> data;
  final int axis;
  @override
  void paint(Canvas c, Size size) {
    final center = size.center(Offset.zero);
    final r = min(84.0, size.width * .31);
    Offset pos(int i, double n) =>
        center + Offset.fromDirection(2 * pi * i / 5 - pi / 2, n);
    final pen = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (int j = 1; j <= 4; j++) {
      c.drawPath(
        Path()
          ..addPolygon([for (int i = 0; i < 5; i++) pos(i, r * j / 4)], true),
        pen,
      );
    }
    for (int i = 0; i < 5; i++) {
      c.drawLine(center, pos(i, r), pen);
      final label = TextPainter(
        text: TextSpan(
          text: _axes.values.elementAt(i),
          style: TextStyle(
            fontSize: 12,
            fontFamily: 'Roboto',
            color: axis == i ? Colors.white : _dim,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final p = pos(i, r + 20);
      label.paint(
        c,
        Offset(
          (p.dx - label.width / 2).clamp(
            0.0,
            max(0.0, size.width - label.width),
          ),
          p.dy - 8,
        ),
      );
    }
    for (int j = 0; j < data.length; j++) {
      final color = j == 0 ? mint : violet;
      final pts = [
        for (int i = 0; i < 5; i++)
          data[j][i] == null
              ? null
              : pos(i, r * data[j][i]!.clamp(0, 100) / 100),
      ];
      if (!pts.contains(null)) {
        c.drawPath(
          Path()..addPolygon(pts.cast<Offset>(), true),
          Paint()..color = color.withAlpha(36),
        );
      }
      for (int i = 0; i < 5; i++) {
        final pt = pts[i], next = pts[(i + 1) % 5];
        if (pt == null) continue;
        if (next != null) {
          c.drawLine(
            pt,
            next,
            pen
              ..color = color
              ..strokeWidth = 2,
          );
        }
        c.drawCircle(pt, axis == i ? 5 : 3, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_Radar old) => true;
}
