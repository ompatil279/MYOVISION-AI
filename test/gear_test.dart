import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/gear.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'equipment intersects search and keeps no-gear training independent',
    () {
      expect(discover(Gear.body, 'curl'), isEmpty);
      expect(discover(Gear.dumbbells, ' BICEPS '), contains(Lift.curl));
      expect(discover(Gear.body, ''), isNot(contains(Lift.pull)));
      expect(discover(null, ''), Lift.values);
      expect(Gear.values.expand((g) => g.lifts).toSet(), Lift.values.toSet());
    },
  );
}
