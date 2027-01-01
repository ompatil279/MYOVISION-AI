import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/attempts.dart';

import 'tempo_test.dart' show row;

void main() {
  testWidgets('jump into a streak without any pose recording', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 800);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Attempts({
              'eventVersion': 1,
              'tempoSeconds': 3,
              'events': [
                for (int i = 1; i <= 9; i++)
                  {...row(i <= 6 ? 4000 : 3000), 'rep': i},
              ],
            }),
          ),
        ),
      ),
    );
    expect(find.text('4.00 s'), findsOneWidget);
    expect(find.text('-1.00 s'), findsOneWidget);
    await t.tap(find.text('Review best streak · 3 reps'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rep 9'));
    await t.pumpAndSettle();
    expect(find.text('R9').hitTestable(), findsOneWidget);
    expect(find.textContaining('Attempt 9 ·'), findsOneWidget);
    expect(find.text('Replay this rep'), findsNothing);
  });
}
