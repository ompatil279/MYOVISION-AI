import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/attempts.dart';

import 'tempo_test.dart' show row;

void main() {
  testWidgets(
    'jump to offscreen splits, wrap, skip weak attempts and inspect partials',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 700);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Attempts({
                'eventVersion': 1,
                'tempoSeconds': 3,
                'loweringSeconds': 2,
                'events': [
                  for (int i = 1; i <= 12; i++)
                    {
                      ...row(i == 2 ? 4000 : 3000),
                      'rep': i,
                      'full': i != 7,
                      'quality': i == 4 ? 0.5 : 0.9,
                      'eccMs': i == 12 || i == 4 ? 1000 : 2000,
                      'conMs': i == 12 || i == 4 || i == 2 ? 2000 : 1000,
                    },
                ],
              }),
            ),
          ),
        ),
      );
      expect(find.textContaining('Lowering · 9/10'), findsOneWidget);
      Future<void> click(String label) async {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }

      const next = 'Next timing miss (2)';
      await click(next);
      expect(find.textContaining('Attempt 2 ·'), findsOneWidget);
      await click(next);
      expect(find.text('R12').hitTestable(), findsOneWidget);
      expect(find.textContaining('Lowering · Faster'), findsOneWidget);
      await click(next);
      expect(find.textContaining('Attempt 2 ·'), findsOneWidget);
      await click('Next partial (1)');
      expect(find.textContaining('Attempt 7 · Partial'), findsOneWidget);
      expect(find.textContaining('Lowering · On pace'), findsNothing);
    },
  );
}
