import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const midnight = Color(0xff070b12);
const aqua = Color(0xff61f0c5);
const lilac = Color(0xffb3b6ff);
const slate = Color(0xff161c26);

abstract final class StudioStyle {
  static const gap = 12.0, inset = 18.0, radius = 24.0, depth = 18.0;
  static const switchTime = Duration(milliseconds: 240);
  static const enterTime = Duration(milliseconds: 360);
  static const display = TextStyle(
    color: Colors.white,
    fontSize: 28,
    height: 1.06,
    fontWeight: FontWeight.w800,
    letterSpacing: -.9,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static Duration motion(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

void pulse(BuildContext context, {bool confirm = false}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  if (confirm) {
    HapticFeedback.mediumImpact();
  } else {
    HapticFeedback.selectionClick();
  }
}

ThemeData fitnessTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? midnight : const Color(0xfff6f5ef);
  final base = ColorScheme.fromSeed(
    seedColor: const Color(0xff008878),
    brightness: brightness,
  );
  final colors = base.copyWith(
    primary: dark ? aqua : const Color(0xff006953),
    onPrimary: dark ? midnight : Colors.white,
    secondary: dark ? lilac : const Color(0xff6745bc),
    surface: dark ? slate : Colors.white,
    onSurface: dark ? const Color(0xfff3f7fd) : const Color(0xff122134),
    onSurfaceVariant: dark ? const Color(0xffb5c5d7) : const Color(0xff536375),
    outlineVariant: dark ? const Color(0xff2b3d4e) : const Color(0xffd9e1ea),
    secondaryContainer: dark
        ? const Color(0xff203f42)
        : const Color(0xffd8f5ec),
    onSecondaryContainer: dark ? aqua : const Color(0xff005644),
  );
  final theme = ThemeData(colorScheme: colors, scaffoldBackgroundColor: bg);
  final tt = theme.textTheme;
  return theme.copyWith(
    textTheme: tt.copyWith(
      headlineSmall: tt.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.7,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      titleLarge: tt.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
      ),
      titleMedium: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: tt.bodyMedium?.copyWith(fontSize: 15, height: 1.38),
      labelLarge: tt.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    focusColor: colors.primary.withAlpha(45),
    hoverColor: colors.secondary.withAlpha(20),
    chipTheme: theme.chipTheme.copyWith(
      selectedColor: colors.secondaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    sliderTheme: theme.sliderTheme.copyWith(
      trackHeight: 5,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      inactiveTrackColor: colors.outlineVariant,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, thickness: .8),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      constraints: const BoxConstraints(maxWidth: 640),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: bg,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.all(16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        textStyle: tt.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

class AdaptiveCards extends StatelessWidget {
  const AdaptiveCards(
    this.children, {
    this.minimum = 270,
    this.limit = 3,
    super.key,
  });
  final List<Widget> children;
  final double minimum;
  final int limit;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (ctx, b) {
      final scale = MediaQuery.textScalerOf(ctx).scale(16) / 16;
      final n = ((b.maxWidth + 12) / (minimum * scale.clamp(1, 1.6) + 12))
          .floor()
          .clamp(1, limit);
      final w = (b.maxWidth - 12 * (n - 1)) / n;
      return Wrap(
        spacing: StudioStyle.gap,
        runSpacing: StudioStyle.gap,
        children: [
          for (final child in children) SizedBox(width: w, child: child),
        ],
      );
    },
  );
}

class Orbit extends CustomPainter {
  const Orbit();
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    c.drawCircle(
      center,
      s.shortestSide * .74,
      Paint()
        ..shader =
            const RadialGradient(colors: [Color(0x5556efc1), Color(0x0056efc1)])
                .createShader(
                  Rect.fromCircle(center: center, radius: s.shortestSide * .74),
                ),
    );
    for (final r in [.37, .52, .66]) {
      c.drawCircle(center, s.shortestSide * r, p..color = aqua.withAlpha(44));
    }
    for (int i = 0; i < 48; i++) {
      final d = Offset.fromDirection(i * 3.14159265 / 24);
      c.drawLine(
        center + d * s.shortestSide * .52,
        center + d * (s.shortestSide * .52 + (i % 6 == 0 ? 7 : 3)),
        p..color = aqua.withAlpha(i % 6 == 0 ? 160 : 65),
      );
    }
  }

  @override
  bool shouldRepaint(Orbit old) => false;
}

class WeekBars extends StatelessWidget {
  const WeekBars(this.days, this.totals, {super.key});
  final List<DateTime> days;
  final List<int> totals;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final max = totals.fold(1, (a, b) => a > b ? a : b);
    return Row(
      children: [
        for (int i = 0; i < 7; i++)
          Expanded(
            child: Semantics(
              label:
                  '${MaterialLocalizations.of(context).formatFullDate(days[i])}, ${totals[i]} seconds',
              excludeSemantics: true,
              child: Column(
                children: [
                  Container(
                    height: 60,
                    width: 18,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: c.outlineVariant.withAlpha(125),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 340),
                      height: totals[i] == 0 ? 0 : 6 + 54 * totals[i] / max,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [c.primary, c.primary.withAlpha(160)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'MTWTFSS'[days[i].weekday - 1],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: i == 6 ? c.primary : c.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class TrainingSurface extends StatelessWidget {
  const TrainingSurface(this.child, {super.key, this.featured = false});
  final Widget child;
  final bool featured;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(StudioStyle.inset),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(StudioStyle.radius),
        border: Border.all(
          color: featured
              ? aqua.withAlpha(78)
              : colors.outlineVariant.withAlpha(155),
        ),
        color: featured ? null : colors.surface.withAlpha(240),
        gradient: featured
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff152637), Color(0xff10312e)],
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(dark ? 48 : 12),
            offset: const Offset(0, 6),
            blurRadius: StudioStyle.depth,
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class ModeStrip extends StatelessWidget {
  const ModeStrip(this.labels, this.selected, this.onChange, {super.key});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (int i = 0; i < labels.length; i++)
        ChoiceChip(
          label: Text(labels[i]),
          selected: selected == i,
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: (_) {
            if (i != selected) {
              pulse(context);
              onChange(i);
            }
          },
        ),
    ],
  );
}
