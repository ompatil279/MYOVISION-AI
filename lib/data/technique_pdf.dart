import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'passport.dart';

/// PDF 1.4 using only standard Helvetica, fixed labels and typed values.
/// Keeping streams ASCII means offsets and lengths also count bytes.
Uint8List techniquePdf(List<SessionMark> rows) {
  if (rows.isEmpty ||
      rows.any((m) => m.profile.key != rows.first.profile.key)) {
    throw StateError('Choose matched sets');
  }
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>',
  ];
  final pages = <String>[];
  final key = rows.first.profile.key;
  const perPage = 20;
  for (int i = 0; i < rows.length; i += perPage) {
    final body = StringBuffer();
    void label(int x, int y, String text, {int size = 10, bool bold = false}) {
      final safe = text.replaceAll(RegExp(r'[^a-zA-Z0-9 .:/+-]'), ' ');
      body.writeln('BT /F${bold ? 2 : 1} $size Tf $x $y Td ($safe) Tj ET');
    }

    body.writeln('0.04 0.09 0.15 rg 0 674 612 118 re f 0.38 0.94 0.77 rg');
    label(36, 758, 'MYOVISION    /    TECHNIQUE PASSPORT', bold: true);
    body.writeln('1 1 1 rg');
    label(
      36,
      722,
      '${rows.first.entry.lift.name.toUpperCase()}   /   ${key.side == 0 ? "LEFT" : "RIGHT"}   /   ${key.load} kg',
      size: 21,
      bold: true,
    );
    label(
      36,
      697,
      '${key.view}   /   ${key.variation}   /   ${key.setup}   /   ${rows.length} matched sets',
    );
    body.writeln('0.04 0.09 0.15 rg');
    const x = [36, 150, 205, 270, 335, 404, 469, 525];
    void line(int y, List<String> fields, {bool bold = false}) {
      for (int j = 0; j < x.length; j++) {
        label(x[j], y, fields[j], size: 9, bold: bold);
      }
    }

    line(649, [
      'Local date/time',
      'Reps',
      'Used',
      'Arc deg',
      'MAD deg',
      'Time ms',
      'MAD ms',
      'Cues',
    ], bold: true);
    for (int j = i; j < min(rows.length, i + perPage); j++) {
      final y = 620 - (j - i) * 25;
      final s = rows[j];
      final arc = s.profile.median.span;
      body.writeln('0.80 0.86 0.91 RG 36 ${y - 9} m 574 ${y - 9} l S');
      body.writeln(
        '0.59 0.91 0.81 rg 270 ${y - 5} ${(50 * arc / 180).clamp(0, 50).toStringAsFixed(2)} 2 re f 0.04 0.09 0.15 rg',
      );
      line(y, [
        s.entry.time.toString().substring(0, 16),
        '${s.entry.reps}',
        '${s.profile.reps.length}',
        arc.toStringAsFixed(1),
        s.spread(true).toStringAsFixed(1),
        s.profile.median.ms.toStringAsFixed(0),
        s.spread(false).toStringAsFixed(0),
        '${s.prompts.length}',
      ]);
    }
    label(
      36,
      100,
      'Used = eligible repetitions. Arc and time are medians. MAD = median absolute deviation.',
    );
    label(
      36,
      82,
      'Bars use a 0-180 degree scale. Camera estimates depend on visibility and viewing angle.',
    );
    label(36, 47, 'PRIVATE     /     COACHING SUMMARY', bold: true);
    label(508, 47, '${pages.length + 1} / ${(rows.length / perPage).ceil()}');
    final n = objects.length + 1;
    pages.add('$n 0 R');
    objects.add(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents ${n + 1} 0 R >>',
    );
    objects.add('<< /Length ${body.length} >>\nstream\n${body}endstream');
  }
  objects[1] =
      '<< /Type /Pages /Count ${pages.length} /Kids [${pages.join(" ")}] >>';
  final doc = StringBuffer('%PDF-1.4\n');
  final table = StringBuffer(
    'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n',
  );
  for (int i = 0; i < objects.length; i++) {
    table.writeln('${doc.length.toString().padLeft(10, "0")} 00000 n ');
    doc.writeln('${i + 1} 0 obj\n${objects[i]}\nendobj');
  }
  final offset = doc.length;
  doc.write(
    '${table}trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$offset\n%%EOF\n',
  );
  return Uint8List.fromList(ascii.encode(doc.toString()));
}
