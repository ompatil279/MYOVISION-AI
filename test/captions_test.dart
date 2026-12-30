import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/captions.dart';
import 'package:myovision/vision/coach.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'translated path instructions cover every lift and preserve speech text',
    () {
      for (final lift in Lift.values) {
        final cue = (
          title: 'Path change',
          tip: pathTip(lift),
          joints: <int>{},
          evidence: '',
        );
        expect(CaptionLanguage.english.render(cue, lift), cue.tip);
        for (final lang in [CaptionLanguage.hindi, CaptionLanguage.marathi]) {
          expect(lang.render(cue, lift), matches(RegExp('[ऀ-ॿ]')));
        }
      }
    },
  );
}
