import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/plan_progress.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/ui/week_plan.dart';

void main() {
  testWidgets('future plans excluded, navigate through New Year and reset', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 710);
    addTearDown(t.view.reset);
    const steps = [PlannedSet(Lift.squat, 5)];
    final now = DateTime(2026, 12, 31);
    final days = compareSchedule(
      {
        now: steps,
        DateTime(2027, 1, 1): steps,
        DateTime(2027, 1, 4): [...steps, ...steps],
      },
      [(time: now, lift: Lift.squat, reps: 5, seconds: 20)],
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: WeekPlan(days, now))),
      ),
    );
    expect(find.text('1 of 1 targets met'), findsOneWidget);
    expect(find.textContaining('1 upcoming'), findsOneWidget);
    await t.tap(find.byTooltip('Next week'));
    await t.pumpAndSettle();
    expect(find.text('No targets due'), findsOneWidget);
    expect(find.textContaining('2 upcoming'), findsOneWidget);
    await t.tap(find.text('Back to this week'));
    await t.pumpAndSettle();
    expect(find.text('1 of 1 targets met'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
