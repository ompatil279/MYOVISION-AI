import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/loading.dart';
import '../vision/motion.dart';
import '../vision/twin.dart';
import 'body.dart';

class PoseClip {
  PoseClip(this.label, this.frames);
  final String label;
  final List<HeatFrame> frames;
  int get lengthMs => frames.last.time - frames.first.time;
  static List<PoseClip> read(int id, Lift lift, Map? data) {
    final list = <PoseClip>[];
    if (data?['lift'] != lift.name || data?['clips'] is! Map) return list;
    for (final e in (data!['clips'] as Map).entries) {
      final rows = e.value;
      if (rows is! List || rows.length < 2) continue;
      try {
        final frames = rows.map((r) => HeatFrame.read(r)).toList();
        if (frames.any((f) => f.xyz.length != 36)) continue;
        if ([
          for (int i = 1; i < frames.length; i++)
            frames[i].time <= frames[i - 1].time,
        ].contains(true)) {
          continue;
        }
        list.add(
          PoseClip('#$id · ${e.key == "0" ? "Hold" : "Rep ${e.key}"}', frames),
        );
      } catch (_) {
        continue;
      }
    }
    return list;
  }

  HeatFrame? at(double t) {
    final time = frames.first.time + (lengthMs * t.clamp(0, 1)).round();
    int lo = 0, hi = frames.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (frames[mid].time < time) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final right = frames[lo];
    if (lo == 0 || time == right.time) return right;
    final left = frames[lo - 1];
    if (right.time - left.time > 350) return null;
    return time - left.time < right.time - time ? left : right;
  }

  String span(Metric metric, int side) {
    final angles = frames
        .map((f) => f.angle(metric, side))
        .whereType<int>()
        .toList();
    if (angles.length < 3 || angles.length * 2 < frames.length) return '—';
    return '${angles.reduce(max) - angles.reduce(min)}°';
  }
}

class Compare extends StatefulWidget {
  const Compare(this.lift, this.twin, this.a, this.b, {super.key});
  final Lift lift;
  final Twin twin;
  final List<PoseClip> a, b;
  @override
  State<Compare> createState() => _CompareState();
}

class _CompareState extends State<Compare> with SingleTickerProviderStateMixin {
  late final play = AnimationController(vsync: this)
    ..addStatusListener((_) => setState(() {}));
  late PoseClip left = widget.a.first, right = widget.b.first;
  bool slow = false;
  int side = 0;
  @override
  void dispose() {
    play.dispose();
    super.dispose();
  }

  void toggle() {
    if (play.isAnimating) {
      play.stop();
      setState(() {});
      return;
    }
    play.duration = Duration(
      milliseconds: max(left.lengthMs, right.lengthMs) * (slow ? 2 : 1),
    );
    play.forward(from: play.value == 1 ? 0 : play.value);
    setState(() {});
  }

  Widget pane(bool first) {
    final clip = first ? left : right;
    final metric = widget.lift.metric;
    final range = clip.span(metric, side);
    return Expanded(
      child: Column(
        children: [
          DropdownButton<PoseClip>(
            isExpanded: true,
            value: clip,
            items: [
              for (final c in first ? widget.a : widget.b)
                DropdownMenuItem(
                  value: c,
                  child: Text(c.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (c) {
              play.reset();
              setState(() {
                if (first) {
                  left = c!;
                } else {
                  right = c!;
                }
              });
            },
          ),
          AnimatedBuilder(
            animation: play,
            builder: (_, _) {
              final f = clip.at(play.value);
              final angle = f?.angle(metric, side);
              return Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      color: const Color(0xff101d2e),
                      height:
                          MediaQuery.sizeOf(context).height.clamp(480, 800) *
                          .36,
                      child: f == null
                          ? const Center(
                              child: Text(
                                'Tracking gap',
                                style: TextStyle(color: Colors.white),
                              ),
                            )
                          : Body(
                              widget.lift,
                              compact: true,
                              guide: false,
                              twin: widget.twin,
                              frame: f,
                            ),
                    ),
                  ),
                  Text(
                    angle == null ? '—' : '$angle°',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    '${(play.value * clip.lengthMs / 1000).toStringAsFixed(2)} / ${(clip.lengthMs / 1000).toStringAsFixed(2)} s',
                    textAlign: TextAlign.center,
                  ),
                ],
              );
            },
          ),
          Text('Span $range'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Compare motion')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.lift.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            'Estimated Muscle Activation · ${widget.lift.timed ? "Hip" : widget.lift.joint} angle',
          ),
          Wrap(
            spacing: 8,
            children: [
              for (int i = 0; i < 2; i++)
                ChoiceChip(
                  label: Text(i == 0 ? 'Left' : 'Right'),
                  selected: side == i,
                  onSelected: (_) => setState(() => side = i),
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [pane(true), const SizedBox(width: 12), pane(false)],
          ),
          Row(
            children: [
              IconButton(
                tooltip: play.isAnimating ? 'Pause both' : 'Play both',
                onPressed: toggle,
                icon: Icon(play.isAnimating ? Icons.pause : Icons.play_arrow),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: play,
                  builder: (_, _) => Slider(
                    value: play.value,
                    onChanged: (v) {
                      setState(() => play.value = v);
                    },
                  ),
                ),
              ),
              ChoiceChip(
                label: const Text('0.5×'),
                selected: slow,
                onSelected: (v) {
                  play.stop();
                  setState(() => slow = v);
                },
              ),
            ],
          ),
          const Text(
            'Aligned by fraction of clip time. Drag either model to rotate. Span uses observed angles only. Estimated depth and missing joints can distort the pose. Compare similar setups.',
          ),
        ],
      ),
    ),
  );
}
