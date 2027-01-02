import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/loading.dart';
import '../vision/motion.dart';
import '../vision/twin.dart';
import 'atlas.dart';

const mint = Color(0xff60f0c1), violet = Color(0xffb59aff);
const functions = {
  'Pectoralis major': 'Moves the upper arm across the chest.',
  'Biceps brachii': 'Bends the elbow and turns the palm up.',
  'Brachialis': 'Bends the elbow in different grip positions.',
  'Brachioradialis': 'Helps bend the elbow with a neutral grip.',
  'Wrist flexors': 'Bend the wrist towards the palm.',
  'Finger flexors': 'Close the fingers around a handle.',
  'Wrist extensors': 'Extend and stabilise the wrist.',
  'Triceps': 'Straightens the elbow.',
  'Anconeus': 'Assists elbow extension.',
  'Anterior deltoid': 'Raises the arm forwards.',
  'Middle deltoid': 'Raises the arm out to the side.',
  'Rotator cuff': 'Helps centre the upper arm in the shoulder socket.',
  'Supraspinatus': 'Assists arm elevation as part of the rotator cuff.',
  'Upper trapezius': 'Elevates and rotates the shoulder blade.',
  'Lower trapezius': 'Helps rotate and lower the shoulder blade.',
  'Serratus anterior': 'Moves the shoulder blade around the rib cage.',
  'Latissimus dorsi': 'Pulls the upper arm down and back.',
  'Spinal erectors': 'Extend and support the spine.',
  'Rectus abdominis': 'Flexes the trunk and helps resist arching.',
  'Obliques': 'Rotate the trunk and resist twisting.',
  'Gluteus medius': 'Moves the thigh outward and steadies the pelvis.',
  'Gluteus maximus': 'Extends the hip.',
  'Adductor magnus': 'Brings the thigh inward and assists hip extension.',
  'Quadriceps': 'Straighten the knee.',
  'Hamstrings': 'Bend the knee and assist hip extension.',
  'Soleus': 'Points the foot down and controls forward shin travel.',
  'Gastrocnemius': 'Raises the heel and assists knee flexion.',
};

class Body extends StatefulWidget {
  const Body(
    this.lift, {
    super.key,
    this.twin = Twin.standard,
    this.days,
    this.discover,
    this.compact = false,
    this.initialYaw = 0,
    this.guide = true,
    this.frame,
  });
  final Twin twin;
  final Lift? lift;
  final HeatFrame? frame;
  final Map<String, int>? days;
  final ValueChanged<String>? discover;
  final bool compact, guide;
  final double initialYaw;
  @override
  State<Body> createState() => _BodyState();
}

class _BodyState extends State<Body> {
  late double yaw = widget.initialYaw;
  double zoom = 1, start = 1;
  Offset pan = Offset.zero;
  Surface? surface;
  String? selected;
  bool bones = false, isolate = false, frequency = false;
  void reset(double angle) => setState(() {
    yaw = angle;
    zoom = 1;
    pan = Offset.zero;
  });
  @override
  void didUpdateWidget(Body oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lift != widget.lift) selected = null;
  }

  Widget figure() => FutureBuilder<Atlas>(
    future: Atlas.shared,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(child: Text('Model unavailable'));
      }
      if (!snapshot.hasData) return const SizedBox.shrink();
      final mesh = surface ??= Surface(snapshot.requireData);
      return ClipRect(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: widget.compact ? null : () => reset(0),
          onTapUp: widget.compact
              ? null
              : (e) {
                  final name = mesh.pick(e.localPosition - pan)?.name;
                  setState(
                    () => selected =
                        name == null || name.isEmpty || selected == name
                        ? null
                        : name,
                  );
                },
          onScaleStart: widget.compact ? null : (_) => start = zoom,
          onScaleUpdate: widget.compact
              ? null
              : (e) => setState(() {
                  zoom = (start * e.scale).clamp(.7, 3.0);
                  if (e.pointerCount == 1) {
                    yaw += e.focalPointDelta.dx * .017;
                  } else {
                    pan += e.focalPointDelta;
                  }
                }),
          child: Transform.translate(
            offset: pan,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: AtlasPainter(
                  mesh,
                  widget.lift,
                  widget.frame,
                  yaw,
                  zoom,
                  selected == null ? null : regionName(selected!, widget.lift),
                  widget.guide,
                  widget.twin,
                  bones,
                  isolate,
                  frequency ? widget.days : null,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
    },
  );
  @override
  Widget build(BuildContext context) {
    if (widget.compact) return figure();
    final name = selected;
    final key = name == null ? null : regionName(name, widget.lift);
    final role = anatomy[widget.lift]
        ?.where((m) => m.$1 == key)
        .firstOrNull
        ?.$2;
    final values = widget.frame?.values[key];
    final torso = rig(widget.frame)[0]!.rotation.storage;
    final face = atan2(-torso[6], torso[8]);
    return ColoredBox(
      color: const Color(0xff101d2e),
      child: DefaultTextStyle(
        style: DefaultTextStyle.of(context).style
            .copyWith(color: Colors.white, fontSize: 13, height: 1.35),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => reset(face),
                    child: const Text('Front', style: TextStyle(color: mint)),
                  ),
                  TextButton(
                    onPressed: () => reset(face + pi),
                    child: const Text('Back', style: TextStyle(color: mint)),
                  ),
                  TextButton(
                    onPressed: () => reset(face + pi / 2),
                    child: const Text('Side', style: TextStyle(color: mint)),
                  ),
                  IconButton(
                    tooltip: 'Zoom out',
                    color: Colors.white,
                    onPressed: () => setState(() => zoom = max(.7, zoom - .25)),
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    tooltip: 'Zoom in',
                    color: Colors.white,
                    onPressed: () => setState(() => zoom = min(3, zoom + .25)),
                    icon: const Icon(Icons.add),
                  ),
                  IconButton(
                    tooltip: 'Reset view',
                    color: Colors.white,
                    onPressed: () => reset(0),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(child: figure()),
            if (widget.days != null)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Skeleton layer',
                      onPressed: () => setState(() => bones = !bones),
                      icon: Icon(
                        Icons.accessibility_new,
                        color: bones ? mint : Colors.white,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => frequency = !frequency),
                      child: Text(
                        frequency ? 'Show muscle roles' : 'Training days',
                        style: const TextStyle(color: mint),
                      ),
                    ),
                    if (name != null) ...[
                      TextButton(
                        onPressed: () => setState(() => isolate = !isolate),
                        child: Text(
                          isolate ? 'Show all' : 'Isolate',
                          style: const TextStyle(color: mint),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Related exercises',
                        onPressed: () => widget.discover?.call(key!),
                        icon: const Icon(Icons.search, color: mint),
                      ),
                    ],
                  ],
                ),
              ),
            if (frequency)
              Text(
                '28 days · purple 1 → mint 7+ · ${name == null ? "select muscle" : "${widget.days?[name] ?? 0} training days"}',
              ),
            if (!widget.guide) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final color in palette)
                    Expanded(child: Container(height: 5, color: Color(color))),
                ],
              ),
              Text(
                widget.frame?.values.isNotEmpty == true
                    ? 'Estimated Muscle Activation'
                    : 'No estimate · check tracking and resistance',
                textAlign: TextAlign.center,
              ),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: PopupMenuButton<String>(
                      tooltip: 'Select muscle',
                      onSelected: (v) => setState(() => selected = v),
                      itemBuilder: (_) => [
                        for (final n in functions.keys)
                          PopupMenuItem(value: n, child: Text(n)),
                      ],
                      child: Center(
                        child: Text(
                          name ?? 'Select a muscle',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: mint,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (name != null)
                    IconButton(
                      tooltip: 'Clear selection',
                      onPressed: () => setState(() => selected = null),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  if (!widget.guide)
                    IconButton(
                      tooltip: 'Heatmap key',
                      icon: const Icon(Icons.info_outline, color: Colors.white),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        builder: (_) => const SafeArea(child: Legend()),
                      ),
                    ),
                ],
              ),
            ),
            if (name != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 116),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                    child: Text(
                      [
                        '${role?.name ?? "Reference"} · ${functions[name]}',
                        if (!widget.guide)
                          values == null
                              ? 'Estimate unavailable'
                              : values.length == 1
                              ? 'Group ${values.first}/100 · sides unavailable'
                              : 'Left ${values[0]}  ·  Right ${values[1]}  ·  Δ ${(values[0] - values[1]).abs()} pts',
                      ].join('\n'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class Legend extends StatelessWidget {
  const Legend({super.key});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estimated Muscle Activation',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (int i = 0; i < palette.length; i++)
            Row(
              children: [
                Icon(Icons.circle, color: Color(palette[i])),
                const SizedBox(width: 10),
                Text(bands[i]),
              ],
            ),
          const Text(
            'Grey means unassessed. Colours show a movement-based estimate only, never EMG, measured force or injury risk. A shared group value uses the highest available side. Compare sides only when separate values appear.',
          ),
          const Text(
            'Drag to turn, pinch to zoom, move with two fingers. Double tap to reset. Hidden segments may use a neutral pose.',
          ),
        ],
      ),
    ),
  );
}

class HeatReplay extends StatefulWidget {
  const HeatReplay(this.data, {super.key, this.twin = Twin.standard});
  final Twin twin;
  final Map<String, dynamic> data;
  @override
  State<HeatReplay> createState() => _HeatReplayState();
}

class _HeatReplayState extends State<HeatReplay> {
  late final lift = Lift.values.byName(widget.data['lift']);
  late final clips = widget.data['clips'] as Map;
  late String rep = clips.keys.first;
  late List<HeatFrame> frames = decode(rep);
  List<HeatFrame> decode(String id) => [
    for (final row in clips[id]) HeatFrame.read(row),
  ];
  late List<(int, HeatFrame)> markers = findMarkers();
  List<(int, HeatFrame)> findMarkers() =>
      frames.indexed.where((item) => item.$2.cue != null).toList();
  int i = 0;
  Timer? timer;
  HeatFrame? between;
  double speed = 1;
  void seek(int index) => setState(() {
    pause();
    i = index;
  });
  String angle(int side) {
    final value = frames[i].angle(lift.metric, side);
    return value == null ? '—' : '$value°';
  }

  void step([int elapsed = 0]) {
    if (i == frames.length - 1) {
      timer = null;
      return;
    }
    final a = frames[i], b = frames[i + 1];
    final gap = b.time - a.time;
    final duration = gap.clamp(30, 350);
    final next = gap > 350 ? duration : min(elapsed + 33, duration);
    timer = Timer(
      Duration(milliseconds: ((next - elapsed) / speed).round()),
      () {
        if (!mounted) return;
        setState(() {
          if (next == duration) {
            i++;
            between = null;
            step();
          } else {
            // Only interpolate observed coordinates, retaining sampled load bands.
            final xyz = List<int?>.generate(a.xyz.length, (k) {
              final x = a.xyz[k], y = b.xyz[k];
              if (x == null || y == null) return x;
              return (x + (y - x) * next / duration).round();
            });
            between = HeatFrame(a.time + next, xyz, a.values);
            step(next);
          }
        });
      },
    );
  }

  void pause() {
    timer?.cancel();
    between = null;
    timer = null;
  }

  @override
  void dispose() {
    pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${lift.title} · replay')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: max(420, box.maxHeight - 218),
                child: Body(
                  lift,
                  twin: widget.twin,
                  guide: false,
                  frame: between ?? frames[i],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: timer == null ? 'Play' : 'Pause',
                    icon: Icon(timer == null ? Icons.play_arrow : Icons.pause),
                    onPressed: () => setState(() {
                      if (timer != null) {
                        pause();
                        return;
                      }
                      if (frames.length < 2) return;
                      if (i == frames.length - 1) i = 0;
                      step();
                    }),
                  ),
                  Expanded(
                    child: Slider(
                      value: i.toDouble(),
                      max: (frames.length - 1).toDouble(),
                      onChanged: (v) => setState(() {
                        pause();
                        i = v.round();
                      }),
                    ),
                  ),
                  DropdownButton<String>(
                    value: rep,
                    items: [
                      for (final k in clips.keys)
                        DropdownMenuItem<String>(
                          value: k,
                          child: Text(k == '0' ? 'Hold' : 'Rep $k'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      pause();
                      rep = v!;
                      frames = decode(rep);
                      markers = findMarkers();
                      i = 0;
                    }),
                  ),
                ],
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous sample',
                    onPressed: i > 0 ? () => seek(i - 1) : null,
                    icon: const Icon(Icons.skip_previous),
                  ),
                  Text('Sample ${i + 1} / ${frames.length}'),
                  IconButton(
                    tooltip: 'Next sample',
                    onPressed: i + 1 < frames.length ? () => seek(i + 1) : null,
                    icon: const Icon(Icons.skip_next),
                  ),
                  DropdownButton<double>(
                    value: speed,
                    items: [
                      for (final v in [0.25, 0.5, 1.0])
                        DropdownMenuItem(value: v, child: Text('$v×')),
                    ],
                    onChanged: (v) => setState(() {
                      speed = v!;
                    }),
                  ),
                ],
              ),
              Text(
                '${((frames[i].time - frames.first.time) / 1000).toStringAsFixed(2)} s from clip start',
              ),
              if (lift.metric != Metric.ankle)
                Text(
                  '3D ${lift.timed ? "Hip" : lift.joint} estimate · L ${angle(0)} · R ${angle(1)}',
                  textAlign: TextAlign.center,
                ),
              for (final (index, frame) in markers)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  selected: index == i,
                  title: Text(frame.cue!),
                  subtitle: Text(
                    'Sample ${index + 1} · ${((frame.time - frames.first.time) / 1000).toStringAsFixed(2)} s',
                  ),
                  onTap: () => seek(index),
                ),
              if (widget.data['limited'] == true)
                const Text('Showing retained samples only.'),
              const Text('Sampled pose · tracking gaps shortened'),
            ],
          ),
        ),
      ),
    ),
  );
}
