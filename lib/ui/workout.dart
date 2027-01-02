import 'package:material_ui/material_ui.dart';

import 'design.dart';

/// Keep the lens surface separate from scrolling text and workout actions.
class WorkoutDeck extends StatelessWidget {
  const WorkoutDeck({
    super.key,
    required this.preview,
    required this.coach,
    required this.reps,
    required this.set,
    required this.time,
    required this.status,
    required this.guidance,
    required this.action,
    required this.toggle,
    required this.save,
    required this.inspect,
    this.focusInfo,
    this.focus = false,
    this.rhythm,
    this.saveLabel = 'Save set',
    this.angle,
    this.goal = 0,
    this.elapsedHold = 0,
    this.hold = false,
    this.recording = false,
  });
  final Widget preview, coach;
  final Widget? rhythm;
  final int reps, set, goal, elapsedHold;
  final String time, status, guidance, action;
  final String? angle;
  final String? focusInfo;
  final bool hold, recording, focus;
  final String saveLabel;
  final VoidCallback? toggle, save;
  final VoidCallback inspect;
  @override
  Widget build(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(16);
    Widget number(String label, String value, {bool highlight = false}) =>
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    color: highlight ? aqua : Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xffbbccdc),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
    final count = hold ? elapsedHold : reps;
    final progress = goal > 0 ? (count / goal).clamp(0.0, 1.0) : 0.0;
    final metrics = Row(
      children: [
        number('Set', '$set'),
        if (goal > 0)
          Expanded(
            child: Semantics(
              label: hold ? 'Hold seconds' : 'Full reps',
              value: '$count of $goal',
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 58,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: TweenAnimationBuilder<double>(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 240),
                            tween: Tween(end: progress),
                            builder: (_, v, _) => CircularProgressIndicator(
                              value: v,
                              strokeWidth: 4,
                              color: aqua,
                              backgroundColor: const Color(0xff34475a),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(9),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$count',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: aqua,
                                  height: 1,
                                ),
                              ),
                              Text(
                                '/ $goal${hold ? "s" : ""}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else if (!hold)
          number('Reps', '$reps', highlight: true),
        number(hold ? 'Hold' : 'Time', time, highlight: hold && goal == 0),
        if (angle != null && scaled < 22) number('Angle', angle!),
      ],
    );
    Widget control(String title, VoidCallback? fn, bool main) => Expanded(
      child: FilledButton(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          minimumSize: const Size(48, 54),
          backgroundColor: main ? aqua : const Color(0xff2c4154),
          foregroundColor: main ? midnight : Colors.white,
          disabledForegroundColor: const Color(0xffa4b5c6),
          disabledBackgroundColor: const Color(0xff1e2c3b),
        ),
        onPressed: fn,
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
    final buttons = Row(
      children: [
        control(action, toggle, !recording),
        const SizedBox(width: 10),
        control(saveLabel, save, recording),
      ],
    );
    final info = Material(
      color: slate,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: recording ? aqua.withAlpha(85) : Colors.white12,
        ),
      ),
      child: InkWell(
        onTap: inspect,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: aqua.withAlpha(23),
                ),
                child: Icon(
                  recording
                      ? Icons.radio_button_checked
                      : Icons.center_focus_strong,
                  size: 18,
                  color: aqua,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 15,
                      ),
                    ),
                    if (guidance.isNotEmpty)
                      Text(
                        guidance,
                        style: const TextStyle(
                          color: Color(0xffc0d1df),
                          fontSize: 14,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.expand_less, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
    if (focus) {
      return ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(child: preview),
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(185),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          child: Text(
                            hold ? time : '$reps',
                            style: const TextStyle(
                              fontSize: 60,
                              color: aqua,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 3,
                        child: Text(
                          guidance.isEmpty ? status : guidance,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 12,
              left: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (focusInfo != null &&
                      MediaQuery.sizeOf(context).height > 460)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        focusInfo!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (rhythm != null &&
                      MediaQuery.sizeOf(context).height > 460) ...[
                    IgnorePointer(child: rhythm),
                    const SizedBox(height: 8),
                  ],
                  buttons,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return ColoredBox(
      color: midnight,
      child: LayoutBuilder(
        builder: (ctx, b) {
          final side =
              b.maxWidth >= 620 ||
              b.maxWidth > b.maxHeight * 1.2 && b.maxWidth >= 490;
          final compact = side || b.maxHeight < 580 || scaled > 20;
          final stage = ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: ColoredBox(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(child: preview),
                  if (rhythm != null)
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: IgnorePointer(child: rhythm),
                    ),
                ],
              ),
            ),
          );
          final readouts = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (compact) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: coach,
                ),
                const SizedBox(height: 8),
              ],
              metrics,
              const SizedBox(height: 8),
              info,
            ],
          );
          final controls = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (side)
                Expanded(child: SingleChildScrollView(child: readouts))
              else if (compact)
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: b.maxHeight * .41),
                  child: SingleChildScrollView(child: readouts),
                )
              else
                readouts,
              const SizedBox(height: 10),
              buttons,
            ],
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
            child: side
                ? Row(
                    children: [
                      Expanded(child: SizedBox.expand(child: stage)),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: (b.maxWidth * .42).clamp(236.0, 400.0),
                        child: controls,
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!compact) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: coach,
                        ),
                        const SizedBox(height: 8),
                      ],
                      Expanded(child: stage),
                      const SizedBox(height: 10),
                      controls,
                    ],
                  ),
          );
        },
      ),
    );
  }
}
