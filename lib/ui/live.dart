import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/journal.dart';
import '../vision/motion.dart';
import '../vision/pose.dart';
import 'body.dart';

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
    camera?.dispose();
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
      final devices = await availableCameras();
      if (token != generation) return;
      final direction = widget.journal.front
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final device = devices.firstWhere(
        (d) => d.lensDirection == direction,
        orElse: () => devices.first,
      );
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
        if (busy || token != generation || !watch.isRunning) return;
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
          if (token == generation && watch.isRunning) {
            setState(() => counter.update(points, watch.elapsed));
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
              ? 'Camera unavailable. Check camera access in device settings.'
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
                      : CameraPreview(camera!),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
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
                    Text(
                      active
                          ? (counter.degrees == null
                                ? 'Keep your full body visible, side-on'
                                : '${widget.lift.joint} angle estimate')
                          : 'Use a side view. Frames stay on device.',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: loading || saving
                                ? null
                                : error != null
                                ? start
                                : () => setState(() {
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
