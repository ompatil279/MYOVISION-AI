import 'package:myovision/vision/loading.dart';

import 'motion_profile_test.dart' show cycle;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/investigator.dart';
import 'package:myovision/vision/kinematics.dart';
import 'package:myovision/vision/motion.dart';

import 'coach_test.dart' show motion;

Map<String, dynamic> observed({bool consent = true}) {
  final log = PoseLog();
  for (int i = 0; i <= 10; i++) {
    log.add(
      motion(70 + 8.0 * i),
      i * 100,
      Lift.curl,
      i < 5 ? 'Curling' : 'Lowering',
      consent,
      i != 6
          ? null
          : (
              title: 'Elbow drift',
              tip: 'Steady the upper arm',
              joints: {13},
              evidence: 'Left side · repeated across frames',
            ),
      true,
    );
  }
  return {
    'signals': log.report(Lift.curl),
    'events': [
      {'start': 0, 'end': 1000},
    ],
  };
}

void main() {
  testWidgets(
    'different durations synchronize by percentage only for a matched view',
    (t) async {
      Map paired(String view, int step) => {
        ...observed(),
        'eventVersion': 1,
        'view': view,
        'motionSetup': Setup.body.label,
        'events': [
          for (int i = 0; i < 3; i++)
            {
              ...cycle(80, step: step),
              'start': i * step * 4,
              'end': (i + 1) * step * 4,
            },
        ],
      };
      Future<void> show(String view) async {
        await t.pumpWidget(
          MaterialApp(
            home: Investigator(
              paired('Side', 200),
              key: ValueKey(view),
              reference: paired(view, 250),
              lift: Lift.curl,
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await show('Side');
      expect(find.text('Previous'), findsOneWidget);
      t.widget<Slider>(find.byType(Slider)).onChanged!(.5);
      await t.pump();
      expect(find.text('Curling · 0.40 s'), findsOneWidget);
      expect(find.text('Lowering · 0.50 s'), findsOneWidget);
      await show('Diagonal');
      expect(find.text('Previous'), findsNothing);
      expect(find.textContaining('No compatible pose'), findsOneWidget);
    },
  );
  testWidgets('cue seeks synchronized skeleton chart and phase', (t) async {
    await t.pumpWidget(
      MaterialApp(home: Investigator(observed(), lift: Lift.curl)),
    );
    expect(find.textContaining('Curling'), findsOneWidget);
    final cue = find.textContaining('Elbow drift');
    await t.scrollUntilVisible(
      cue,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(cue);
    await t.pumpAndSettle();
    expect(find.textContaining('0.60 s  /  Lowering'), findsOneWidget);
    expect(find.text('Steady the upper arm'), findsOneWidget);
  });
  testWidgets('evidence without a pose is not reconstructed', (t) async {
    await t.pumpWidget(
      MaterialApp(home: Investigator(observed(consent: false))),
    );
    expect(find.textContaining('No saved pose'), findsOneWidget);
    expect(find.textContaining('Left side'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
  });
}
