import '../vision/loading.dart';
import '../vision/motion.dart';
import '../vision/motion_profile.dart';
import 'journal.dart';

List<MotionProfile> profilesFor(Lift lift, DateTime time, Map? data) =>
    lift.timed
    ? []
    : MotionProfile.parse(
        time,
        lift.name,
        data,
        body: Setup.body.label,
        weighted: {Setup.pair.label, Setup.added.label},
      );

Future<List<MotionProfile>> motionArchive(Journal j, Lift lift) async {
  final profiles = <MotionProfile>[];
  final entries = j.entries.where((e) => e.lift == lift).take(20).toList();
  for (final e in entries) {
    profiles.addAll(profilesFor(lift, e.time, await j.report(e)));
  }
  return profiles;
}
