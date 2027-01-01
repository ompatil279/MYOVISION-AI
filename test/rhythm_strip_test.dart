import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/rhythm_strip.dart';

import 'tempo_test.dart' show row;

void main() {
  testWidgets('strip limits history and suppresses timing on weak attempts', (
    t,
  ) async {
    Future<void> show(Map last) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 220,
              child: RhythmStrip(
                [
                  {...row(1), 'full': false},
                  ...List.filled(7, row(3000)),
                  last,
                ],
                3,
                0,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show(row(3000));
    expect(find.text('On target · 3.0s'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Partial')), findsNothing);
    await show({...row(2400), 'tracked': false});
    expect(find.text('Unassessed'), findsOneWidget);
    await show({...row(1000), 'full': false});
    expect(find.text('Partial'), findsOneWidget);
  });
}
