import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/ui/set_preview.dart';

void main() {
  testWidgets('queue shows last matching target and new view at large text', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    const plan = [
      PlannedSet(Lift.plank, 20),
      PlannedSet(Lift.plank, 30),
      PlannedSet(Lift.curl, 8),
      PlannedSet(Lift.plank, 45),
      PlannedSet(Lift.squat, 12),
    ];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: const SingleChildScrollView(
              child: SetPreview(plan, [18, 24, 7]),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Last Plank · 24 / 30 s'), findsOneWidget);
    expect(find.text(Lift.plank.view), findsOneWidget);
    expect(find.text(plan.last.description), findsNothing);
    await t.tap(find.text('Later sets (1)'));
    await t.pumpAndSettle();
    expect(find.text(plan.last.description), findsOneWidget);
  });
  testWidgets('first exposure has no invented prior set', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SetPreview([PlannedSet(Lift.curl, 5)], [])),
      ),
    );
    expect(find.textContaining('Last '), findsNothing);
    expect(find.byType(ExpansionTile), findsNothing);
  });
}
