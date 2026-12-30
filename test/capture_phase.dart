import 'dart:io';

import 'package:myovision/ui/first_session.dart';
import 'package:myovision/ui/calendar.dart';
import 'package:myovision/ui/lab.dart';
import 'package:myovision/ui/attempts.dart';

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/ui/compare.dart';
import 'package:myovision/ui/ask.dart';
import 'package:myovision/ui/design.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/twin.dart';
import 'package:myovision/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'twin_test.dart' show demo;
import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('Render actual screens and synthetic motion fixture', (t) async {
    final sdk = Platform.environment['FLUTTER_ROOT']!;
    Directory('build/phase-iii').createSync(recursive: true);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final j = (await t.runAsync(() async {
      for (final family in ['Roboto', 'MaterialIcons']) {
        final f = File(
          '$sdk/bin/cache/artifacts/material_fonts/$family-Regular.${family == "Roboto" ? "ttf" : "otf"}',
        );
        await (FontLoader(
              family,
            )..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync()))))
            .load();
      }
      return Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        protection: const TestVault(),
      );
    }))!;
    j.theme = ThemeMode.dark;
    final boundary = GlobalKey();
    Future<void> screen(Widget w) async {
      await t.pumpWidget(RepaintBoundary(key: boundary, child: w));
      await t.pumpAndSettle();
    }

    Future<void> save(String name, {double scale = 2}) async {
      final box =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final im = await box.toImage(pixelRatio: scale);
        final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
        File('build/phase-iii/$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        im.dispose();
      });
    }

    await screen(Myovision(j));
    await save('Home');
    await t.tap(find.text('Library'));
    await t.pumpAndSettle();
    await save('Library');
    await t.tap(find.text('All equipment').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Dumbbells').last);
    await t.pumpAndSettle();
    await save('Equipment');
    j.theme = ThemeMode.light;
    await screen(Myovision(j));
    await save('Light');
    await screen(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fitnessTheme(Brightness.dark),
        home: Scaffold(body: Ask(j, Lift.squat)),
      ),
    );
    await t.tap(find.text('Where should I put my phone?'));
    await t.pumpAndSettle();
    await save('Guide');
    for (final entry in <String, Widget>{
      'MovementLab': Lab(j),
      'Setup': FirstSession(j),
      'Calendar': ProgramCalendar(j, const []),
      'Trace': Scaffold(
        appBar: AppBar(title: const Text('Synthetic test · rep review')),
        body: SingleChildScrollView(
          child: Attempts({
            'eventVersion': 1,
            'events': [
              for (int i = 1; i <= 5; i++)
                {
                  'full': true,
                  'rep': i,
                  'ms': 1600 + 100 * i,
                  'variation': 'Standard',
                  'side': 0,
                  'quality': .92,
                  'tracked': true,
                  'min': 70,
                  'max': 155,
                  'range': 85,
                  'conMs': 800,
                  'eccMs': 800 + 100 * i,
                  'cues': [],
                  'trace': [
                    [0, 155],
                    [200, 149],
                    [400, 116],
                    [600, 84],
                    [800, 70],
                    [1000, 78],
                    [1200, 98],
                    [1400, 131],
                    [1600 + 100 * i, 155],
                  ],
                },
            ],
          }),
        ),
      ),
    }.entries) {
      await screen(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: fitnessTheme(Brightness.dark),
          home: entry.value,
        ),
      );
      await save(entry.key);
    }
    final a = PoseClip.read(1, Lift.lateral, demo(1)['heat']);
    final other = demo(2)['heat'];
    for (final row in other['clips']['1']) {
      row[0] = (row[0] * 1.5).round();
    }
    final b = PoseClip.read(2, Lift.lateral, other);
    await screen(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fitnessTheme(Brightness.dark),
        home: Column(
          children: [
            const Material(
              color: Color(0xff223652),
              child: SizedBox(
                height: 42,
                width: 390,
                child: Center(
                  child: Text(
                    'SYNTHETIC TEST POSES  ·  UI DEMO',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
              ),
            ),
            Expanded(child: Compare(Lift.lateral, Twin.standard, a, b)),
          ],
        ),
      ),
    );
    await t.tap(find.byTooltip('Play both'));
    await t.pump();
    for (int i = 0; i <= 60; i++) {
      if (i != 0) await t.pump(const Duration(milliseconds: 50));
      await save('clip${i.toString().padLeft(2, "0")}', scale: 1);
      if (i == 30) await save('Comparison');
    }
    await t.runAsync(j.db.close);
  });
}
