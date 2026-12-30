import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/workout.dart';

void main() {
  testWidgets(
    'switch focus and return without disposing preview or hiding controls',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      addTearDown(t.view.reset);
      final key = GlobalKey();
      Future<void> show(bool focus) async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WorkoutDeck(
                focus: focus,
                preview: StatefulBuilder(
                  key: key,
                  builder: (_, _) => const SizedBox.expand(),
                ),
                coach: const SizedBox(),
                reps: 7,
                set: 1,
                time: '0:11',
                status: 'Moving',
                guidance: 'Keep your upper arm steady.',
                action: 'Pause',
                toggle: () {},
                save: () {},
                inspect: () {},
                recording: true,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('7'), findsOneWidget);
        expect(find.text('Pause').hitTestable(), findsOneWidget);
        expect(find.text('Save set').hitTestable(), findsOneWidget);
      }

      await show(false);
      final old = key.currentState!;
      await show(true);
      expect(key.currentState, same(old));
      await show(false);
      expect(key.currentState, same(old));
    },
  );
}
