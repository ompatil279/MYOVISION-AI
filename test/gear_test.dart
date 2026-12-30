import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/gear.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'filter both roles and preserve recent order without expanding empty pins',
    () {
      expect(discover(null, '', selection: []), isEmpty);
      expect(
        discover(
          Gear.dumbbells,
          'curl',
          muscle: 'Biceps',
          selection: [Lift.hammer, Lift.pull, Lift.curl],
        ),
        [Lift.hammer, Lift.curl],
      );
      expect(discover(Gear.body, '', muscle: 'Biceps'), isEmpty);
    },
  );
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
