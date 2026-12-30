import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/design.dart';

void main() {
  testWidgets('large text choices wrap with selected state and touch targets', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    int index = 0;
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: TrainingSurface(
              StatefulBuilder(
                builder: (_, update) => ModeStrip(
                  const ['Focus', 'Anatomy', 'Technical'],
                  index,
                  (i) => update(() => index = i),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Technical'));
    await t.pumpAndSettle();
    expect(index, 2);
    expect(t.takeException(), isNull);
    expect(
      t.getSize(find.byType(ChoiceChip).first).height,
      greaterThanOrEqualTo(48),
    );
  });
}
