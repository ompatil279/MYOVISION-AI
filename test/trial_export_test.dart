import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/phone_test.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'export omits personal data and keeps missing readings distinct from zero',
    () {
      final t = Trial();
      final lines = t
          .csv(
            Lift.plank,
            {
              'note': 'private',
              'observedSeconds': 9,
              'events': ['hidden'],
            },
            0,
            null,
          )
          .split('\r\n');
      expect(lines[1], endsWith(',"9","0"'));
      expect(lines[1], isNot(contains('private')));
      expect(lines[1], isNot(contains('hidden')));
      expect(lines[0].split(',').length, lines[1].split(',').length);
      expect(lines[1].split(',')[14], isEmpty);
    },
  );
  testWidgets(
    'export only on demand with observer counts and cancellation feedback',
    (t) async {
      const channel = MethodChannel('myovision/reports');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? saved;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'saveCsv');
        saved = call.arguments;
        return false;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TrialReview(Trial(), Lift.curl, const {
                'fullReps': 7,
                'partialReps': 1,
              }),
            ),
          ),
        ),
      );
      await t.enterText(find.byType(TextField).first, '8');
      await t.enterText(find.byType(TextField).last, '0');
      await t.pump();
      expect(saved, isNull);
      final btn = find.text('Export phone test');
      await t.ensureVisible(btn);
      await t.pumpAndSettle();
      await t.tap(btn);
      await t.pumpAndSettle();
      expect(saved, contains('"7","8","1","0"'));
      expect(find.text('Export cancelled'), findsOneWidget);
    },
  );
}
