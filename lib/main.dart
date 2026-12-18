import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/journal.dart';
import 'ui/shell.dart';
import 'ui/design.dart';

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
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (_, _) => MaterialApp(
      title: 'MYOVISION AI',
      debugShowCheckedModeBanner: false,
      theme: fitnessTheme(Brightness.light),
      darkTheme: fitnessTheme(Brightness.dark),
      themeMode: journal.theme,
      home: Shell(journal),
    ),
  );
}
