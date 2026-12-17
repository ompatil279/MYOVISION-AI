import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/journal.dart';
import '../vision/motion.dart';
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
  final Lift lift;
  @override
  State<Live> createState() => _LiveState();
}

class _LiveState extends State<Live> with WidgetsBindingObserver {
  CameraController? camera;
  PoseEngine? engine;
  final watch = Stopwatch();
  late final counter = Counter(widget.lift);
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
    front = !front;
    await start();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && watch.isRunning) setState(() {});
    });
    start();
  }

  void stop() {
    generation++;
    watch.stop();
    counter.resetTracking();
    pose = null;
    if (camera != null) closing = camera!.dispose();
    camera = null;
    engine?.close();
    engine = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer.cancel();
    stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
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
          final points = await model.run(frame, rotation);
          if (token == generation && cycle == epoch) {
            setState(() {
              pose = points;
              if (watch.isRunning) {
                if (points.visible) {
                  counter.update(points.movement, watch.elapsed);
                } else {
                  counter.resetTracking();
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
    if (saving) return;
    stop();
    setState(() => saving = true);
    try {
      await widget.journal.save((
        lift: widget.lift,
        seconds: watch.elapsed.inSeconds,
        reps: counter.reps,
        time: DateTime.now(),
      ));
      if (mounted) Navigator.pop(context, true);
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
    return PopScope(
      canPop: !saving && watch.elapsed.inSeconds == 0,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || saving) return;
        watch.stop();
        counter.resetTracking();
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
          title: Text(widget.lift.title),
          actions: [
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
                      '${clock(watch.elapsed.inSeconds)}    •    ${counter.reps} reps    •    ${counter.degrees?.round() ?? "—"}°',
                      style: const TextStyle(
                        fontSize: 21,
                        color: mint,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (pose != null) ...[
                      Text(
                        '${pose!.count}/33 visible   •   ${pose!.lighting}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      Text(
                        pose!.guidance,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (pose!.visible)
                        const Text(
                          'Mint ≥75%   •   Amber 45–74%',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                    ] else if (error == null)
                      const Text(
                        'Use a side view. Frames stay on device.',
                        style: TextStyle(color: Colors.white70),
                      ),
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
                                      counter.resetTracking();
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
                            onPressed: saving || watch.elapsed.inSeconds < 1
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
