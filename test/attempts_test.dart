import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/attempts.dart';

void main() {
  testWidgets('inspect individual angle samples at recorded times', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AngleTrace([
            [0, 145],
            [680, 81],
            [1500, 151],
          ]),
        ),
      ),
    );
    expect(find.textContaining('145° at 0.00 s'), findsOneWidget);
    await t.tap(find.byType(Slider));
    await t.pumpAndSettle();
    expect(find.textContaining('81° at 0.68 s'), findsOneWidget);
  });
  testWidgets(
    'legacy reports stay empty and partial attempts never link to a full clip',
    (t) async {
      Future<void> render(Map data) => t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: Attempts(data))),
        ),
      );
      await render({});
      expect(find.text('Rep timeline'), findsNothing);
      await render({
        'eventVersion': 1,
        'heat': {
          'clips': {'1': []},
        },
        'events': [
          for (final full in [true, false])
            {
              'rep': full ? 1 : null,
              'full': full,
              'ms': 1300,
              'variation': 'Standard',
              'quality': .8,
              'side': 0,
              'tracked': false,
              'cues': [if (!full) 'Steady'],
            },
        ],
      });
      await t.pumpAndSettle();
      expect(find.text('Replay this rep'), findsOneWidget);
      await t.tap(find.text('Part'));
      await t.pumpAndSettle();
      expect(find.text('Steady'), findsOneWidget);
      expect(find.text('Replay this rep'), findsNothing);
      expect(find.textContaining('range unavailable'), findsOneWidget);
    },
  );
}
