import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/phase_panel.dart';
import 'package:myovision/ui/attempts.dart';

import 'phase_lens_test.dart' show sample;

void main() {
  testWidgets('pin across selections, suppress opposite side and clear', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final rows = [
      sample(1000),
      sample(1250),
      {...sample(1200), 'side': 1},
    ];
    Future<void> show(int index) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: PhasePanel(rows, index)),
        ),
      ),
    );
    await show(0);
    await t.tap(find.text('Pin for comparison'));
    await t.pumpAndSettle();
    await show(1);
    await t.pumpAndSettle();
    expect(find.text('Pinned 1.00 s · +0.25 s'), findsOneWidget);
    await show(2);
    await t.pumpAndSettle();
    expect(find.textContaining('Choose the same side'), findsOneWidget);
    expect(find.textContaining('Pinned 1.00'), findsNothing);
    await t.tap(find.text('Clear pin'));
    await t.pumpAndSettle();
    expect(find.text('Pin for comparison'), findsOneWidget);
  });

  testWidgets('timeline jumps to sustained change', (t) async {
    final rows = [
      for (final d in [1000, 1000, 1000, 1500, 1600])
        {
          ...sample(d),
          'rep': 1,
          'min': 30,
          'max': 120,
          'range': 90,
          'cues': [],
        },
    ];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Attempts({'eventVersion': 1, 'events': rows}),
          ),
        ),
      ),
    );
    await t.tap(find.text('Next phase change (1)'));
    await t.pumpAndSettle();
    expect(find.text('Lowering 0.55 s longer'), findsOneWidget);
  });
}
