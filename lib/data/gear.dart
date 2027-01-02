import '../vision/loading.dart';
import '../vision/motion.dart';

enum Gear {
  body('No equipment', [
    Lift.squat,
    Lift.lunge,
    Lift.calf,
    Lift.plank,
    Lift.push,
  ]),
  dumbbells('Dumbbells', [
    Lift.squat,
    Lift.lunge,
    Lift.calf,
    Lift.deadlift,
    Lift.row,
    Lift.press,
    Lift.lateral,
    Lift.curl,
    Lift.hammer,
    Lift.extension,
  ]),
  kettlebell('Kettlebell', [Lift.squat, Lift.deadlift, Lift.lunge]),
  barbell('Barbell', [Lift.deadlift, Lift.row, Lift.curl, Lift.press]),
  bench('Bench + free weights', [Lift.bench]),
  bar('Pull-up bar', [Lift.pull]),
  legs('Leg machines', [Lift.legExtension, Lift.legCurl]),
  band('Resistance band', [Lift.curl, Lift.lateral, Lift.press]),
  cable('Cable station', [Lift.curl, Lift.lateral]);

  const Gear(this.label, this.lifts);
  final String label;
  final List<Lift> lifts;
}

Iterable<Lift> discover(
  Gear? gear,
  String query, {
  String? muscle,
  Iterable<Lift>? selection,
}) {
  final term = query.trim().toLowerCase();
  return (selection ?? gear?.lifts ?? Lift.values).where(
    (x) =>
        (gear == null || gear.lifts.contains(x)) &&
        (muscle == null ||
            muscle == x.primary ||
            muscle == x.secondary ||
            anatomy[x]!.any((e) => e.$1 == muscle)) &&
        '${x.title} ${x.primary} ${x.secondary}'.toLowerCase().contains(term),
  );
}
