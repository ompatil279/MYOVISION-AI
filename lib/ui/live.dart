import '../vision/custom.dart';
import '../data/local_log.dart';
import '../vision/kinematics.dart';
import '../data/motion_archive.dart';
import '../vision/motion_profile.dart';
import 'motion_replay.dart';
import '../vision/phase_lens.dart';
import 'rhythm_strip.dart';
import 'set_preview.dart';
import '../vision/tempo.dart';
import 'phone_test.dart';
import '../vision/deadline.dart';
import '../vision/cadence.dart';
import 'ghost.dart';
import '../vision/view_check.dart';
import '../data/routine.dart';
import '../vision/milestones.dart';
import '../vision/ready_start.dart';
import 'design.dart';
import 'lens.dart';
import 'atlas.dart' show bands, palette;
import 'workout.dart';
import '../vision/performance.dart';
import '../vision/coach.dart';
import 'coaching.dart';
import '../vision/stability.dart';
import '../vision/loading.dart';
import 'metrics.dart';
import '../vision/biomechanics.dart';

import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/journal.dart';
import '../vision/motion.dart';
import '../vision/recognition.dart';
import '../vision/pose.dart';
import 'body.dart';
import 'skeleton.dart';
import '../vision/tracking.dart';

String cameraError(String code) => switch (code) {
  'CameraAccessDenied' =>
    'Camera permission denied. Allow camera access and retry.',
  'CameraAccessDeniedWithoutPrompt' =>
    'Enable Camera in device settings, then retry.',
  'CameraAccessRestricted' => 'Camera access is restricted on this device.',
  _ => 'Camera unavailable. Check camera access in device settings.',
};

String clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

class Live extends StatefulWidget {
  const Live(
    this.journal,
    this.lift, {
    super.key,
    this.plan = const [],
    this.practice = false,
    this.phoneTest = false,
    this.tempoSeconds = 0,
    this.loweringSeconds = 0,
    this.gym = false,
    this.custom,
    this.reference,
    this.checkpoint,
  });
  final bool gym;
  final AngleTrial? custom;
  final MotionProfile? reference;
  final List<PlannedSet> plan;
  final bool practice;
  final bool phoneTest;
  final int tempoSeconds, loweringSeconds;
  final Checkpoint? checkpoint;

  final Journal journal;
  final Lift? lift;
  @override
  State<Live> createState() => _LiveState();
}

class _LiveState extends State<Live> with WidgetsBindingObserver {
  CameraController? camera;
  PoseEngine? engine;
  final watch = Stopwatch();
  late ExerciseEngine counter = ExerciseEngine(widget.lift);
  final rest = RestTimer();
  final ready = ReadyStart();
  final viewCheck = ViewCheck();
  Milestones milestones = Milestones();
  bool announceGoals = true;
  Calibration calibration = Calibration();
  late Biomechanics bio = Biomechanics(calibration, widget.journal.height);
  StabilityEngine stability = StabilityEngine();
  late Checkpoint? checkpoint = widget.checkpoint;
  late final workoutId =
      widget.checkpoint?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
  Performance performance = Performance();
  Coach coach = Coach();
  String caption(Cue cue) =>
      widget.journal.captions.render(cue, counter.selected);
  final voice = CoachVoice();
  int display = 1;
  bool haptics = true;
  final previewKey = GlobalKey();
  double heatOpacity = .85;
  void switchMode(int mode) {
    display = mode;
    muscles = mode == 1;
    bones = mode != 0;
    guides = true;
    ghost = mode == 2;
    showAtlas = false;
  }

  bool ghost = false;
  double ghostOpacity = .65, ghostRange = 1;
  bool bones = true, muscles = true, guides = true;
  Tracking? previous;
  int? lostSince;
  int nextPrompt = 0;
  late int tempo = widget.tempoSeconds;
  late int lowering = widget.loweringSeconds;
  int paceUntil = 0;
  String? paceLabel;
  String? checkPace(int ms, int setMs) {
    final l = counter.selected;
    if (l == null ||
        l.timed ||
        !coach.reliable ||
        coach.current != null ||
        lostSince != null ||
        stability.signals.isNotEmpty) {
      return null;
    }
    final row = counter.events[l]?.lastOrNull;
    if (row == null || row['end'] != setMs || row['rep'] != counter.reps) {
      return null;
    }
    // User-set pacing and form instructions take priority over passive trends.
    if (tempo == 0) {
      if (!guides) return null;
      final reference = widget.reference;
      if (reference != null) {
        paceUntil = 0;
        final label = reference.feedback(
          row,
          lift: l.name,
          variation: coach.variation.title,
          view: mixedView ? null : viewCheck.current,
          setup: widget.journal.setup.label,
          load: widget.journal.resistance,
          body: Setup.body.label,
        );
        if (label != null) {
          paceLabel = label;
          paceUntil = ms + 2000;
        }
        return null;
      }
      final attempts = counter.events[l]!;
      final change = phaseShift(attempts, attempts.length - 1, live: true);
      if (change == null) return null;
      paceLabel = 'Last two · ${change.label}';
      paceUntil = ms + 2000;
      return null;
    }
    final pace = tempoCue(row, tempo, lowering);
    if (pace == null) return null;
    paceLabel = pace.label;
    paceUntil = ms + 2000;
    final speak =
        ms >= nextPrompt &&
        !widget.journal.quiet &&
        voice.enabled &&
        voice.ready &&
        (goal == 0 || counter.reps < goal);
    if (speak) {
      nextPrompt = ms + 6500;
      unawaited(voice.say(pace.speech));
    }
    return guides || speak ? paceLabel : null;
  }

  int lastSample = -1000, goal = 0;
  late final stale = FrameDeadline(() => frameClock.elapsedMilliseconds, 350);
  late final expiry = FrameDeadline(() => frameClock.elapsedMilliseconds, 550);
  void options() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, refresh) {
          void change(VoidCallback fn) {
            setState(fn);
            refresh(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!widget.phoneTest && counter.selected?.timed != true) ...[
                    const Text('Seconds per full rep · ±15%'),
                    if (watch.elapsed == Duration.zero &&
                        !watch.isRunning &&
                        !ready.armed)
                      ModeStrip(
                        [for (final t in tempos) t == 0 ? 'Off' : '${t}s'],
                        tempos.indexOf(tempo),
                        (i) => change(() {
                          tempo = tempos[i];
                          if (lowering >= tempo) lowering = 0;
                        }),
                      )
                    else
                      Text(
                        tempo == 0
                            ? 'Tempo off · set before starting'
                            : '$tempo s target · locked during set',
                      ),
                    if (tempo > 0) ...[
                      if (watch.elapsed == Duration.zero &&
                          !watch.isRunning &&
                          !ready.armed) ...[
                        const Text('Lowering within each rep · ±15%'),
                        ModeStrip(
                          ['Off', for (int i = 1; i < tempo; i++) '${i}s down'],
                          lowering,
                          (i) => change(() => lowering = i),
                        ),
                      ],
                      if (lowering > 0)
                        Text(
                          'Aim for $lowering s lowering within $tempo s total. Estimated from joint motion.',
                        ),
                    ],
                    const Text(
                      'Includes pauses. Skips partial reps and uncertain tracking.',
                    ),
                    const Divider(),
                  ],
                  if (!widget.practice)
                    SwitchListTile(
                      title: const Text('Save 3D replay for this workout'),
                      subtitle: const Text(
                        'Opt in before starting. Saves sampled poses, joint angles, phases and estimated bands locally with each set until deleted. No camera video or audio. Resets when you leave the workout.',
                      ),
                      value: loadingModel.retain,
                      onChanged:
                          watch.elapsed == Duration.zero &&
                              !watch.isRunning &&
                              !ready.armed
                          ? (v) => change(
                              () => loadingModel = LoadEngine(retain: v),
                            )
                          : null,
                    ),
                  ModeStrip(
                    const ['Focus', 'Anatomy', 'Technical'],
                    display,
                    (v) => change(() => switchMode(v)),
                  ),
                  SwitchListTile(
                    title: const Text('Workout haptics'),
                    value: haptics,
                    onChanged: (v) => change(() => haptics = v),
                  ),
                  if (display == 0)
                    SwitchListTile(
                      title: const Text('Voice coaching'),
                      value: voice.enabled,
                      onChanged: (_) => change(voice.toggle),
                    ),
                  if (muscles) ...[
                    Text('Overlay opacity · ${(heatOpacity * 100).round()}%'),
                    Slider(
                      value: heatOpacity,
                      min: .1,
                      max: 1,
                      divisions: 18,
                      onChanged: (v) => change(() => heatOpacity = v),
                    ),
                  ],
                  if (samePair(sets + 1))
                    repeatControl((v) => change(() => repeatEnabled = v)),
                  const Text('Start delay after a clear view'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final n in [0, 3, 5, 10])
                        ChoiceChip(
                          label: Text(n == 0 ? 'Immediate' : '${n}s'),
                          selected: n == ready.seconds,
                          onSelected: watch.isRunning
                              ? null
                              : (_) => change(() => ready.seconds = n),
                        ),
                    ],
                  ),
                  const Divider(),
                  Text(
                    'Camera layers',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  SwitchListTile(
                    title: const Text('Skeleton'),
                    value: bones,
                    onChanged: (v) => change(() => bones = v),
                  ),
                  SwitchListTile(
                    title: const Text('Estimated Muscle Activation'),
                    value: muscles,
                    onChanged: (v) => change(() => muscles = v),
                  ),
                  SwitchListTile(
                    title: const Text('Visual coaching'),
                    subtitle: const Text('Voice has its own switch.'),
                    value: guides,
                    onChanged: (v) => change(() => guides = v),
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      for (int i = 0; i < palette.length; i++)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 13,
                              color: Color(palette[i]),
                            ),
                            const SizedBox(width: 4),
                            Text(bands[i]),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Regions show estimated demand, never EMG or measured tension. A shared estimate applies to both sides. Set body weight or paired dumbbells in Body & resistance before starting. Arrows show observed movement. The form score covers movement stability only.',
                  ),
                  SwitchListTile(
                    title: const Text('Ghost trainer'),
                    subtitle: const Text(
                      'Joint arc and reference endpoint during tracked reps. White marks your position. Stay within your comfortable range.',
                    ),
                    value: ghost,
                    onChanged: (v) => change(() => ghost = v),
                  ),
                  if (ghost) ...[
                    Text('Opacity · ${(ghostOpacity * 100).round()}%'),
                    Slider(
                      value: ghostOpacity,
                      min: .2,
                      max: 1,
                      divisions: 16,
                      onChanged: (v) => change(() => ghostOpacity = v),
                    ),
                    Text('Reference range · ${(ghostRange * 100).round()}%'),
                    Slider(
                      value: ghostRange,
                      min: .5,
                      max: 1,
                      divisions: 10,
                      onChanged: (v) => change(() => ghostRange = v),
                    ),
                    const Text(
                      'Visual reference only. Rep counting thresholds stay the same. Hidden for holds and uncertain angles.',
                    ),
                  ],
                  const Divider(height: 28),
                  SwitchListTile(
                    title: const Text('Spoken goal milestones'),
                    subtitle: const Text(
                      'Uses voice coaching when a goal is set.',
                    ),
                    value: announceGoals,
                    onChanged: (v) => change(() => announceGoals = v),
                  ),
                  if (widget.practice)
                    const Text('Practice only · results stay on this screen')
                  else if (planned)
                    Text(
                      'Routine target · $goal ${counter.selected!.timed ? "seconds" : "reps"}',
                    )
                  else ...[
                    const Text(
                      'Save automatically after full reps or plank seconds',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final n in [0, 5, 8, 10, 12, 15, 30, 60])
                          ChoiceChip(
                            label: Text(n == 0 ? 'Off' : '$n'),
                            selected: n == goal,
                            onSelected: (_) => change(() => goal = n),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'Stop if you feel pain, discomfort or dizziness. Rest safely and seek medical advice if symptoms persist. This is fitness guidance only.',
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget layers(Tracking p, bool active) {
    final mirror = front && Platform.isAndroid;
    final l = counter.selected;
    final heat = active && (counter.manual != null || counter.confidence >= .78)
        ? loadingModel.tape.live
        : null;
    final q = l == null || !p.visible
        ? null
        : [for (int i = 0; i < 2; i++) Features(p, i).quality(l)]
              .reduce((a, b) => a > b ? a : b);
    Widget tag(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(10),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
    return ClipRect(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (l != null && muscles)
              Opacity(
                opacity: heatOpacity,
                child: CustomPaint(
                  painter: LensPainter(
                    p,
                    mirror,
                    l,
                    heat,
                    true,
                    false,
                    previous,
                  ),
                ),
              ),
            if (l != null && guides && display != 0)
              CustomPaint(
                painter: LensPainter(
                  p,
                  mirror,
                  l,
                  heat,
                  false,
                  guides,
                  previous,
                ),
              ),
            if (ghost &&
                active &&
                l != null &&
                (counter.manual != null || counter.confidence >= .78))
              CustomPaint(
                painter: GhostPainter(
                  p,
                  l,
                  counter.phase,
                  mirror,
                  ghostOpacity,
                  ghostRange,
                ),
              ),
            if (bones || guides)
              CustomPaint(
                painter: Skeleton(
                  p,
                  mirror,
                  guides ? stability.flagged : const {},
                  guides
                      ? coach.current?.joints ?? const <int>{}
                      : const <int>{},
                  bones,
                ),
              ),
            if (guides && display != 0)
              Positioned(
                left: 5,
                right: 5,
                top: 5,
                child: Column(
                  children: [
                    tag(
                      '${l?.title ?? "Auto"}  ·  ${l?.timed == true ? "${counter.holdMs ~/ 1000}s" : "${counter.reps} full  ·  ${counter.incomplete} partial"}${goal > 0 ? "  /  $goal" : ""}',
                    ),
                    tag(
                      'Tracking ${q == null ? "—" : "${(100 * q).round()}%"}  ·  Form (stability) ${active ? stability.score?.round() ?? "—" : "—"}/100',
                    ),
                    if (active && coach.current != null)
                      tag(caption(coach.current!)),
                  ],
                ),
              ),
            if (muscles)
              Positioned(
                left: 5,
                right: 5,
                bottom: 5,
                child: Center(
                  child: tag(
                    'Estimated Muscle Activation  ·  ${heat == null || heat.values.isEmpty
                        ? "Unassessed"
                        : heat.values.values.any((v) => v.length == 2)
                        ? "L/R where available"
                        : "Shared"}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void clearCue() {
    stale.cancel();
    paceUntil = 0;
    coach.gap();
    performance.gap();
    voice.stop();
  }

  String? updateCoach(Tracking points, int captureMs) {
    final previous = coach.current;
    if (frameClock.elapsedMilliseconds - captureMs > 300) {
      clearCue();
      return null;
    }
    performance.add(
      points,
      captureMs,
      counter.selected,
      stability,
      confidence: counter.manual == null ? counter.confidence : 1.0,
      variation: coach.variation,
    );
    coach.quiet = widget.journal.quiet;
    final cue = coach.add(
      points,
      captureMs,
      counter.selected,
      stability,
      recognition: counter.manual == null ? counter.confidence : 1.0,
    );
    if (previous != null && coach.current == null) voice.stop();
    if (cue != null) {
      nextPrompt = captureMs + 6500;
      unawaited(
        voice.correction(widget.journal.captions.name, caption(cue), cue.tip),
      );
    }
    final poorLight = points.lighting != 'Light OK';
    if (!points.visible ||
        poorLight ||
        (counter.selected != null &&
            stability.workingSide == null &&
            points.guidance != 'Body in view')) {
      lostSince ??= captureMs;
      if (captureMs - lostSince! >= 1600 && captureMs >= nextPrompt) {
        nextPrompt = captureMs + 12000;
        unawaited(voice.say(poorLight ? points.lighting : points.guidance));
      }
    } else {
      lostSince = null;
    }
    final selected = counter.selected;
    if (selected != null) {
      final message = milestones.update(
        ms: captureMs,
        goal: goal,
        progress: selected.timed ? counter.holdMs ~/ 1000 : counter.reps,
        timed: selected.timed,
        available:
            announceGoals &&
            voice.enabled &&
            voice.ready &&
            coach.reliable &&
            coach.current == null &&
            captureMs >= nextPrompt &&
            stability.signals.isEmpty &&
            lostSince == null,
      );
      if (message != null) {
        nextPrompt = captureMs + 3500;
        unawaited(voice.say(message));
      }
    }
    if (!coach.reliable) {
      stale.cancel();
    } else {
      stale.refresh(() {
        if (mounted) setState(clearCue);
      });
    }
    return cue == null ? null : '${cue.title} · ${caption(cue)}';
  }

  bool showAtlas = false;
  LoadEngine loadingModel = LoadEngine();
  Inputs get inputs => Inputs(
    widget.journal.setup,
    widget.journal.resistance,
    widget.journal.weight,
    calibration.scale(widget.journal.height),
    widget.journal.plane,
    twin: widget.journal.twin,
    height: widget.journal.height,
  );
  PoseLog signals = PoseLog();
  bool kept = false;
  Future<void> keepPractice() async {
    if (kept || savedReport == null) return;
    final row = {
      'lift': widget.lift!.name,
      'stamp': DateTime.now().millisecondsSinceEpoch,
      'reps': savedReport!['fullReps'],
      'seconds': savedReport!['observedSeconds'],
      'variation': savedReport!['coach']['variation'],
    };
    setState(() => kept = true);
    try {
      await widget.journal.amend(
        Book.practice,
        (items) => items.insert(0, row),
      );
    } catch (_) {
      if (mounted) {
        setState(() => kept = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to save practice summary')),
        );
      }
    }
  }

  Report? savedReport;
  MotionProfile? practiceResult;

  Widget reviewReference(MotionProfile reference) {
    final current = practiceResult;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: current == null
          ? Text(
              'No matching comparison yet. Keep the ${reference.side.toLowerCase()} side visible for three full reps. Match ${reference.key.view} view and the recorded equipment and load.',
            )
          : OutlinedButton.icon(
              icon: const Icon(Icons.multiline_chart_rounded),
              label: const Text('Replay against reference'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: MotionReplay(
                      current,
                      reference: reference,
                      joint: widget.lift!.joint,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  int? lastRotation;
  double? previousAspect;
  Report snapshot() =>
      bio.report(
          weight: widget.journal.weight,
          resistance: widget.journal.resistance,
        )
        ..['targetUnit'] = planned ? widget.plan[sets].unit : null
        ..['plannedTarget'] = planned ? goal : null
        ..['processing'] = cadence.report()
        ..['tempoSeconds'] = counter.selected?.timed == true ? 0 : tempo
        ..['loweringSeconds'] = counter.selected?.timed == true ? 0 : lowering
        ..['partialReps'] = counter.incomplete
        ..['fullReps'] = counter.reps
        ..['motionSetup'] = widget.journal.setup.label
        ..['signals'] = signals.report(counter.selected)
        ..['eventVersion'] = 1
        ..['events'] = counter.timeline(coach.variation.title)
        ..['view'] = mixedView ? null : lastView
        ..['repMetrics'] = counter.details[counter.selected]
        ..['twin'] = widget.journal.twin.encode()
        ..['workout'] = workoutId
        ..['stepIndex'] = planned ? sets : null
        ..['performance'] = performance.report(coach.variation)
        ..['coach'] = coach.report()
        ..['heat'] = loadingModel.tape.report()
        ..['stability'] = stability.report()
        ..['loading'] = loadingModel.set?.report(
          inputs,
          counter.manual != null,
        );
  void resetCalibration() {
    calibration = Calibration();
    bio = Biomechanics(calibration, widget.journal.height);
  }

  Future<void> details() async {
    if (watch.elapsed == Duration.zero) {
      final changed = await editBody(context, widget.journal);
      if (mounted && changed == true) setState(resetCalibration);
      return;
    }
    setState(() {
      epoch++;
      if (watch.isRunning) trial?.device.interrupt();
      watch.stop();
      counter.interrupt();
      bio.gap();
      loadingModel.gap();
      stability.gap();
      clearCue();
    });
    await showMetrics(context, snapshot());
  }

  int sets = 0;
  bool get planned => widget.plan.isNotEmpty;
  final achieved = <int>[];
  bool get complete => trial != null || (planned && sets >= widget.plan.length);
  void loadStep() {
    final step = widget.plan[sets];
    counter = ExerciseEngine(step.lift);
    goal = step.target;
  }

  bool previewEnabled = false;
  bool repeatEnabled = false;
  bool samePair(int next) =>
      planned &&
      next > 0 &&
      next < widget.plan.length &&
      widget.plan[next - 1].lift == widget.plan[next].lift;
  Widget repeatControl(ValueChanged<bool> update) => SwitchListTile(
    title: const Text('Hands-free repeat'),
    subtitle: const Text(
      'After rest, reopen the camera for the same exercise. Wait for at least 5 seconds of clear tracking. Leaving the app turns this off.',
    ),
    value: repeatEnabled,
    onChanged: update,
  );
  bool resting = false;
  int get seconds => counter.selected == Lift.plank
      ? counter.holdMs ~/ 1000
      : watch.elapsed.inSeconds;
  Future<void> restWrites = Future.value();
  void rememberRest({bool skipped = false}) {
    if (checkpoint == null || checkpoint!.done.isEmpty) return;
    final journal = widget.journal;
    final deadline = skipped
        ? 0
        : DateTime.now().millisecondsSinceEpoch +
              ((rest.end ?? 0) - frameClock.elapsedMilliseconds).clamp(
                0,
                3600000,
              );
    restWrites = restWrites.then((_) async {
      try {
        checkpoint = await journal.updateRest(checkpoint!, deadline);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Rest changed here. Could not save it for restart.',
              ),
            ),
          );
        }
      }
    });
  }

  void nextSet({bool automatic = false}) {
    voice.stop();
    if (complete || !resting || saving) return;
    if (planned) loadStep();
    if (automatic) {
      if (ready.seconds < 5) ready.seconds = 5;
      ready.arm();
    }
    if (rest.remaining(frameClock.elapsedMilliseconds) > 0) {
      rememberRest(skipped: true);
    }
    rest.skip();
    setState(() {
      resting = false;
    });
    start();
  }

  late final Timer timer;
  bool loading = false, busy = false, saving = false;
  int generation = 0;
  String? error;
  Tracking? pose;
  late bool front = widget.journal.front;
  bool canFlip = false;
  final frameClock = Stopwatch()..start();
  Cadence cadence = Cadence();
  late final Trial? trial = widget.phoneTest && widget.practice
      ? Trial()
      : null;
  int nextFrame = 0, epoch = 0;
  Future<void>? closing;
  Future<void> flip() async {
    stop();
    if (watch.elapsed == Duration.zero) {
      resetCalibration();
    } else {
      calibration.baseline = null;
    }
    widget.journal.plane = false;
    front = !front;
    await start();
  }

  @override
  void initState() {
    super.initState();
    if (widget.gym) {
      switchMode(0);
      ready.seconds = 5;
    }
    if (checkpoint != null) {
      sets = checkpoint!.done.length;
      achieved.addAll(checkpoint!.done);
      ready.seconds = 3;
      final seconds = checkpoint!.remaining(
        DateTime.now().millisecondsSinceEpoch,
      );
      if (seconds > 0) {
        resting = true;
        rest.start(frameClock.elapsedMilliseconds, overrideSeconds: seconds);
      }
    }
    if (planned) loadStep();
    if (widget.practice) {
      final reference = widget.reference;
      if (reference != null) {
        coach = Coach(
          Variation.values.firstWhere(
            (v) => v.title == reference.key.variation,
            orElse: () => Variation.standard,
          ),
        );
      }
      goal = trial != null
          ? 0
          : widget.lift!.timed
          ? 10
          : 3;
      ready.seconds = 3;
      switchMode(2);
    }
    voice.prepare().then((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (resting &&
          planned &&
          !complete &&
          rest.takePreview(frameClock.elapsedMilliseconds) &&
          previewEnabled &&
          !widget.journal.quiet &&
          !saving &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          ModalRoute.isCurrentOf(context) == true) {
        unawaited(voice.say(widget.plan[sets].spokenPreview));
      }
      if (resting &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          rest.takeAlert(frameClock.elapsedMilliseconds)) {
        if (haptics) {
          pulse(context, confirm: true);
        }
        if (repeatEnabled &&
            samePair(sets) &&
            !saving &&
            ModalRoute.isCurrentOf(context) == true) {
          nextSet(automatic: true);
          unawaited(voice.say('Rest complete. Get in position.'));
        } else {
          repeatEnabled = false;
          unawaited(voice.say('Rest timer complete.'));
        }
      }
      if (trial != null &&
          watch.isRunning &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(trial!.device.poll(frameClock.elapsedMilliseconds));
      }
      if (watch.isRunning || resting) setState(() {});
    });
    if (!resting) start();
  }

  String? lastView;
  bool mixedView = false;
  void stop({bool reviewing = false}) {
    widget.custom?.gap();
    widget.custom?.running = false;
    ready.cancel();
    generation++;
    busy = false;
    nextFrame = 0;
    cadence.visibility(true);
    if (!reviewing && watch.isRunning) trial?.device.interrupt();
    watch.stop();
    counter.interrupt();
    bio.gap();
    loadingModel.gap();
    stability.gap();
    clearCue();
    if (watch.elapsed == Duration.zero) resetCalibration();
    expiry.cancel();
    lostSince = null;
    previous = null;
    viewCheck.reset();
    pose = null;
    if (camera != null) closing = camera!.dispose();
    camera = null;
    engine?.close();
    engine = null;
  }

  @override
  void dispose() {
    widget.journal.plane = false;
    WidgetsBinding.instance.removeObserver(this);
    timer.cancel();
    trial?.device.closed = true;
    stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && repeatEnabled) {
      if (ready.armed) ready.cancel();
      setState(() => repeatEnabled = false);
    }
    if (resting || saving) return;
    if (state != AppLifecycleState.resumed && !loading) {
      stop();
      setState(() => error = 'Workout paused. Resume when ready.');
    } else if (state == AppLifecycleState.paused && loading) {
      stop();
      setState(() {
        loading = false;
        error = 'Camera paused.';
      });
    }
  }

  Future<void> start() async {
    final token = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await closing;
      if (token != generation) return;
      final devices = await availableCameras();
      if (token != generation) return;
      if (devices.isEmpty) throw CameraException("NoCamera", "No camera");
      final direction = front
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final device = devices.firstWhere(
        (d) => d.lensDirection == direction,
        orElse: () => devices.first,
      );
      front = device.lensDirection == CameraLensDirection.front;
      canFlip =
          devices.any((d) => d.lensDirection == CameraLensDirection.front) &&
          devices.any((d) => d.lensDirection == CameraLensDirection.back);
      final c = CameraController(
        device,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );
      camera = c;
      await c.initialize();
      if (token != generation) return;
      final model = await PoseEngine.open();
      if (token != generation) {
        model.close();
        return;
      }
      engine = model;
      await c.startImageStream((frame) async {
        if (busy ||
            token != generation ||
            frameClock.elapsedMilliseconds < nextFrame) {
          return;
        }
        nextFrame =
            frameClock.elapsedMilliseconds + cadence.interval(watch.isRunning);
        final cycle = epoch;
        busy = true;
        try {
          final orientation = c.value.deviceOrientation;
          final offset = switch (orientation) {
            DeviceOrientation.portraitUp => 0,
            DeviceOrientation.landscapeLeft => 90,
            DeviceOrientation.portraitDown => 180,
            DeviceOrientation.landscapeRight => 270,
          };
          final rotation = Platform.isIOS
              ? 0
              : (device.sensorOrientation +
                        (device.lensDirection == CameraLensDirection.front
                            ? offset
                            : -offset)) %
                    360;
          final captureMs = frameClock.elapsedMilliseconds;
          final measuring = watch.isRunning;
          final points = await model.run(frame, rotation);
          if (token == generation && cycle == epoch) {
            setState(() {
              if (measuring && watch.isRunning) {
                final elapsed = frameClock.elapsedMilliseconds - captureMs;
                cadence.add(elapsed);
                trial?.observe(
                  latency: elapsed,
                  points: points,
                  exercise: widget.lift!,
                  front: front,
                  rotation: rotation,
                );
              }
              previous =
                  captureMs - lastSample < 200 &&
                      lastRotation == rotation &&
                      previousAspect == points.aspect
                  ? pose
                  : null;
              lastSample = captureMs;
              expiry.refresh(() {
                if (mounted && token == generation && cycle == epoch) {
                  setState(() {
                    ready.reset();
                    viewCheck.reset();
                    widget.custom?.gap();
                    pose = null;
                    previous = null;
                    counter.interrupt();
                    stability.gap();
                    loadingModel.gap();
                    bio.gap();
                    clearCue();
                  });
                }
              });
              if (frameClock.elapsedMilliseconds - captureMs > 300 ||
                  orientation != c.value.deviceOrientation) {
                previous = null;
                ready.reset();
                viewCheck.reset();
                widget.custom?.gap();
                pose = null;
                counter.interrupt();
                stability.gap();
                loadingModel.gap();
                bio.gap();
                clearCue();
                return;
              }
              cadence.visibility(points.visible);
              pose = points;
              if (lastRotation != null &&
                  (lastRotation != rotation ||
                      previousAspect != points.aspect)) {
                if (watch.isRunning) mixedView = true;
                ready.reset();
                viewCheck.reset();
                calibration.baseline = null;
                calibration.samples.clear();
                widget.journal.plane = false;
                bio.gap();
                loadingModel.gap();
                stability.gap();
                clearCue();
                counter.interrupt();
              }
              if (widget.custom case final trial?) {
                if (lastRotation != rotation ||
                    previousAspect != points.aspect) {
                  trial.gap();
                }
                lastRotation = rotation;
                previousAspect = points.aspect;
                trial.observe(points, captureMs);
                return;
              }
              viewCheck.observe(points, captureMs);
              final suggestion = viewCheck.advice(counter.selected);
              if (ready.armed &&
                  suggestion != null &&
                  points.guidance == 'Body in view' &&
                  (ready.remaining ?? ready.seconds) >= 5 &&
                  captureMs >= nextPrompt &&
                  ready.seconds >= 5) {
                nextPrompt = captureMs + 15000;
                unawaited(voice.say(suggestion.split(".").first));
              }
              lastRotation = rotation;
              previousAspect = points.aspect;
              if (watch.elapsed == Duration.zero && !watch.isRunning) {
                calibration.add(points);
              }
              if (ready.armed) {
                final before = ready.remaining;
                if (ready.observe(points, captureMs, counter.manual)) {
                  if (haptics) {
                    pulse(context, confirm: true);
                  }
                  watch.start();
                  if (trial != null) {
                    unawaited(
                      trial!.device.poll(frameClock.elapsedMilliseconds),
                    );
                  }
                  unawaited(voice.say('Start'));
                } else if (ready.remaining != before &&
                    ready.remaining != null &&
                    ready.remaining! <= 3) {
                  unawaited(voice.say(ready.remaining.toString()));
                }
                return;
              }
              if (watch.isRunning) {
                if (lastView != null &&
                    viewCheck.current != null &&
                    lastView != viewCheck.current) {
                  mixedView = true;
                }
                lastView ??= viewCheck.current;
                final prior = counter.reps;
                final setMs = watch.elapsedMilliseconds;
                counter.update(points, setMs);
                if (haptics && counter.reps > prior) pulse(context);
                bio.add(points, captureMs, counter.reps);
                stability.add(
                  points,
                  captureMs,
                  counter.selected,
                  counter.reps,
                );
                final cue = updateCoach(points, captureMs);
                signals.add(
                  points,
                  setMs,
                  counter.selected,
                  counter.phase,
                  loadingModel.retain,
                  cue == null ? null : coach.current,
                  coach.reliable,
                );
                final pace = counter.reps > prior && cue == null
                    ? checkPace(captureMs, setMs)
                    : null;
                counter.noteCue(setMs, cue ?? pace);
                loadingModel.add(
                  points,
                  captureMs,
                  counter.selected,
                  inputs,
                  cue: cue,
                  reps: counter.reps,
                );
                if (goal > 0 &&
                    counter.selected != null &&
                    seconds >= 1 &&
                    (counter.selected!.timed ? seconds : counter.reps) >=
                        goal) {
                  scheduleMicrotask(() {
                    if (mounted &&
                        watch.isRunning &&
                        cycle == epoch &&
                        token == generation) {
                      unawaited(save());
                    }
                  });
                }
              }
            });
          }
        } catch (_) {
          if (token == generation) {
            stop();
            setState(
              () => error =
                  'Tracking interrupted. Retry in portrait orientation.',
            );
          }
        } finally {
          if (token == generation) busy = false;
        }
      });
      if (token == generation) setState(() => loading = false);
    } catch (e) {
      if (token == generation) {
        stop();
        setState(() {
          loading = false;
          error = e is CameraException
              ? cameraError(e.code)
              : 'Could not start the camera or pose model.';
        });
      }
    }
  }

  Future<void> save() async {
    if (saving || counter.selected == null || seconds < 1) return;
    stop(reviewing: true);
    setState(() => saving = true);
    try {
      if (trial != null) {
        await trial!.device.poll(
          frameClock.elapsedMilliseconds,
          finalReading: true,
        );
        if (!mounted) return;
        trial!.device.closed = true;
      }
      final restForSet = planned ? widget.plan[sets].restAfter : null;
      kept = false;
      savedReport = snapshot();
      final reference = widget.reference;
      if (reference != null) {
        practiceResult = profilesFor(
          widget.lift!,
          DateTime.now(),
          savedReport,
        ).where((p) => p.key == reference.key).firstOrNull;
      }
      if (widget.practice) {
        savedReport!["observedSeconds"] = seconds;
      }
      if (!widget.practice) {
        await restWrites;
        if (!mounted) return;
        await widget.journal.save(
          (
            lift: counter.selected!,
            seconds: seconds,
            reps: counter.reps,
            time: DateTime.now(),
          ),
          metrics: savedReport,
          expected: checkpoint,
          restSeconds: restForSet ?? rest.seconds,
        );
        if (checkpoint != null) checkpoint = widget.journal.pending;
      }
      if (!mounted) return;
      if (haptics) {
        pulse(context, confirm: true);
      }
      unawaited(
        voice.say(
          widget.practice
              ? 'Practice complete. Review the movement report.'
              : counter.selected!.timed
              ? 'Set saved. $seconds seconds. Rest.'
              : 'Set saved. ${counter.reps} full, ${counter.incomplete} partial. Rest.',
        ),
      );
      setState(() {
        if (planned) {
          achieved.add(counter.selected!.timed ? seconds : counter.reps);
        }
        sets++;
        if (!samePair(sets)) repeatEnabled = false;
        saving = false;
        resting = true;
        if (!complete) {
          rest.start(
            frameClock.elapsedMilliseconds,
            overrideSeconds: restForSet,
          );
        }
        milestones = Milestones();
        counter = ExerciseEngine(counter.manual);
        coach = Coach(coach.variation);
        performance = Performance();
        watch.reset();
        lastView = null;
        mixedView = false;
        cadence = Cadence();
        stability = StabilityEngine();
        loadingModel = LoadEngine(retain: loadingModel.retain);
        signals = PoseLog();
        widget.journal.plane = false;
        resetCalibration();
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Save failed. Retry saving your set.';
        });
      }
    }
  }

  Future<void> chooseExercise() async {
    pulse(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .78,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
          children: [
            Text('Tracking mode', style: Theme.of(ctx).textTheme.headlineSmall),
            for (final l in <Lift?>[null, ...Lift.values])
              ListTile(
                title: Text(l?.title ?? 'Automatic recognition'),
                subtitle: l == null ? null : Text(l.view),
                selected: counter.manual == l,
                leading: Icon(
                  l == null
                      ? Icons.auto_awesome_outlined
                      : Icons.fitness_center_rounded,
                ),
                trailing: counter.manual == l
                    ? const Icon(Icons.check_circle)
                    : null,
                onTap: () => Navigator.pop(ctx, l?.name ?? 'auto'),
              ),
          ],
        ),
      ),
    );
    if (!mounted ||
        choice == null ||
        saving ||
        choice == (counter.manual?.name ?? 'auto')) {
      return;
    }
    setState(() {
      epoch++;
      if (loadingModel.set != null) {
        loadingModel = LoadEngine(retain: loadingModel.retain);
        signals = PoseLog();
      }
      stability = StabilityEngine();
      clearCue();
      coach = Coach(coach.variation);
      performance = Performance();
      milestones = Milestones();
      counter.choose(choice == 'auto' ? null : Lift.values.byName(choice));
    });
  }

  String technicalReadout() {
    final test = trial;
    if (test != null) {
      final device = test.device;
      final remaining = (60 - watch.elapsed.inSeconds).clamp(0, 60);
      return 'Usable ${test.either}/${test.cadence.samples} · ${device.problem ?? (remaining > 0 ? "Battery check in ${remaining}s" : "Review for battery result")}';
    }
    final last = counter.details[counter.selected]?[counter.reps.toString()];
    final gap = stability.signals.containsKey(PatternFlag.difference);
    return [
      if (last != null)
        'Last full · ${last["range"]!.round()}° · ${last["duration"]!.toStringAsFixed(1)} s',
      if (gap) 'Side difference flagged',
      if (last == null) counter.selected!.view,
    ].join(' · ');
  }

  void inspectTracking() {
    pulse(context);
    final timing = cadence.report();
    final p = pose, load = loadingModel.set;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tracking snapshot',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Text(
                p == null
                    ? 'Waiting for a camera frame'
                    : '${p.count}/33 landmarks visible   ·   ${p.lighting}',
              ),
              const Text(
                'Mint dots indicate at least 75% confidence. Amber indicates 45–74%.',
              ),
              const Divider(height: 30),
              if (timing != null)
                Text(timingText(timing))
              else
                const Text(
                  'Processing times appear after eight active frames.',
                ),
              const SizedBox(height: 12),
              Text(
                calibration.ready
                    ? 'Calibrated'
                    : 'Optional calibration   ·   ${calibration.samples.length}/15 samples',
              ),
              if (!calibration.ready)
                const Text('Stand tall with your arms down before starting.'),
              if (counter.degrees != null)
                Text('Joint angle   ·   ${counter.degrees!.round()}°'),
              if (counter.manual == null)
                Text(
                  'Exercise match   ·   ${(counter.confidence * 100).round()}%',
                ),
              const Divider(height: 30),
              Text(
                'Stability   ·   ${stability.score?.round() ?? "—"} / 100 (experimental)',
              ),
              Text(stability.status),
              Text(
                load?.current == null
                    ? 'Muscle demand unavailable. Check resistance and visibility.'
                    : 'Estimated demand   ·   ${load!.current!.round()}/100   ·   ${load.seconds.toStringAsFixed(1)} s',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Back to camera'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.custom case final session?) {
      final d = session.d;
      return Scaffold(
        backgroundColor: midnight,
        appBar: AppBar(
          title: Text(d.name),
          actions: [
            if (canFlip && !session.running)
              IconButton(
                onPressed: loading ? null : flip,
                icon: const Icon(Icons.cameraswitch),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: error != null
                      ? TextButton(
                          onPressed: start,
                          child: Text('Retry · $error'),
                        )
                      : loading || camera == null
                      ? const CircularProgressIndicator()
                      : CameraPreview(
                          camera!,
                          child: pose == null ? null : layers(pose!, false),
                        ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Text(
                        'Experimental · ${d.side == 0 ? "Left" : "Right"} ${d.axis.title}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      Text(
                        '${session.angle?.round() ?? "—"}°   /   ${session.result} ${d.hold ? "s" : "reps"}',
                        style: const TextStyle(
                          color: mint,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        session.guide,
                        style: const TextStyle(color: Colors.white),
                      ),
                      Text(
                        'Start ${d.start}° · End ${d.end}° · ±9°',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      Wrap(
                        spacing: 12,
                        children: [
                          FilledButton(
                            onPressed: session.running || session.angle != null
                                ? () => setState(() {
                                    session.running = !session.running;
                                    session.gap();
                                  })
                                : null,
                            child: Text(
                              session.running ? 'Pause' : 'Start trial',
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: session.samples.isEmpty
                                ? null
                                : () => Navigator.pop(context, session),
                            child: const Text('Review trial'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final active = watch.isRunning;
    final view = counter.selected?.view ?? 'Keep hands and feet in view';
    if (resting) {
      final left = rest.remaining(frameClock.elapsedMilliseconds);
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.practice ? 'Practice review' : 'Set $sets saved'),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.reference case final reference?)
                    reviewReference(reference),
                  if (trial != null && savedReport != null)
                    TrialReview(trial!, widget.lift!, savedReport!),
                  if (planned) ...[
                    Text(
                      complete
                          ? 'Routine finished'
                          : 'Set $sets of ${widget.plan.length}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: LinearProgressIndicator(
                        value: sets / widget.plan.length,
                      ),
                    ),
                    if (!complete) SetPreview(widget.plan, achieved),
                    if (complete)
                      for (int i = 0; i < achieved.length; i++)
                        ListTile(
                          title: Text(widget.plan[i].lift.title),
                          subtitle: Text(
                            '${achieved[i]} / ${widget.plan[i].target} ${widget.plan[i].unit}',
                          ),
                          leading: Icon(
                            achieved[i] >= widget.plan[i].target
                                ? Icons.check_circle_outline
                                : Icons.remove_circle_outline,
                          ),
                        ),
                  ],
                  if (!complete) ...[
                    Text(
                      left > 0 ? 'Rest' : 'Ready for another set?',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 26),
                    SizedBox.square(
                      dimension: 196,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: CircularProgressIndicator(
                              value: (left / rest.span).clamp(0.0, 1.0),
                              strokeWidth: 10,
                              strokeCap: StrokeCap.round,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                              semanticsLabel: 'Remaining rest · $left seconds',
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                clock(left),
                                style: Theme.of(context).textTheme.displayLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final n in [30, 60, 90, 120])
                          ChoiceChip(
                            label: Text('${n}s'),
                            selected: rest.interval == n,
                            onSelected: (_) => setState(() {
                              pulse(context);
                              voice.stop();
                              rest.seconds = n;
                              rest.start(frameClock.elapsedMilliseconds);
                              rememberRest();
                            }),
                          ),
                      ],
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      children: [
                        OutlinedButton(
                          onPressed: left == 0
                              ? null
                              : () => setState(() {
                                  voice.stop();
                                  rest.adjust(
                                    frameClock.elapsedMilliseconds,
                                    -15,
                                  );
                                  rememberRest();
                                }),
                          child: const Text('−15 s'),
                        ),
                        OutlinedButton(
                          onPressed: planned && left > 3570
                              ? null
                              : () => setState(() {
                                  voice.stop();
                                  rest.adjust(
                                    frameClock.elapsedMilliseconds,
                                    30,
                                  );
                                  rememberRest();
                                }),
                          child: const Text('+30 s'),
                        ),
                      ],
                    ),
                    const Text('Adjust this rest only'),
                    if (planned && left > 10)
                      FilterChip(
                        avatar: const Icon(Icons.record_voice_over_outlined),
                        label: const Text('Announce next set'),
                        selected: previewEnabled,
                        onSelected:
                            voice.enabled &&
                                voice.ready &&
                                !widget.journal.quiet
                            ? (v) => setState(() => previewEnabled = v)
                            : null,
                      ),
                    if (left > 0 && samePair(sets))
                      repeatControl((v) => setState(() => repeatEnabled = v)),
                  ],
                  const SizedBox(height: 12),
                  if (savedReport != null &&
                      savedReport!['fullReps'] + savedReport!['partialReps'] >
                          0)
                    Text(
                      "${savedReport!['fullReps']} full  ·  ${savedReport!['partialReps']} partial",
                    ),
                  if (widget.practice && trial == null && savedReport != null)
                    TextButton(
                      onPressed: kept ? null : keepPractice,
                      child: Text(
                        kept
                            ? 'Practice summary saved'
                            : 'Save counts to Passport only',
                      ),
                    ),
                  if (savedReport != null)
                    TextButton.icon(
                      onPressed: () {
                        setState(() => repeatEnabled = false);
                        showMetrics(context, savedReport!);
                      },
                      icon: const Icon(Icons.insights),
                      label: const Text('Movement report'),
                    ),
                  const SizedBox(height: 24),
                  if (!complete)
                    FilledButton(
                      onPressed: nextSet,
                      child: Text(
                        left > 0 ? 'Skip rest & continue' : 'Next set',
                      ),
                    ),
                  TextButton(
                    onPressed: () async {
                      repeatEnabled = false;
                      if (planned) {
                        final journal = widget.journal;
                        await restWrites;
                        await journal.endRoutine(workoutId);
                      }
                      if (context.mounted) Navigator.pop(context, true);
                    },
                    child: Text(
                      widget.reference != null
                          ? 'Back to studio'
                          : widget.practice
                          ? 'Back to lab'
                          : 'Finish workout',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return PopScope(
      canPop: !saving && watch.elapsed.inSeconds == 0,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || saving) return;
        ready.cancel();
        if (watch.isRunning) trial?.device.interrupt();
        watch.stop();
        counter.interrupt();
        bio.gap();
        loadingModel.gap();
        stability.gap();
        clearCue();
        setState(() {});
        final discard = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Discard set?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Keep'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (discard == true && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: midnight,
        appBar: AppBar(
          actionsIconTheme: const IconThemeData(color: Colors.white),
          backgroundColor: midnight,
          foregroundColor: Colors.white,
          titleSpacing: 0,
          leadingWidth: 44,
          title: TextButton(
            onPressed: saving || ready.armed || planned || widget.practice
                ? null
                : chooseExercise,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: EdgeInsets.zero,
            ),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    counter.selected?.title ?? 'Auto',
                    semanticsLabel:
                        'Change exercise, ${counter.selected?.title ?? 'Automatic'}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.expand_more, size: 18),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Camera layers and goal',
              icon: const Icon(Icons.layers_outlined),
              onPressed: ready.armed ? null : options,
            ),
            IconButton(
              tooltip: showAtlas ? 'Show camera' : 'Show live muscle map',
              onPressed: () => setState(() => showAtlas = !showAtlas),
              icon: Icon(showAtlas ? Icons.videocam : Icons.view_in_ar),
            ),
            IconButton(
              onPressed: saving || ready.armed ? null : details,
              tooltip: watch.elapsed == Duration.zero
                  ? 'Body & resistance'
                  : 'Pause and view report',
              icon: Icon(
                watch.elapsed == Duration.zero
                    ? Icons.straighten
                    : Icons.insights,
              ),
            ),
            if (canFlip && camera != null)
              IconButton(
                tooltip: front ? 'Use rear camera' : 'Use front camera',
                onPressed: loading || saving ? null : flip,
                icon: const Icon(Icons.cameraswitch_outlined),
              ),
          ],
        ),
        body: SafeArea(
          child: WorkoutDeck(
            saveLabel: widget.practice ? 'Review' : 'Save set',
            focus: display == 0,
            focusInfo:
                'Set ${sets + 1}${planned ? " / ${widget.plan.length}" : ""}${goal > 0 ? " · Goal $goal" : ""}${planned && sets + 1 < widget.plan.length ? " · Next ${widget.plan[sets + 1].lift.title}" : ""}',
            rhythm:
                guides &&
                    active &&
                    counter.selected?.timed == false &&
                    (counter.events[counter.selected]?.isNotEmpty ?? false)
                ? RhythmStrip(
                    counter.events[counter.selected]!,
                    tempo,
                    lowering,
                  )
                : null,
            goal: goal,
            elapsedHold: counter.holdMs ~/ 1000,
            coach: !guides
                ? IconButton(
                    onPressed: () => setState(voice.toggle),
                    tooltip: "Voice coaching",
                    icon: Icon(
                      voice.enabled ? Icons.volume_up : Icons.volume_off,
                      color: Colors.white,
                    ),
                  )
                : CoachBar(
                    coach,
                    voice,
                    active: active,
                    caption: active && coach.current != null
                        ? caption(coach.current!)
                        : null,
                    onToggle: () => setState(voice.toggle),
                    onVariation:
                        widget.reference == null &&
                            watch.elapsed == Duration.zero &&
                            !active
                        ? (v) => setState(() => coach = Coach(v))
                        : null,
                  ),
            preview: loading || saving
                ? const CircularProgressIndicator(color: mint)
                : error != null
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: SingleChildScrollView(
                      child: Text(
                        error!,
                        style: const TextStyle(color: Colors.white),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : showAtlas
                ? LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      child: SizedBox(
                        height: box.maxHeight.clamp(470.0, double.infinity),
                        child: Body(
                          counter.selected,
                          twin: widget.journal.twin,
                          guide: false,
                          frame: active ? loadingModel.tape.live : null,
                        ),
                      ),
                    ),
                  )
                : CameraPreview(
                    key: previewKey,
                    camera!,
                    child: pose == null ? null : layers(pose!, active),
                  ),
            reps: counter.reps,
            set: sets + 1,
            time: clock(seconds),
            hold: counter.selected == Lift.plank,
            angle: counter.degrees == null
                ? null
                : '${counter.degrees!.round()}°',
            recording: active,
            inspect: ready.armed ? () {} : inspectTracking,
            status: error != null
                ? 'Tracking paused'
                : loading
                ? 'Preparing camera…'
                : ready.armed
                ? (ready.remaining == null
                      ? 'Waiting for a clear view'
                      : 'Starting in ${ready.remaining}…')
                : active
                ? counter.phase
                : watch.elapsed == Duration.zero
                ? 'Ready to start'
                : 'Paused',
            guidance: display == 0 && active && guides && coach.current != null
                ? caption(coach.current!)
                : error != null
                ? 'Check camera access'
                : pose != null && pose!.guidance != 'Body in view'
                ? pose!.guidance
                : pose != null && pose!.lighting != 'Light OK'
                ? pose!.lighting
                : guides && !active && viewCheck.current != null
                ? 'Estimated view · ${viewCheck.current} · ${viewCheck.advice(counter.selected) ?? view}'
                : guides && active && stability.flagged.isNotEmpty
                ? stability.status
                : guides &&
                      active &&
                      coach.current == null &&
                      coach.reliable &&
                      frameClock.elapsedMilliseconds < paceUntil &&
                      paceLabel != null
                ? paceLabel!
                : active && display == 2 && counter.selected != null
                ? technicalReadout()
                : display == 0
                ? (active ? counter.phase : 'Ready')
                : active && counter.manual == null
                ? 'Match ${(counter.confidence * 100).round()}%   ·   ${pose?.lighting ?? view}'
                : view,
            action: error != null
                ? 'Retry'
                : ready.armed
                ? 'Cancel'
                : active
                ? 'Pause'
                : watch.elapsed == Duration.zero
                ? 'Start'
                : 'Resume',
            toggle: loading || saving
                ? null
                : error != null
                ? start
                : () {
                    if (haptics) {
                      pulse(context, confirm: true);
                    }
                    setState(() {
                      epoch++;
                      if (active) {
                        if (watch.isRunning) trial?.device.interrupt();
                        watch.stop();
                        counter.interrupt();
                        bio.gap();
                        loadingModel.gap();
                        stability.gap();
                        clearCue();
                      } else if (ready.armed) {
                        repeatEnabled = false;
                        ready.cancel();
                        voice.stop();
                      } else if (ready.seconds > 0) {
                        ready.arm();
                      } else {
                        watch.start();
                        if (trial != null) {
                          unawaited(
                            trial!.device.poll(frameClock.elapsedMilliseconds),
                          );
                        }
                      }
                    });
                  },
            save:
                ready.armed || saving || seconds < 1 || counter.selected == null
                ? null
                : save,
          ),
        ),
      ),
    );
  }
}
