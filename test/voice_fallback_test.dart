import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/coaching.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('local Marathi speech and Hindi fallback respect mute', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(CoachVoice.channel, (c) async {
          calls.add(c.method);
          return c.method != 'sayHi';
        });
    final v = CoachVoice();
    await v.prepare();
    await v.correction('marathi', 'स्थिर', 'steady');
    await v.correction('hindi', 'स्थिर', 'steady');
    v.toggle();
    await v.correction('marathi', 'स्थिर', 'steady');
    expect(calls, ['prepare', 'sayMr', 'sayHi', 'say', 'stop']);
  });
}
