import '../vision/device_trial.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../vision/cadence.dart';
import '../vision/motion.dart';

class Trial {
  final cadence = Cadence();
  final device = DeviceTrial();
  int visible = 0;
  final lenses = <String>{};
  void observe({
    required int latency,
    required bool torso,
    required bool front,
    required int rotation,
  }) {
    cadence.add(latency);
    if (latency <= 300 && torso) visible++;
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
        ],
      ),
    );
  }
}
