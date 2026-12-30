import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/phone_test.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  testWidgets(
    'stale or missing torso excluded and independent counts remain separate',
    (t) async {
      final trial = Trial();
      for (final latency in [50, 301, 70]) {
        trial.observe(
          latency: latency,
          torso: latency != 70,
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
