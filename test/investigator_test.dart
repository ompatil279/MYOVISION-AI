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
