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
  const Live(this.journal, this.lift, {super.key});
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
  Calibration calibration = Calibration();
  late Biomechanics bio = Biomechanics(calibration, widget.journal.height);
  StabilityEngine stability = StabilityEngine();
  final workoutId = DateTime.now().microsecondsSinceEpoch.toString();
  Performance performance = Performance();
  Coach coach = Coach();
  final voice = CoachVoice();
  Timer? stale;
  void clearCue() {
    stale?.cancel();
    coach.gap();
    performance.gap();
    voice.stop();
  }

  void updateCoach(Tracking points, int captureMs) {
    final previous = coach.current;
    if (frameClock.elapsedMilliseconds - captureMs > 300) {
      clearCue();
      return;
    }
    performance.add(
      points,
      captureMs,
      counter.selected,
      stability,
      confidence: counter.manual == null ? counter.confidence : 1.0,
      variation: coach.variation,
    );
    final cue = coach.add(
      points,
      captureMs,
      counter.selected,
      stability,
      recognition: counter.manual == null ? counter.confidence : 1.0,
    );
    if (previous != null && coach.current == null) voice.stop();
    if (cue != null) unawaited(voice.say(cue.tip));
    stale?.cancel();
    if (coach.reliable) {
      stale = Timer(const Duration(milliseconds: 350), () {
        if (mounted) setState(clearCue);
      });
    }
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
  Report? savedReport;
  int? lastRotation;
  double? previousAspect;
  Report snapshot() =>
      bio.report(
          weight: widget.journal.weight,
          resistance: widget.journal.resistance,
        )
        ..['repMetrics'] = counter.details[counter.selected]
        ..['twin'] = widget.journal.twin.encode()
        ..['workout'] = workoutId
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
  bool resting = false;
  int get seconds => counter.selected == Lift.plank
      ? counter.holdMs ~/ 1000
      : watch.elapsed.inSeconds;
  void nextSet() {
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
    voice.prepare().then((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (watch.isRunning || resting)) setState(() {});
    });
    start();
  }

  void stop() {
    generation++;
    watch.stop();
    counter.interrupt();
    bio.gap();
    loadingModel.gap();
    stability.gap();
    clearCue();
    if (watch.elapsed == Duration.zero) resetCalibration();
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
    stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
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
      final devices = await availableCameras();
      if (token != generation) return;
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
            frameClock.elapsedMilliseconds + (watch.isRunning ? 30 : 95);
        final cycle = epoch;
        busy = true;
        try {
          final offset = switch (c.value.deviceOrientation) {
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
          final points = await model.run(frame, rotation);
          if (token == generation && cycle == epoch) {
            setState(() {
              pose = points;
              if (lastRotation != null &&
                  (lastRotation != rotation ||
                      previousAspect != points.aspect)) {
                calibration.baseline = null;
                calibration.samples.clear();
                widget.journal.plane = false;
                bio.gap();
                loadingModel.gap();
                stability.gap();
                clearCue();
                counter.interrupt();
              }
              lastRotation = rotation;
              previousAspect = points.aspect;
              if (watch.elapsed == Duration.zero && !watch.isRunning) {
                calibration.add(points);
              }
              if (watch.isRunning) {
                counter.update(points, watch.elapsedMilliseconds);
                bio.add(points, captureMs, counter.reps);
                stability.add(
                  points,
                  captureMs,
                  counter.selected,
                  counter.reps,
                );
                updateCoach(points, captureMs);
                loadingModel.add(
                  points,
                  captureMs,
                  counter.selected,
                  inputs,
                  reps: counter.reps,
                );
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
          busy = false;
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
    stop();
    setState(() => saving = true);
    try {
      savedReport = snapshot();
      await widget.journal.save((
        lift: counter.selected!,
        seconds: seconds,
        reps: counter.reps,
        time: DateTime.now(),
      ), metrics: savedReport);
      if (!mounted) return;
      setState(() {
        sets++;
        saving = false;
        resting = true;
        rest.start(frameClock.elapsedMilliseconds);
        counter = ExerciseEngine(counter.manual);
        coach = Coach(coach.variation);
        performance = Performance();
        watch.reset();
        stability = StabilityEngine();
        loadingModel = LoadEngine();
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

  @override
  Widget build(BuildContext context) {
    final active = watch.isRunning;
    final view = switch (counter.selected) {
      Lift.lateral || Lift.press || Lift.pull => 'Face the camera',
      null => 'Keep hands and feet in view',
      _ => 'Use a side or diagonal view',
    };
    if (resting) {
      final left = rest.remaining(frameClock.elapsedMilliseconds);
      return Scaffold(
        appBar: AppBar(title: Text('Set $sets saved')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    left > 0 ? 'Rest' : 'Ready for another set?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    clock(left),
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final n in [30, 60, 90, 120])
                        ChoiceChip(
                          label: Text('${n}s'),
                          selected: rest.seconds == n,
                          onSelected: (_) => setState(() {
                            rest.seconds = n;
                            rest.start(frameClock.elapsedMilliseconds);
                          }),
                        ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => showMetrics(context, savedReport!),
                    icon: const Icon(Icons.insights),
                    label: const Text('Movement report'),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: nextSet,
                    child: Text(left > 0 ? 'Skip rest & continue' : 'Next set'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Finish workout'),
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
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              dropdownColor: const Color(0xff17232a),
              style: const TextStyle(color: Colors.white, fontSize: 16),
              value: counter.manual?.name ?? 'auto',
              items: [
                DropdownMenuItem(
                  value: 'auto',
                  child: Text(
                    counter.detected == null
                        ? 'Auto • choose exercise'
                        : 'Auto • ${counter.detected!.title}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final l in Lift.values)
                  DropdownMenuItem(value: l.name, child: Text(l.title)),
              ],
              onChanged: saving
                  ? null
                  : (v) => setState(() {
                      epoch++;
                      if (loadingModel.set != null) loadingModel = LoadEngine();
                      stability = StabilityEngine();
                      clearCue();
                      coach = Coach(coach.variation);
                      performance = Performance();
                      counter.choose(
                        v == 'auto' ? null : Lift.values.byName(v!),
                      );
                    }),
            ),
          ),
          actions: [
            IconButton(
              tooltip: showAtlas ? 'Show camera' : 'Show live muscle map',
              onPressed: () => setState(() => showAtlas = !showAtlas),
              icon: Icon(showAtlas ? Icons.videocam : Icons.view_in_ar),
            ),
            IconButton(
              onPressed: saving ? null : details,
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
          child: Column(
            children: [
              CoachBar(
                coach,
                voice,
                active: active,
                onToggle: () => setState(voice.toggle),
                onVariation: watch.elapsed == Duration.zero && !active
                    ? (v) => setState(() => coach = Coach(v))
                    : null,
              ),
              Expanded(
                child: Center(
                  child: loading || saving
                      ? const CircularProgressIndicator(color: mint)
                      : error != null
                      ? Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            error!,
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : showAtlas
                      ? LayoutBuilder(
                          builder: (context, box) => SingleChildScrollView(
                            child: SizedBox(
                              height: box.maxHeight.clamp(
                                320.0,
                                double.infinity,
                              ),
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
                          camera!,
                          child: pose == null
                              ? null
                              : ClipRect(
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      painter: Skeleton(
                                        pose!,
                                        front && Platform.isAndroid,
                                        stability.flagged,
                                        coach.current?.joints ?? const <int>{},
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    Text(
                      'Set ${sets + 1}  ·  ${clock(seconds)}  ·  ${counter.selected == Lift.plank ? "hold" : "${counter.reps} reps"}${counter.degrees == null ? "" : "  ·  ${counter.degrees!.round()}°"}',
                      style: const TextStyle(
                        fontSize: 21,
                        color: mint,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (error == null)
                      Text(
                        '${counter.manual == null ? "Match ${(counter.confidence * 100).round()}%" : "Manual"}  ·  ${active ? counter.phase : "Press Start to track"}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    if (pose != null) ...[
                      Text(
                        '${pose!.count}/33 visible   •   ${pose!.lighting}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      Text(
                        watch.elapsed == Duration.zero && !active
                            ? (calibration.ready
                                  ? 'Calibrated • $view'
                                  : 'Optional calibration ${calibration.samples.length}/15 • stand tall, arms down')
                            : (pose!.guidance == 'Body in view'
                                  ? view
                                  : pose!.guidance),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (active)
                        Text(
                          'Stability ${stability.score == null ? "—" : "${stability.score!.round()}/100"} · experimental\n${stability.status}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: stability.flagged.isEmpty
                                ? Colors.white
                                : const Color(0xffff9678),
                          ),
                        ),
                      if (active && loadingModel.set?.current != null)
                        Text(
                          'Demand ${loadingModel.set!.current!.round()}/100  ·  ${loadingModel.set!.seconds.toStringAsFixed(1)} s  ·  estimate',
                          style: const TextStyle(color: mint, fontSize: 12),
                        )
                      else if (!active &&
                          watch.elapsed == Duration.zero &&
                          widget.journal.setup == Setup.unknown)
                        const Text(
                          'Use the ruler to set resistance',
                          style: TextStyle(color: mint, fontSize: 12),
                        )
                      else if (pose!.visible)
                        const Text(
                          'Mint ≥75%   •   Amber 45–74%',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                    ] else if (error == null)
                      Text(view, style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: loading || saving
                                ? null
                                : error != null
                                ? start
                                : () => setState(() {
                                    epoch++;
                                    if (active) {
                                      watch.stop();
                                      counter.interrupt();
                                      bio.gap();
                                      loadingModel.gap();
                                      stability.gap();
                                      clearCue();
                                    } else {
                                      watch.start();
                                    }
                                  }),
                            child: Text(
                              error != null
                                  ? 'Retry'
                                  : active
                                  ? 'Pause'
                                  : watch.elapsed == Duration.zero
                                  ? 'Start'
                                  : 'Resume',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: mint,
                              foregroundColor: Colors.black,
                              disabledForegroundColor: Colors.white54,
                              disabledBackgroundColor: Colors.white12,
                            ),
                            onPressed:
                                saving ||
                                    seconds < 1 ||
                                    counter.selected == null
                                ? null
                                : save,
                            child: const Text('Save set'),
                          ),
                        ),
                      ],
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
