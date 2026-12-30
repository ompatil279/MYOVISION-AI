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
  await unlock();
}

Future<void> unlock() async {
  try {
    runApp(Myovision(await Journal.open()));
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 46),
                    const Text(
                      'Could not open the protected journal. Unlock this device and retry. Data has not been reset.',
                      textAlign: TextAlign.center,
                    ),
                    FilledButton(onPressed: unlock, child: const Text('Retry')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
      themeAnimationDuration:
          MediaQuery.maybeOf(context)?.disableAnimations == true
          ? Duration.zero
          : const Duration(milliseconds: 200),
      home: Shell(journal),
    ),
  );
}
