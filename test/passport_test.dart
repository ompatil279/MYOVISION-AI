import 'dart:convert';

import 'package:myovision/data/technique_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/passport.dart';
import 'package:myovision/vision/motion.dart';

import 'motion_profile_test.dart' show profiles;

void main() {
  test('matched spread and issue aggregation preserve measured values', () {
    final e = (lift: Lift.squat, time: DateTime(2027), reps: 3, seconds: 9);
    final s = SessionMark(
      e,
      profiles().single,
      ['Hip drift', 'Hip drift'],
      7,
      4,
    );
    final pdf = ascii.decode(techniquePdf(List.filled(21, s)));
    expect(pdf, contains('/Count 2'));
    expect(pdf, contains('2027-01-01 00:00'));
    expect(pdf, isNot(contains('Hip drift')));
    final index = int.parse(pdf.split('startxref\n').last.split('\n').first);
    expect(pdf.substring(index), startsWith('xref'));
    for (final entry
        in pdf.substring(index).split('\n').skip(3).take(8).indexed) {
      expect(
        pdf.substring(int.parse(entry.$2.substring(0, 10))),
        startsWith('${entry.$1 + 1} 0 obj'),
      );
    }
    expect(s.spread(true), 5);
    expect(s.spread(false), 0);
    expect(promptTotals([s]), {'Hip drift': 2});
    expect(progressCsv([s]), contains(',4,3,7,2'));
    expect(
      () => progressCsv([
        s,
        SessionMark(e, profiles({'view': 'Diagonal'}).single, [], null, null),
      ]),
      throwsStateError,
    );
  });
}
