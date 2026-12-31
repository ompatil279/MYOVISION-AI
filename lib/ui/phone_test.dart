import '../vision/tracking.dart';
import '../vision/device_trial.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../vision/cadence.dart';
import '../vision/motion.dart';

class Trial {
  final cadence = Cadence();
  final device = DeviceTrial();
  int visible = 0;
  int left = 0, right = 0, both = 0, poorLight = 0;
  int get either => left + right - both;

  final lenses = <String>{};
  String csv(Lift lift, Map report, int? full, int? partial) {
    final timing = cadence.report();
    final fields = <String, Object?>{
      'schema': 'phone-test-v2',
      'exercise': lift.name,
      'camera_inputs': lenses.join(' | '),
      'processed': cadence.samples,
      'visible_on_time': visible,
      'late': cadence.stale,
      'timing_window': timing?['window'],
      'p50_ms': timing?['p50'],
      'p95_ms': timing?['p95'],
      'device_os': device.os,
      'sample_span_s': device.elapsedSeconds,
      'device_samples': device.samples,
      'thermal_samples': device.thermalSamples,
      'peak_thermal': device.peakLabel,
      'battery_drop_pp': device.drop,
      'battery_status': device.batteryStatus,
      'battery_start_pct': device.drop == null ? null : device.first,
      'battery_end_pct': device.drop == null ? null : device.last,
      'left_usable': left,
      'right_usable': right,
      'both_usable': both,
      'poor_light_on_time': poorLight,
      'app_full': lift.timed ? null : report['fullReps'],
      'observer_full': lift.timed ? null : full,
      'app_partial': lift.timed ? null : report['partialReps'],
      'observer_partial': lift.timed ? null : partial,
      'app_hold_s': lift.timed ? report['observedSeconds'] : null,
      'observer_hold_s': lift.timed ? full : null,
    };
    String cell(Object? x) =>
        x == null ? '' : '"${x.toString().replaceAll('"', '""')}"';
    return '${fields.keys.join(",")}\r\n${fields.values.map(cell).join(",")}\r\n';
  }

  void observe({
    required int latency,
    required Tracking points,
    required Lift exercise,
    required bool front,
    required int rotation,
  }) {
    cadence.add(latency);
    if (latency <= 300) {
      if (points.visible) visible++;
      if (points.light < 48 || points.light > 222) {
        poorLight++;
      } else if (points.visible) {
        final a = Features(points, 0).quality(exercise) >= .8;
        final b = Features(points, 1).quality(exercise) >= .8;
        if (a) left++;
        if (b) right++;
        if (a && b) both++;
      }
    }
    lenses.add('${front ? "Front" : "Rear"} · $rotation° input rotation');
  }
}

class TrialReview extends StatefulWidget {
  const TrialReview(this.trial, this.lift, this.report, {super.key});
  final Trial trial;
  final Lift lift;
  final Map report;
  @override
  State<TrialReview> createState() => _Review();
}

class _Review extends State<TrialReview> {
  int? full, partial;
  bool busy = false;
  Future<void> export() async {
    if (busy) return;
    setState(() => busy = true);
    String feedback;
    try {
      final ok = await const MethodChannel('myovision/reports')
          .invokeMethod<bool>(
            'saveCsv',
            widget.trial.csv(widget.lift, widget.report, full, partial),
          );
      feedback = ok == true ? 'Test CSV saved' : 'Export cancelled';
    } on PlatformException {
      feedback = 'Could not save. Try another location.';
    } on MissingPluginException {
      feedback = 'File export needs the Android or iOS app.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(feedback)));
  }

  Widget field(String label, ValueChanged<int?> set) => TextField(
    decoration: InputDecoration(labelText: label),
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(4),
    ],
    onChanged: (value) => setState(() => set(int.tryParse(value))),
  );
  String delta(int measured, int reference) {
    final diff = measured - reference;
    return diff == 0
        ? 'match'
        : diff > 0
        ? 'over by $diff'
        : 'under by ${-diff}';
  }

  @override
  Widget build(BuildContext context) {
    final trial = widget.trial, report = widget.report;
    final count = trial.cadence.samples;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.lift.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const Text('Selected exercise · practice only'),
          for (final lens in trial.lenses) Text(lens),
          if (trial.lenses.length > 1)
            const Text('Mixed camera setup. Repeat with a fixed view.'),
          if (count == 0)
            const Text('No active inference results')
          else ...[
            Text(
              'Torso visible in ${trial.visible}/$count processed frames within 300 ms · ${trial.cadence.stale} late',
            ),
            Text(
              'Exercise landmarks · ${trial.either}/$count usable',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            LinearProgressIndicator(value: trial.either / count),
            Text(
              'Left ${trial.left} · Right ${trial.right} · Both ${trial.both}',
            ),
            Text('Poor light · ${trial.poorLight} on-time frames'),
            const Text(
              'Usable requires a measurable exercise angle on at least one side, required landmark scores ≥0.80, adequate light and processing within 300 ms.',
            ),
            if (trial.cadence.report() case final Map timing)
              Text(timingText(timing)),
            const Text(
              'Visibility measures tracking coverage. It cannot verify joint position.',
            ),
          ],
          Text(trial.device.summary),
          const Divider(height: 32),
          if (widget.lift.timed) ...[
            field('Observed hold in whole seconds', (v) => full = v),
            if (full != null)
              Text(
                'Hold · ${delta(report["observedSeconds"], full!)} (seconds)',
              ),
          ] else ...[
            const Text(
              'Compare with an independent count. Enter zero if none were observed.',
            ),
            field('Observed full reps', (v) => full = v),
            field('Observed partial reps', (v) => partial = v),
            if (full != null && partial != null) ...[
              Text('Full · ${delta(report["fullReps"], full!)}'),
              Text('Partial · ${delta(report["partialReps"], partial!)}'),
              const Text(
                'Equal totals can hide missed and extra reps. Review the timeline for individual attempts.',
              ),
            ],
          ],
          const SizedBox(height: 16),
          const Text(
            'Optional readable CSV includes this test and any counts you enter. No images, poses or profile details.',
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : export,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Export phone test'),
          ),
        ],
      ),
    );
  }
}
