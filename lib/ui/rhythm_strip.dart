import 'package:material_ui/material_ui.dart';

import '../vision/rhythm.dart';
import 'design.dart';

extension BeatLook on Beat {
  Color get ink => switch (this) {
    Beat.steady => aqua,
    Beat.quick => const Color(0xffffb26a),
    Beat.slow => lilac,
    Beat.unknown => const Color(0xffb1c0cd),
    Beat.partial => const Color(0xffff91a1),
    Beat.measured => const Color(0xff8ed4ff),
  };
  String get title => switch (this) {
    Beat.steady => 'On target',
    Beat.quick => 'Too quick',
    Beat.slow => 'Over time',
    Beat.unknown => 'Unassessed',
    Beat.partial => 'Partial',
    Beat.measured => 'Full rep',
  };
  IconData get icon => switch (this) {
    Beat.steady => Icons.check_rounded,
    Beat.quick => Icons.fast_forward_rounded,
    Beat.slow => Icons.hourglass_bottom_rounded,
    Beat.unknown => Icons.question_mark_rounded,
    Beat.partial => Icons.remove_rounded,
    Beat.measured => Icons.done_rounded,
  };
}

/// Only the last eight attempts are read, even during long sets.
class RhythmStrip extends StatelessWidget {
  const RhythmStrip(this.events, this.target, this.lowering, {super.key});
  final List<Map> events;
  final int target, lowering;
  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const SizedBox.shrink();
    final rows = events
        .skip((events.length - 8).clamp(0, events.length))
        .toList();
    final beats = rows.map((e) => classifyBeat(e, target, lowering)).toList();
    final last = beats.last;
    final measured = last != Beat.partial && last != Beat.unknown;
    final label = measured
        ? '${last.title} · ${(rows.last["ms"] / 1000).toStringAsFixed(1)}s'
        : last.title;
    return Semantics(
      label:
          'Latest attempt, $label. Recent attempts, ${beats.map((b) => b.title).join(", ")}',
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xf00a1622),
            border: Border.all(color: Colors.white24),
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(last.icon, color: last.ink, size: 18),
              const SizedBox(width: 6),
              Expanded(
                flex: 5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: last.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    for (int i = 0; i < 8; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1.5),
                          child: AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            height: i >= beats.length
                                ? 4
                                : switch (beats[i]) {
                                    Beat.partial || Beat.unknown => 7,
                                    Beat.slow => 20,
                                    Beat.quick => 10,
                                    _ => 15,
                                  },
                            decoration: BoxDecoration(
                              color: i >= beats.length
                                  ? Colors.white24
                                  : beats[i].ink,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
