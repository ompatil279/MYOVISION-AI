import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../vision/coach.dart';
import '../vision/biomechanics.dart';

const accent = Color(0xff63f4cf);

class CoachVoice {
  static const channel = MethodChannel('myovision/coach');
  bool enabled = true, ready = false, failed = false;
  Future<bool> _send(String command, [String? text]) async {
    try {
      return await channel.invokeMethod<bool>(command, text) == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> prepare() async {
    ready = await _send('prepare');
    failed = !ready;
  }

  Future<void> say(String text) async {
    if (ready && enabled && !await _send('say', text)) {
      failed = true;
      ready = false;
    }
  }

  Future<void> correction(String language, String text, String fallback) async {
    if (!enabled || !ready) return;
    if (language == 'english') {
      await say(fallback);
      return;
    }
    if (!await _send(language == 'hindi' ? 'sayHi' : 'sayMr', text)) {
      await say(fallback);
    }
  }

  void stop() {
    if (ready) _send('stop');
  }

  void toggle() {
    enabled = !enabled;
    if (!enabled) stop();
  }
}

class CoachBar extends StatelessWidget {
  const CoachBar(
    this.coach,
    this.voice, {
    required this.active,
    this.caption,
    required this.onToggle,
    this.onVariation,
    super.key,
  });
  final Coach coach;
  final CoachVoice voice;
  final bool active;
  final String? caption;
  final VoidCallback onToggle;
  final ValueChanged<Variation>? onVariation;
  @override
  Widget build(BuildContext context) {
    final cue = active ? coach.current : null;
    return Material(
      color: const Color(0xff10232b),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        child: Row(
          children: [
            const Icon(Icons.graphic_eq_rounded, color: accent, size: 23),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cue == null
                        ? 'COACH  ·  ${coach.variation.title.toUpperCase()}'
                        : 'COACH  /  ${cue.title.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption ??
                        cue?.tip ??
                        (active
                            ? (coach.reliable
                                  ? 'Tracking movement'
                                  : 'Waiting for a clear movement')
                            : 'Keep your full body in view'),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                  if (voice.failed && voice.enabled)
                    const Text(
                      'Voice unavailable · text only',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                ],
              ),
            ),
            if (onVariation != null)
              PopupMenuButton<Variation>(
                tooltip: 'Exercise variation',
                initialValue: coach.variation,
                onSelected: onVariation,
                icon: const Icon(Icons.tune, color: Colors.white),
                itemBuilder: (_) => [
                  for (final v in Variation.values)
                    PopupMenuItem(value: v, child: Text(v.title)),
                ],
              ),
            IconButton(
              tooltip: voice.enabled ? 'Mute coach' : 'Enable voice',
              onPressed: onToggle,
              icon: Icon(
                voice.enabled && !voice.failed
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                color: voice.enabled && !voice.failed ? accent : Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TechniqueReport extends StatelessWidget {
  const TechniqueReport(this.data, {super.key});
  final Report data;
  @override
  Widget build(BuildContext context) {
    final rows = List<Report>.from(data['rows']);
    final baseline = data['baseline'] as List;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xff10232b),
        borderRadius: BorderRadius.circular(20),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: "Roboto",
          color: Colors.white,
          fontSize: 14,
          height: 1.35,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.graphic_eq_rounded, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Technique review',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${data['variation']}  ·  ${data['usable']} clear frames',
              style: const TextStyle(color: Colors.white70),
            ),
            if (rows.isEmpty) ...[
              const SizedBox(height: 14),
              Text(
                data['usable'] == 0
                    ? 'Insufficient tracking for feedback.'
                    : 'No sustained cue recorded in the usable frames.',
              ),
            ] else ...[
              const SizedBox(height: 16),
              const Text(
                'NEXT SET',
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                rows.first['tip'],
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              for (final row in rows) ...[
                const Divider(height: 26, color: Colors.white24),
                Text(
                  "${row['title']}  ·  ${row['count']}×",
                  style: const TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  row['evidence'],
                  style: const TextStyle(color: Colors.white70),
                ),
                if (row != rows.first) Text(row['tip']),
              ],
            ],
            if (baseline.isNotEmpty) ...[
              const Divider(height: 26, color: Colors.white24),
              const Text(
                'Your first three reference cycles',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              for (final row in baseline)
                Text(row, style: const TextStyle(color: Colors.white70)),
            ],
            const SizedBox(height: 14),
            const Text(
              'Camera estimates only. Intentional changes can look similar. Follow a comfortable range.',
              style: TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      ),
    );
  }
}
