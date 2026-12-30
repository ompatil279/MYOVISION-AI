import '../vision/loading.dart';
import '../vision/motion.dart';

typedef MatchKey = ({
  Lift lift,
  String view,
  String variation,
  String setup,
  num load,
  num? body,
  int? side,
});

MatchKey? matchKey(Lift lift, Map r) {
  final view = r['view'],
      variation = r['coach']?['variation'],
      setup = r['loading']?['setup'];
  if (r['eventVersion'] != 1 ||
      view is! String ||
      !['Side', 'Diagonal', 'Frontal plane'].contains(view) ||
      variation is! String ||
      variation.isEmpty) {
    return null;
  }
  if (setup != Setup.body.label &&
      setup != Setup.pair.label &&
      setup != Setup.added.label) {
    return null;
  }
  final load = r['resistance'] ?? 0, body = r['weight'];
  if (load is! num ||
      !load.isFinite ||
      (setup == Setup.body.label ? load != 0 : load <= 0)) {
    return null;
  }
  if (body != null && (body is! num || !body.isFinite || body <= 0)) {
    return null;
  }
  if (setup == Setup.body.label && body == null) return null;
  int? side;
  if (lift.timed) {
    if ((r['coach']?['usable'] ?? 0) < 10) return null;
  } else {
    final rows = r['events'];
    if (rows is! List || rows.isEmpty) return null;
    for (final row in rows) {
      if (row['full'] != true ||
          row['tracked'] != true ||
          row['quality'] is! num ||
          !(row['quality'] >= .8) ||
          row['range'] == null ||
          row['variation'] != variation ||
          row['side'] is! int) {
        return null;
      }
      side ??= row['side'];
      if (row['side'] != side) return null;
    }
  }
  return (
    lift: lift,
    view: view,
    variation: variation,
    setup: setup,
    load: load,
    body: body as num?,
    side: side,
  );
}
