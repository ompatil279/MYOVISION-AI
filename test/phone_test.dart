import 'recognition_test.dart' show sample;

import 'package:myovision/vision/tracking.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/phone_test.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'per-side coverage rejects missing links, poor light and late frames',
    () {
      final t = Trial();
      final arm = sample(Lift.curl, false);
      final legs = sample(Lift.squat, false);
      void add(Tracking points, [int ms = 20]) => t.observe(
        latency: ms,
        points: points,
        exercise: Lift.curl,
        front: true,
        rotation: 0,
      );
      add(arm);
      add(Tracking(arm.joints, 1, 12));
      add(arm, 301);
      final missing = [...arm.joints]..[15] = legs.joints[0];
      add(Tracking(missing, 1, 120));
      final bilateral = [...arm.joints];
      for (final i in [11, 13, 15, 23]) {
        bilateral[i + 1] = bilateral[i];
      }
      add(Tracking(bilateral, 1, 120), 300);
      expect(t.visible, 4);
      expect(t.poorLight, 1);
      expect([t.left, t.right, t.both, t.either], [2, 1, 1, 2]);
      final csv = t.csv(Lift.curl, {}, null, null);
      expect(csv, contains('phone-test-v2'));
      expect(csv, contains('both_usable'));
      expect(csv, contains('needs 60 s unplugged'));
    },
  );

  testWidgets(
    'stale or missing torso excluded and independent counts remain separate',
    (t) async {
      final trial = Trial();
      for (final latency in [50, 301, 70]) {
        trial.observe(
          latency: latency,
          points: latency != 70
              ? sample(Lift.squat, false)
              : Tracking([], 1, 100),
          exercise: Lift.squat,
          front: true,
          rotation: 90,
        );
      }
      expect(trial.visible, 1);
      expect(trial.cadence.stale, 1);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TrialReview(trial, Lift.squat, const {
                'fullReps': 6,
                'partialReps': 1,
              }),
            ),
          ),
        ),
      );
      await t.enterText(find.byType(TextField).first, '7');
      await t.pump();
      expect(find.textContaining('under by'), findsNothing);
      await t.enterText(find.byType(TextField).last, '0');
      await t.pump();
      expect(find.text('Full · under by 1'), findsOneWidget);
      expect(find.text('Partial · over by 1'), findsOneWidget);
    },
  );
}
