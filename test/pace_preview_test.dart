import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/pace_preview.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  for (final lift in [Lift.squat, Lift.curl]) {
    testWidgets('rehearse ${lift.name} then pause, scrub, finish and reset', (
      t,
    ) async {
      await t.pumpWidget(
        MaterialApp(home: Scaffold(body: PacePreview(lift, 3, 2))),
      );
      await t.tap(find.text('Play timing'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1500));
      final current = lift == Lift.squat ? lift.outward : lift.inward;
      expect(find.text(current), findsOneWidget);
      await t.tap(find.text('Pause timing'));
      await t.pump(const Duration(seconds: 4));
      expect(find.text(current), findsOneWidget);
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      expect(find.text('REP 2 / 3'), findsOneWidget);
      await t.tap(find.text('Play timing'));
      await t.pump();
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(find.text('Complete'), findsOneWidget);
      await t.tap(find.byTooltip('Restart preview'));
      await t.pump();
      expect(find.text('REP 1 / 3'), findsOneWidget);
    });
  }
}
