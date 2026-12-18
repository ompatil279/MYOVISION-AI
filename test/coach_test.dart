import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/coaching.dart';
import 'package:myovision/vision/coach.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/stability.dart';
import 'package:myovision/vision/tracking.dart';

import 'recognition_test.dart' show sample;

Tracking motion(
  double angle, {
  double drift = 0,
  double quality = .96,
  double light = 125,
  double sway = 0,
}) {
  final a = List<Joint>.filled(33, (x: 0, y: 0, wx: 0, wy: 0, wz: 0, score: 0));
  void put(int i, double x, double y) {
    a[i] = (x: x, y: y, wx: 0, wy: 0, wz: 0, score: quality);
  }

  put(0, .5, .135);
  put(9, .51, .16);
  put(10, .49, .16);
  for (final i in [0, 1]) {
    final sign = i == 0 ? 1 : -1;
    final x = .5 + .095 * sign;
    put(11 + i, x + sway, .235);
    put(23 + i, .5 + .06 * sign, .51);
    put(25 + i, .5 + .07 * sign, .703);
    put(27 + i, .5 + .083 * sign, .892);
    put(29 + i, .5 + .083 * sign, .91);
    put(31 + i, .5 + .117 * sign, .925);
    put(1 + i * 3, .5 + .016 * sign, .119);
    put(2 + i * 3, .5 + .024 * sign, .118);
    put(3 + i * 3, .5 + .032 * sign, .119);
    put(7 + i, .5 + .05 * sign, .13);
    final dx = i == 0 ? drift : -.022;
    final ex = x + dx + sway;
    put(13 + i, ex, .403);
    final rad = sign * (i == 0 ? angle : 155) * pi / 180 - atan2(dx, .168);
    final wx = ex + .144 * sin(rad), wy = .403 - .144 * cos(rad);
    put(15 + i, wx, wy);
    put(17 + i, wx + .025 * sign, wy + .016);
    put(19 + i, wx + .038 * sign, wy);
    put(21 + i, wx + .022 * sign, wy - .014);
  }
  return Tracking(a, .8, light);
}

class Rehearsal {
  Rehearsal([Variation v = Variation.standard]) : coach = Coach(v);
  final Coach coach;
  final stability = StabilityEngine();
  int ms = 0;
  final spoken = <Cue>[];
  void add(Tracking p, {Lift lift = Lift.curl, double match = 1}) {
    ms += 100;
    stability.add(p, ms, lift, 0);
    final tip = coach.add(p, ms, lift, stability, recognition: match);
    if (tip != null) spoken.add(tip);
  }

  void cycle({int steps = 10, double span = 90}) {
    for (int i = 0; i < 4; i++) {
      add(motion(158));
    }
    for (int i = 0; i <= 2 * steps; i++) {
      add(motion(158 - span * (1 - cos(i * pi / steps)) / 2));
    }
    for (int i = 0; i < 4; i++) {
      add(motion(158));
    }
  }

  void baseline() {
    for (int i = 0; i < 3; i++) {
      cycle();
    }
  }

  Tracking drift() {
    late Tracking p;
    for (int i = 0; i < 18; i++) {
      p = motion(150 - 4.5 * i, drift: i * .0065);
      add(p);
    }
    return p;
  }
}

void main() {
  test('smaller elbow excursion stays below the cue threshold', () {
    final r = Rehearsal();
    for (int i = 0; i < 18; i++) {
      r.add(motion(150 - i * 4.5, drift: i * .005));
    }
    expect(r.spoken, isEmpty);
  });
  test(
    'persistent elbow drift issues one specific cue, occlusion cancels it',
    () {
      final r = Rehearsal()..drift();
      expect(r.spoken.single.title, 'Elbow drift');
      expect(r.coach.current!.joints, {13});
      r.add(motion(90, quality: .75));
      expect(r.coach.current, isNull);
      expect(r.coach.reliable, isFalse);
      r.drift();
      expect(r.spoken, hasLength(1));
    },
  );
  test(
    'uncertain matches, dim frames, and missing points never trigger coaching',
    () {
      final r = Rehearsal();
      for (int i = 0; i < 40; i++) {
        r.add(
          motion(120 + 35 * sin(i * .3), drift: .1 * sin(i * .3)),
          match: .72,
        );
      }
      r.add(motion(90, light: 25));
      r.add(Tracking([], 1, 100));
      expect(r.coach.report()['usable'], 0);
      expect(r.spoken, isEmpty);
    },
  );
  test(
    'short returns compared to personal range even without a counted rep',
    () {
      final r = Rehearsal()
        ..baseline()
        ..cycle(span: 56);
      expect(r.spoken.single.title, 'Shorter range');
      expect(r.coach.report()['baseline'], hasLength(1));
      final partial = Rehearsal(Variation.partial)
        ..baseline()
        ..cycle(span: 56);
      expect(partial.spoken, isEmpty);
    },
  );
  test('tempo reference adapts to the individual and respects pauses', () {
    final normal = Rehearsal()
      ..baseline()
      ..cycle(steps: 19);
    expect(normal.spoken.single.title, 'Changing tempo');
    final slow = Rehearsal();
    for (int i = 0; i < 5; i++) {
      slow.cycle(steps: 19);
    }
    expect(slow.spoken, isEmpty);
    final paused = Rehearsal(Variation.paused)
      ..baseline()
      ..cycle(steps: 19);
    expect(paused.spoken, isEmpty);
  });
  test('frontal paired raises compare both arms unless alternating', () {
    for (final variation in [Variation.standard, Variation.alternating]) {
      final r = Rehearsal(variation);
      for (int i = 0; i < 18; i++) {
        final p = motion(155);
        for (int s = 0; s < 2; s++) {
          final h = p.joints[11 + s],
              rad = (s == 0 ? 45 + i * 2.4 : 8) * pi / 180;
          for (int j = 1; j <= 2; j++) {
            p.joints[11 + s + j * 2] = (
              x: h.x + (s == 0 ? 1 : -1) * .15 * j * sin(rad),
              y: h.y + .15 * j * cos(rad),
              wx: 0,
              wy: 0,
              wz: 0,
              score: .96,
            );
          }
        }
        r.add(p, lift: Lift.lateral);
      }
      if (variation == Variation.standard) {
        expect(r.spoken.single.title, 'Uneven movement');
      } else {
        expect(r.spoken, isEmpty);
      }
    }
  });
  test('floor alignment and trunk movement produce different suggestions', () {
    final r = Rehearsal();
    for (int i = 0; i < 20; i++) {
      final p = sample(Lift.plank, false);
      p.joints[23] = (x: .42, y: .5, wx: 0, wy: 0, wz: 0, score: .95);
      r.add(p, lift: Lift.plank);
    }
    expect(r.spoken.single.title, 'Hip alignment');
    r.coach.gap();
    expect(r.coach.current, isNull);
    expect(r.coach.report()['rows'], hasLength(1));
    final torso = Rehearsal();
    for (int i = 0; i < 18; i++) {
      torso.add(motion(140 - i * 4, sway: .105));
    }
    expect(torso.spoken.single.title, 'Torso movement');
  });
  testWidgets('report round trip and mute stop on the native speech channel', (
    t,
  ) async {
    final calls = <String>[];
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(CoachVoice.channel, (
      MethodCall call,
    ) async {
      calls.add(call.method);
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(CoachVoice.channel, null),
    );
    final voice = CoachVoice();
    await voice.prepare();
    final r = Rehearsal()..drift();
    await voice.say(r.spoken.single.tip);
    voice.toggle();
    await voice.say('muted');
    expect(calls, ['prepare', 'say', 'stop']);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: SingleChildScrollView(
              child: TechniqueReport(jsonDecode(jsonEncode(r.coach.report()))),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Elbow drift'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
