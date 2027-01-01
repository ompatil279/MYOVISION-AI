import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/motion_replay.dart';
import 'package:myovision/data/motion_archive.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/motion.dart';

import 'motion_profile_test.dart' show profiles, cycle;

void main() {
  test(
    'recognizes saved equipment and rejects holds or unconfirmed setups',
    () {
      final report = {
        'eventVersion': 1,
        'events': [cycle(70), cycle(80), cycle(90)],
        'view': 'Side',
        'loading': {'setup': Setup.body.label},
      };
      final now = DateTime(2027);
      expect(profilesFor(Lift.squat, now, report).single.key.load, 0);
      expect(profilesFor(Lift.plank, now, report), isEmpty);
      expect(
        profilesFor(Lift.squat, now, {
          ...report,
          'motionSetup': Setup.unknown.label,
        }),
        isEmpty,
      );
    },
  );
  testWidgets('step, play, pause, inspect a rep and jump to largest gap', (
    t,
  ) async {
    final a = profiles().single;
    final b = profiles({
      'events': [cycle(60), cycle(65), cycle(75)],
    }).single;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MotionReplay(a, reference: b, joint: 'Knee'),
          ),
        ),
      ),
    );
    await t.tap(find.byTooltip('Next sample'));
    await t.pump();
    expect(find.text('3%'), findsOneWidget);
    await t.tap(find.byTooltip('Play curve'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byTooltip('Pause curve'));
    await t.pumpAndSettle();
    final jump = find.textContaining('Largest gap');
    await t.ensureVisible(jump);
    await t.tap(jump);
    await t.pump();
    expect(find.text('50%'), findsOneWidget);
    final rep = find.textContaining('Rep attempt 1');
    await t.ensureVisible(rep);
    await t.pumpAndSettle();
    await t.tap(rep);
    await t.pumpAndSettle();
    expect(find.textContaining('Attempt 1  ·'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
  });
  testWidgets('narrow layout and rotation keep control state', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 740);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MotionReplay(profiles().single, joint: 'Knee'),
          ),
        ),
      ),
    );
    await t.tap(find.text('1.0×'));
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(740, 320);
    await t.pumpAndSettle();
    expect(find.text('0.5×'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('light theme with large type keeps both curve labels readable', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SingleChildScrollView(
              child: MotionReplay(
                profiles().single,
                reference: profiles().single,
                joint: 'Knee',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('Solid selection')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Dashed comparison')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
