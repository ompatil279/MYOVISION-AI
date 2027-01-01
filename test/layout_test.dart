import 'package:myovision/ui/rhythm_strip.dart';

import 'tempo_test.dart' show row;
import 'test_vault.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/workout.dart';
import 'package:myovision/ui/design.dart';
import 'package:myovision/ui/coaching.dart';
import 'package:myovision/vision/coach.dart';
import 'package:myovision/ui/analytics.dart';
import 'package:myovision/ui/shell.dart';
import 'package:myovision/data/journal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'analytics_test.dart' show example, today, entry;

void main() {
  sqfliteFfiInit();
  for (final (w, h, scale) in [
    (320, 568, 1.0),
    (390, 844, 1.4),
    (844, 390, 1.0),
    (1024, 768, 1.0),
    (360, 740, 2.0),
  ]) {
    testWidgets('Workout actions stay reachable at $w x $h scale $scale', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w.toDouble(), h.toDouble());
      addTearDown(t.view.reset);
      final j = (await t.runAsync(
        () => Journal.open(
          protection: const TestVault(),
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
        ),
      ))!;
      await t.runAsync(() => j.save(entry(0)));
      addTearDown(j.db.close);
      Widget app(Widget child, Brightness mode) => MaterialApp(
        theme: fitnessTheme(mode),
        builder: (ctx, content) => MediaQuery(
          data: MediaQuery.of(ctx)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: content!,
        ),
        home: child,
      );
      for (final mode in Brightness.values) {
        await t.pumpWidget(
          app(
            Scaffold(
              appBar: AppBar(title: const Text('Auto')),
              body: WorkoutDeck(
                rhythm: RhythmStrip([row(3000)], 3, 0),
                preview: const SizedBox.expand(key: ValueKey('lens')),
                coach: CoachBar(
                  Coach(),
                  CoachVoice(),
                  active: true,
                  onToggle: () {},
                ),
                goal: 20,
                reps: 18,
                set: 3,
                time: '18:22',
                status: 'Standing up',
                guidance: 'Check that your knees and ankles are in view',
                action: 'Pause',
                toggle: () {},
                save: () {},
                inspect: () {},
                recording: true,
                angle: '105°',
              ),
            ),
            mode,
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('/ 20'), findsOneWidget);
        expect(find.text('On target · 3.0s'), findsOneWidget);
        expect(find.text('Save set').hitTestable(), findsOneWidget);
        expect(find.text('Pause').hitTestable(), findsOneWidget);
        expect(
          t.getSize(find.byKey(const ValueKey('lens'))).height,
          greaterThan(100),
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(app(Shell(j), mode));
        await t.pumpAndSettle();
        expect(find.text('Start workout'), findsOneWidget);
        await t.tap(find.text('Library'));
        await t.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
        for (final label in ['Muscles', 'Profile']) {
          await t.tap(find.text(label));
          await t.pumpAndSettle();
          await t.drag(find.byType(ListView).first, const Offset(0, -400));
          await t.pumpAndSettle();
        }
        await t.drag(find.byType(ListView).first, const Offset(0, 900));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Settings').first);
        await t.pumpAndSettle();
        expect(find.text('Appearance'), findsOneWidget);
        await t.scrollUntilVisible(
          find.text('Fewer corrections'),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(find.text('Fewer corrections'), findsOneWidget);
        await t.tap(find.text('History'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.pumpWidget(app(Dashboard(example(), today), mode));
        await t.pumpAndSettle();
        await t.drag(find.byType(ListView).first, const Offset(0, -420));
        await t.pumpAndSettle();
      }
    });
  }
}
