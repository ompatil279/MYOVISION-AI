import 'kinematics.dart';
import 'tracking.dart';

class Definition {
  const Definition(
    this.name,
    this.gear,
    this.target,
    this.category,
    this.axis,
    this.side,
    this.start,
    this.end,
    this.hold,
    this.notes,
  );
  final String name, gear, target, category, notes;
  final AxisJoint axis;
  final int side, start, end;
  final bool hold;
  bool get valid =>
      name.trim().isNotEmpty &&
      gear.trim().isNotEmpty &&
      target.trim().isNotEmpty &&
      category.trim().isNotEmpty &&
      (side == 0 || side == 1) &&
      start >= 0 &&
      start <= 180 &&
      end >= 0 &&
      end <= 180 &&
      (start - end).abs() >= 20;
  Map<String, dynamic> encode() => {
    'name': name,
    'gear': gear,
    'target': target,
    'category': category,
    'axis': axis.name,
    'side': side,
    'start': start,
    'end': end,
    'hold': hold,
    'notes': notes,
  };
  factory Definition.read(Map m) => Definition(
    m['name'],
    m['gear'],
    m['target'],
    m['category'],
    AxisJoint.values.byName(m['axis']),
    m['side'],
    m['start'],
    m['end'],
    m['hold'],
    m['notes'],
  );
  static const seeds = [
    Definition(
      'Cable curl',
      'Cable',
      'Biceps',
      'Pull',
      AxisJoint.elbow,
      0,
      145,
      70,
      false,
      'Keep the upper arm visible.',
    ),
    Definition(
      'Band press',
      'Band',
      'Triceps',
      'Press',
      AxisJoint.elbow,
      1,
      85,
      150,
      false,
      'Keep the band clear of the camera.',
    ),
    Definition(
      'Single-leg extension',
      'Machine',
      'Quadriceps',
      'Unilateral',
      AxisJoint.knee,
      0,
      95,
      150,
      false,
      'Record only the selected side.',
    ),
    Definition(
      'Shoulder mobility hold',
      'Body weight',
      'Shoulders',
      'Mobility',
      AxisJoint.shoulder,
      0,
      25,
      75,
      true,
      'Choose a comfortable hold angle.',
    ),
  ];
}

class AngleTrial {
  AngleTrial(this.d);
  final Definition d;
  int stage = 0, count = 0, ms = 0, last = -1, stable = 0;
  bool running = false;
  double? angle;
  final samples = <List<int>>[];
  void gap() {
    stage = 0;
    stable = 0;
    last = -1;
    angle = null;
  }

  void observe(Tracking p, int time) => step(d.axis.measure(p, d.side), time);
  void step(double? value, int time) {
    if (value == null ||
        !value.isFinite ||
        value < 0 ||
        value > 180 ||
        !d.valid) {
      gap();
      return;
    }
    if (last >= 0 && (time - last > 350 || time <= last)) {
      gap();
    }
    angle = value;
    final elapsed = last < 0 ? 0 : time - last;
    last = time;
    if (!running) return;
    if (samples.length < 300 &&
        (samples.isEmpty || time - samples.last.first >= 100)) {
      samples.add([time, value.round()]);
    }
    final home = (value - d.start).abs() <= 9;
    final target = (value - d.end).abs() <= 9;
    if (d.hold) {
      if (target && stable >= 2) {
        ms += elapsed;
      }
      stable = target ? stable + 1 : 0;
      return;
    }
    stable = (stage == 1 ? target : home) ? stable + 1 : 0;
    if (stable < 2) return;
    stable = 0;
    if (stage == 2) {
      count++;
      stage = 1;
    } else {
      stage++;
    }
  }

  int get result => d.hold ? ms ~/ 1000 : count;
  String get guide => angle == null
      ? 'Tracking unavailable'
      : d.hold
      ? 'Hold near ${d.end}°'
      : stage == 1
      ? 'Move toward ${d.end}°'
      : 'Return near ${d.start}°';
}
