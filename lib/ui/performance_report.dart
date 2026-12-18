import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/biomechanics.dart';

const _early = Color(0xff65e9c7),
    _late = Color(0xffc0adff),
    _muted = Color(0xffafc1d0);
const _metrics = {
  'speed': (
    'Movement speed',
    '°/s',
    'Joint travel divided by moving time. A smaller arc or a longer moving phase can reduce speed.',
  ),
  'range': (
    'Range of motion',
    '°',
    'Projected angle from start to turning point. A different camera angle can change this value.',
  ),
  'con': (
    'Concentric',
    's',
    'Estimated time in the lifting or pushing phase, excluding still periods.',
  ),
  'ecc': (
    'Eccentric',
    's',
    'Estimated time in the lowering or returning phase, excluding still periods.',
  ),
  'hold': (
    'Still time',
    's',
    'Time spent nearly stationary for at least 0.3 seconds. A planned pause can explain an increase.',
  ),
  'variability': (
    'Speed variability',
    '%',
    'Speed standard deviation divided by mean speed. Higher values mean more variation across cycles.',
  ),
  'rangeCV': (
    'Range variability',
    '%',
    'Range standard deviation divided by mean range. Higher values mean less repeatable excursions.',
  ),
  'flags': (
    'Technique flags',
    '%',
    'Share of scored time with path, alignment, sway, support or side differences. Higher values mean less consistent movement.',
  ),
  'stability': (
    'Stability',
    ' pts',
    'Mean experimental stability score out of 100. Lower values reflect larger or more frequent deviations.',
  ),
  'sway': (
    'Hip angle span',
    '°',
    'Difference between the largest and smallest projected hip angles in a hold window.',
  ),
};
String _fmt(String key, num v) =>
    v.toStringAsFixed(['hold', 'con', 'ecc'].contains(key) ? 2 : 1);

class PerformanceReport extends StatefulWidget {
  const PerformanceReport(this.data, {super.key});
  final Report data;
  @override
  State<PerformanceReport> createState() => _PerformanceReportState();
}

class _PerformanceReportState extends State<PerformanceReport> {
  int side = 0;
  String? metric;
  int? sample;
  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final timed = d['timed'] == true;
    final sides = List<Report>.from(d['sides']);
    final block = sides.isEmpty ? null : sides[side];
    final rows = List<Report>.from(block?['rows'] ?? []);
    final pairs = block?['compare'] as Report? ?? {};
    final key = metric ?? (timed ? 'sway' : 'speed');
    final info = _metrics[key]!;
    final values = [for (final row in rows) row[key] as num?];
    final n = rows.length;
    final enough = n >= 6;
    final selected = sample ?? max(0, n - 1);
    final ceiling = values.whereType<num>().fold<double>(
      .01,
      (a, b) => max(a, b.toDouble()),
    );
    final pair = pairs[key] as List?;
    final delta = pair == null ? null : (pair.last - pair.first) as num;
    const textStyle = TextStyle(
      fontFamily: 'Roboto',
      fontSize: 13.5,
      height: 1.4,
      color: Colors.white,
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xff10212e),
      ),
      child: DefaultTextStyle(
        style: textStyle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'MOVEMENT-BASED FATIGUE INDICATORS',
              style: TextStyle(
                color: _early,
                fontWeight: FontWeight.bold,
                fontSize: 11,
                letterSpacing: 1.15,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              timed ? 'Hold performance' : 'Within-set changes',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            const Text(
              'Movement estimates only. Physiological fatigue cannot be measured from this chart.',
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 12),
            if (block != null) ...[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                children: [
                  if (sides.length == 1)
                    Text(block['side'], style: const TextStyle(color: _early))
                  else
                    for (int i = 0; i < sides.length; i++)
                      ChoiceChip(
                        label: Text(sides[i]['side']),
                        selected: i == side,
                        onSelected: (_) => setState(() {
                          side = i;
                          sample = null;
                          metric = null;
                        }),
                      ),
                  Text(
                    timed
                        ? '${block['seconds'].toStringAsFixed(1)} s tracked hold'
                        : '$n usable cycles · ${d['joint']}',
                  ),
                ],
              ),
              if (timed)
                Text(
                  '$n complete windows of about 2 s',
                  style: const TextStyle(color: _muted),
                ),
            ],
            if (!enough)
              Text(
                'Need six clear ${timed ? "windows" : "cycles"} on one side for separate early and late comparisons.',
              ),
            if (n > 0) ...[
              const Divider(height: 26, color: Colors.white24),
              Text(
                info.$1,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (delta != null)
                Text(
                  '${delta > 0 ? "+" : ""}${_fmt(key, delta)}${info.$2 == "%" ? " percentage points" : info.$2} from early to late',
                  style: const TextStyle(
                    color: _late,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (key != 'variability' && key != 'rangeCV') ...[
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, box) {
                    final width = max(26.0, box.maxWidth / n);
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (int i = 0; i < n; i++)
                            Semantics(
                              button: true,
                              label:
                                  'Sample ${i + 1}, ${values[i] ?? "unavailable"}',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() => sample = i),
                                child: SizedBox(
                                  width: width,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Container(
                                        width: min(25.0, width * .64),
                                        height: values[i] == null
                                            ? 0
                                            : max(2, values[i]! / ceiling * 76),
                                        decoration: BoxDecoration(
                                          color: !enough
                                              ? _muted
                                              : i < 3
                                              ? _early
                                              : i >= n - 3
                                              ? _late
                                              : const Color(0xff577083),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        '${i + 1}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: i == selected
                                              ? Colors.white
                                              : _muted,
                                          fontWeight: i == selected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 5),
                Text(
                  '${timed ? "Window" : "Cycle"} ${selected + 1}   ·   ${values[selected] == null ? "Unavailable" : _fmt(key, values[selected]!) + info.$2}',
                  style: const TextStyle(color: _muted),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                key == 'speed' &&
                        pairs['range'] != null &&
                        delta != null &&
                        delta < 0
                    ? [
                        if (pairs['range'][1] < pairs['range'][0] - 1)
                          'The joint moved through a smaller arc.',
                        if (pairs['con'][1] > pairs['con'][0] + .05)
                          'The lifting phase took longer.',
                        if (pairs['ecc'][1] > pairs['ecc'][0] + .05)
                          'The lowering phase took longer.',
                        'Speed excludes still time.',
                      ].join(' ')
                    : info.$3,
                style: const TextStyle(color: _muted),
              ),
              if (!enough) ...[
                for (final k in rows[selected].keys.where(
                  (k) => k != key && rows[selected][k] != null,
                ))
                  Text(
                    '${_metrics[k]!.$1}   ${_fmt(k, rows[selected][k])}${_metrics[k]!.$2}',
                  ),
              ] else ...[
                const Divider(height: 26, color: Colors.white24),
                const Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Tap to inspect',
                        style: TextStyle(color: _muted),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'First 3',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: _early),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Last 3',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: _late),
                      ),
                    ),
                  ],
                ),
                for (final k
                    in (timed
                        ? ['sway', 'flags', 'stability']
                        : [
                            'speed',
                            'range',
                            'con',
                            'ecc',
                            'hold',
                            'variability',
                            'rangeCV',
                            'flags',
                            'stability',
                          ]))
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: pairs[k] == null
                        ? null
                        : () => setState(() {
                            metric = k;
                            sample = null;
                          }),
                    child: Container(
                      color: k == key ? const Color(0xff203b49) : null,
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Expanded(flex: 2, child: Text(_metrics[k]!.$1)),
                          for (int j = 0; j < 2; j++)
                            Expanded(
                              child: Text(
                                pairs[k] == null
                                    ? '—'
                                    : _fmt(k, pairs[k][j]) + _metrics[k]!.$2,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: j == 0 ? _early : _late,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Medians except variability. A dash means limited tracking coverage.',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ],
            if (d['variation'] != 'Standard')
              Text(
                'Variation · ${d['variation']}. Planned changes may affect this comparison.',
                style: const TextStyle(color: _late),
              ),
          ],
        ),
      ),
    );
  }
}
