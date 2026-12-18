// Diagnostic only. Values cover the whole flutter_tester process.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/atlas.dart';
import 'package:myovision/ui/body.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  testWidgets('Repeated atlas mount, rotate, zoom and dispose', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final atlas = await t.runAsync(() => Atlas.shared);
    expect(atlas, isNotNull);
    final control = Platform.environment['MYOVISION_CONTROL'] == '1';
    final refs = <WeakReference<Object>>[];
    for (int i = 1; i <= 600; i++) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: control
                ? Column(
                    children: [
                      TextButton(onPressed: () {}, child: const Text('Back')),
                      IconButton(
                        onPressed: () {},
                        tooltip: 'Zoom in',
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  )
                : Body(Lift.values[i % Lift.values.length]),
          ),
        ),
      );
      await t.pumpAndSettle();
      refs.add(WeakReference(t.state(find.byType(control ? Scaffold : Body))));
      await t.tap(find.text('Back'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Zoom in'));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (i == 1 || i % 50 == 0) {
        stdout.writeln(
          'cycles=$i reachable=${refs.where((r) => r.target != null).length} rssBytes=${ProcessInfo.currentRss} peakBytes=${ProcessInfo.maxRss}',
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
