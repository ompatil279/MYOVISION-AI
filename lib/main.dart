import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/journal.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'MoveNet SinglePose Lightning',
    ], await rootBundle.loadString('assets/Apache-2.0.txt'));
  });
  runApp(Myovision(await Journal.open()));
}

class Myovision extends StatelessWidget {
  const Myovision(this.journal, {super.key});
  final Journal journal;
  ThemeData style(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xff00896f),
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xff60f0c1) : const Color(0xff006950),
          surface: dark ? const Color(0xff15222b) : Colors.white,
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: dark
          ? const Color(0xff091319)
          : const Color(0xfff1f5f6),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.primary.withAlpha(38),
        height: 74,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (_, _) => MaterialApp(
      title: 'MYOVISION AI',
      debugShowCheckedModeBanner: false,
      theme: style(Brightness.light),
      darkTheme: style(Brightness.dark),
      themeMode: journal.theme,
      home: Shell(journal),
    ),
  );
}
