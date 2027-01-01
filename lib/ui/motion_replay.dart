import 'package:material_ui/material_ui.dart';

import '../vision/motion_profile.dart';
import 'design.dart';

/// A single chart scale for all sessions. Source values are camera estimates.
class MotionPlot extends CustomPainter {
  MotionPlot(this.profile, this.curve, this.other, this.tick);
  final MotionProfile profile;
  final MotionCurve curve;
  final MotionCurve? other;
  final int tick;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset point(int i, double value) =>
        Offset(size.width * i / intervals, size.height * (1 - value / 180));
    for (int i = 0; i <= 4; i++) {
      pen
        ..color = Colors.white12
        ..strokeWidth = 1;
      canvas.drawLine(point(i * 10, 0), point(i * 10, 180), pen);
      canvas.drawLine(point(0, i * 45), point(intervals, i * 45), pen);
    }
    final band = Path()..moveTo(0, point(0, profile.low.first).dy);
    for (int i = 0; i <= intervals; i++) {
      final p = point(i, profile.low[i]);
      band.lineTo(p.dx, p.dy);
    }
    for (int i = intervals; i >= 0; i--) {
      final p = point(i, profile.high[i]);
      band.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(band..close(), pen..color = aqua.withAlpha(50));
    final x = point(tick, 0).dx;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      pen..color = Colors.white54,
    );
    void draw(MotionCurve values, Color color, bool dashed) {
      pen
        ..color = color
        ..strokeWidth = dashed ? 2.5 : 3.5;
      for (int i = 1; i <= intervals; i++) {
        final a = point(i - 1, values.angles[i - 1]),
            b = point(i, values.angles[i]);
        canvas.drawLine(a, dashed ? Offset.lerp(a, b, .52)! : b, pen);
      }
      final p = point(tick, values.angles[tick]);
      canvas.drawCircle(p, 7, pen..color = midnight);
      canvas.drawCircle(p, 5, pen..color = color);
    }

    if (other != null) draw(other!, lilac, true);
    draw(curve, aqua, false);
  }

  @override
  bool shouldRepaint(MotionPlot old) =>
      old.tick != tick ||
      old.profile != profile ||
      old.curve != curve ||
      old.other != other;
}

class MotionReplay extends StatefulWidget {
  const MotionReplay(
    this.current, {
    this.reference,
    required this.joint,
    super.key,
  });
  final MotionProfile current;
  final MotionProfile? reference;
  final String joint;
  @override
  State<MotionReplay> createState() => _MotionReplayState();
}

class _MotionReplayState extends State<MotionReplay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController player;
  int selected = 0;
  double speed = 1;
  MotionCurve get mainCurve =>
      selected == 0 ? widget.current.median : widget.current.reps[selected - 1];
  MotionCurve get baseline => widget.reference?.key == widget.current.key
      ? widget.reference!.median
      : widget.current.median;

  @override
  void initState() {
    super.initState();
    player = AnimationController(vsync: this);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(MotionReplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current ||
        oldWidget.reference != widget.reference) {
      selected = 0;
      player.reset();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && player.isAnimating) {
      setState(() => player.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    player.dispose();
    super.dispose();
  }

  void seek(double v) {
    setState(() => player.value = v.clamp(0.0, 1.0));
  }

  void toggle() {
    if (player.isAnimating) {
      setState(() => player.stop());
      return;
    }
    player.duration = Duration(milliseconds: (mainCurve.ms / speed).round());
    if (player.isCompleted) player.reset();
    player.forward().then((_) {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.current, a = mainCurve, b = baseline;
    final different = b != a;
    final gap = CurveGap(a, b);
    final pinned = b != p.median;
    final delta = a.span - b.span, dt = (a.ms - b.ms) / 1000;
    final label = pinned ? 'Reference' : 'Set median';
    return TrainingSurface(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.joint.toUpperCase()}   /   ANGLE REPLAY',
            style: const TextStyle(
              color: aqua,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${a.title}  ·  ${a.seconds}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 22,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${p.side} · ${p.key.variation} · ${p.key.view}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          AnimatedBuilder(
            animation: player,
            builder: (_, child) {
              final tick = (player.value * intervals).round();
              String read(MotionCurve curve) =>
                  '${curve.angles[tick].round()}°  /  ${(curve.ms * tick / intervals / 1000).toStringAsFixed(2)} s';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 16,
                    runSpacing: 5,
                    children: [
                      _readout(read(a), aqua, false),
                      if (different) _readout(read(b), lilac, true),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      SizedBox(
                        width: 38,
                        height: 156,
                        child: DefaultTextStyle.merge(
                          style: const TextStyle(
                            color: Color(0xffd6e2f0),
                            fontSize: 13,
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: FittedBox(child: Text('180°'))),
                              Flexible(child: FittedBox(child: Text('90°'))),
                              Flexible(child: FittedBox(child: Text('0°'))),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(double.infinity, 156),
                            painter: MotionPlot(
                              p,
                              a,
                              different ? b : null,
                              tick,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                  Slider(
                    value: tick.toDouble(),
                    min: 0,
                    max: intervals.toDouble(),
                    divisions: intervals,
                    activeColor: aqua,
                    inactiveColor: Colors.white24,
                    semanticFormatterCallback: (v) =>
                        '${(v * 100 / intervals).round()} percent through rep',
                    onChanged: (v) => seek(v / intervals),
                  ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Previous sample',
                        color: Colors.white,
                        icon: const Icon(Icons.skip_previous_rounded),
                        onPressed: () => seek((tick - 1) / intervals),
                      ),
                      IconButton.filled(
                        tooltip: player.isAnimating
                            ? 'Pause curve'
                            : 'Play curve',
                        onPressed: toggle,
                        icon: Icon(
                          player.isAnimating
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next sample',
                        color: Colors.white,
                        icon: const Icon(Icons.skip_next_rounded),
                        onPressed: () => seek((tick + 1) / intervals),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            player.stop();
                            speed = speed == 1
                                ? 0.5
                                : speed == 0.5
                                ? 0.25
                                : 1;
                          });
                        },
                        child: Text(
                          '$speed×',
                          style: const TextStyle(color: aqua),
                        ),
                      ),
                      Text(
                        '${(100 * tick / intervals).round()}%',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          if (different) ...[
            Text(
              'Dashed · $label  /  ${b.seconds}',
              style: const TextStyle(color: lilac),
            ),
            const Divider(color: Colors.white24, height: 26),
            Wrap(
              spacing: 20,
              runSpacing: 10,
              children: [
                _metric(
                  'Range',
                  '${delta >= 0 ? "+" : ""}${delta.toStringAsFixed(1)}°',
                ),
                _metric(
                  'Duration',
                  '${dt >= 0 ? "+" : ""}${dt.toStringAsFixed(2)} s',
                ),
                _metric('Mean gap', '${gap.average.toStringAsFixed(1)}°'),
              ],
            ),
            if (gap.largest > 0)
              TextButton.icon(
                onPressed: () => seek(gap.peak / intervals),
                icon: const Icon(Icons.my_location, color: aqua),
                label: Text(
                  'Largest gap · ${gap.largest.toStringAsFixed(1)}° at ${(100 * gap.peak / intervals).round()}%',
                  style: const TextStyle(color: aqua),
                ),
              ),
          ] else
            Text(
              'Median range · ${a.span.toStringAsFixed(1)}°',
              style: const TextStyle(color: Colors.white),
            ),
          const Text(
            'Shading shows the middle 50% of this set. Curves align by elapsed percentage, including pauses.',
            style: TextStyle(color: Color(0xffbdcddd), fontSize: 13),
          ),
          const SizedBox(height: 12),
          const Text(
            'Inspect a rep',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 68,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: p.reps.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final r = i == 0 ? p.median : p.reps[i - 1];
                final active = i == selected;
                return Semantics(
                  selected: active,
                  child: Material(
                    color: active ? aqua : slate,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        pulse(context);
                        setState(() {
                          player.reset();
                          selected = i;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${i == 0 ? "Median" : "Rep attempt ${r.attempt}"}\n${r.span.round()}° · ${r.seconds}',
                              style: TextStyle(
                                color: active ? midnight : Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      featured: true,
    );
  }

  Widget _readout(String value, Color color, bool dashed) => Semantics(
    label: '${dashed ? "Dashed comparison" : "Solid selection"} $value',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < (dashed ? 3 : 1); i++)
          Container(
            width: dashed ? 5 : 21,
            height: 3,
            margin: EdgeInsets.only(right: dashed ? 3 : 0),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Widget _metric(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.white70)),
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
  );
}
