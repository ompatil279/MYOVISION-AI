import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/compare.dart';
import 'package:myovision/vision/twin.dart';
import 'package:myovision/vision/motion.dart';

import 'twin_test.dart' show demo;

void main() {
  final l = Lift.lateral;
  final a = PoseClip.read(1, l, demo(1)['heat']);
  final b = PoseClip.read(2, l, demo(2)['heat']);
  test('timeline uses timestamps, rejects short clips and blanks gaps', () {
    final c = a.first;
    expect(c.at(.5)!.time, 1000);
    expect(c.span(Metric.shoulder, 0), isNot('—'));
    final gap = PoseClip('test', [c.frames.first, c.frames.last]);
    expect(gap.at(.5), isNull);
    expect(gap.at(1), c.frames.last);
    expect(
      PoseClip.read(2, l, {
        'lift': 'lateral',
        'clips': {'1': []},
      }),
      isEmpty,
    );
    expect(PoseClip.read(2, Lift.row, demo(1)['heat']), isEmpty);
  });
  testWidgets('compare, pause and change side at phone width', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 700);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Compare(l, Twin.standard, a, b)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Play both'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('1.00 / 2.00 s'), findsNWidgets(2));
    await t.tap(find.byTooltip('Pause both'));
    await t.pump();
    await t.tap(find.text('Right'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Play both'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
