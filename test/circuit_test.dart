import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/circuit.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  const plan = [
    PlannedSet(Lift.curl, 4),
    PlannedSet(Lift.squat, 5, restAfter: 30),
    PlannedSet(Lift.plank, 20, restAfter: 45),
    PlannedSet(Lift.row, 7),
  ];
  test('repeat only chosen range and change only between-round rests', () {
    final result = expandCircuit(plan, 1, 2, 3, 90);
    expect(result.map((s) => s.target), [4, 5, 20, 5, 20, 5, 20, 7]);
    expect(result.map((s) => s.restAfter), [
      null,
      30,
      90,
      30,
      90,
      30,
      45,
      null,
    ]);
    expect(PlannedSet.decode(PlannedSet.encode(result))[2].unit, 's');
    expect(plan[2].restAfter, 45);
  });
  test('enforce 60-set cap before allocation', () {
    final list = List.filled(30, plan.first);
    expect(expandCircuit(list, 0, 29, 2, null), hasLength(60));
    expect(() => expandCircuit(list, 0, 29, 3, null), throwsArgumentError);
    expect(() => expandCircuit(list, 4, 1, 2, null), throwsArgumentError);
  });
  testWidgets('preview updates on a narrow phone', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: CircuitSheet(plan, 1))),
    );
    await t.tap(find.text('3'));
    await t.pumpAndSettle();
    expect(find.textContaining('10 sets in the routine'), findsOneWidget);
    await t.tap(find.text('90s'));
    await t.pumpAndSettle();
    expect(
      t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '90s')).selected,
      true,
    );
  });
}
