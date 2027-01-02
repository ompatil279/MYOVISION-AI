import 'guide_pose.dart';

import 'dart:typed_data';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart'
    show Vector3, Matrix3, Quaternion;

import '../vision/loading.dart';
import '../vision/motion.dart';
import '../vision/twin.dart';

const palette = [0xffa6abb1, 0xff309bff, 0xff31d590, 0xffffdc40, 0xffff8a26];
const bands = [
  'Not assessed',
  'Low 0–29',
  'Moderate 30–49',
  'High 50–69',
  'Very high 70–100',
];
int band(int v) => 1 + [30, 50, 70].where((n) => v >= n).length;
typedef Region = ({int bone, int side, String name, int start, int count});
typedef Link = ({Matrix3 rotation, Vector3 shift});

class Atlas {
  static final shared = rootBundle.load('assets/anatomy.glb').then(Atlas.new);
  final regions = <Region>[];
  late final Float32List vertices, normals;
  late final Uint16List indices, owner;
  // Reader for the versioned, tightly packed layout in tools/build_anatomy.py.
  Atlas(ByteData data) {
    int at(int i) => data.getUint32(i, Endian.little);
    if (at(0) != 0x46546c67 || at(4) != 2 || at(8) != data.lengthInBytes) {
      throw const FormatException('Invalid atlas');
    }
    final offset = data.offsetInBytes;
    final doc = jsonDecode(
      utf8.decode(data.buffer.asUint8List(offset + 20, at(12))),
    );
    final bin = offset + 28 + at(12);
    vertices = data.buffer.asFloat32List(bin, doc['accessors'][0]['count'] * 3);
    indices = data.buffer.asUint16List(
      bin + vertices.lengthInBytes,
      doc['accessors'][1]['count'],
    );
    owner = Uint16List(vertices.length ~/ 3);
    for (final r in doc['meshes'][0]['extras']['regions']) {
      owner.fillRange(r[3], r[3] + r[4], regions.length);
      regions.add((
        bone: r[0],
        side: r[1],
        name: r[2],
        start: r[3],
        count: r[4],
      ));
    }
    normals = Float32List(vertices.length);
    Vector3 point(int i) =>
        Vector3(vertices[i * 3], vertices[i * 3 + 1], vertices[i * 3 + 2]);
    for (int i = 0; i < indices.length; i += 3) {
      final a = point(indices[i]);
      final n = (point(indices[i + 1]) - a).cross(point(indices[i + 2]) - a)
        ..normalize();
      for (int j = i; j < i + 3; j++) {
        for (int k = 0; k < 3; k++) {
          normals[3 * indices[j] + k] += n[k];
        }
      }
    }
    for (int i = 0; i < normals.length; i += 3) {
      final l = sqrt(
        normals[i] * normals[i] +
            normals[i + 1] * normals[i + 1] +
            normals[i + 2] * normals[i + 2],
      );
      if (l > 0) {
        for (int k = i; k < i + 3; k++) {
          normals[k] /= l;
        }
      }
    }
  }
}

// Stretch along each rest bone before rotating it around its joint. Never infer a
// hidden limb by reflecting the other side.
Map<int, Link> rig(HeatFrame? frame, [Twin twin = Twin.standard]) {
  Vector3? joint(int i) {
    final v = frame?.xyz;
    if (v == null ||
        v.length < 3 * i + 3 ||
        v.skip(i * 3).take(3).contains(null)) {
      return null;
    }
    return Vector3(
      v[3 * i]! / 1000,
      v[3 * i + 1]! / 1000,
      v[3 * i + 2]! / 1000,
    );
  }

  Vector3? axis(int a, int b) {
    final u = joint(a), v = joint(b);
    return u == null || v == null || u.distanceTo(v) < .04
        ? null
        : (v - u).normalized();
  }

  // A single side tilts even a straight torso when shoulders are wider than hips.
  final left = axis(6, 0), right = axis(7, 1);
  final up = left != null && right != null && (left + right).length > .1
      ? (left + right).normalized()
      : left ?? right ?? Vector3(0, 1, 0);
  final across = axis(1, 0) ?? axis(7, 6) ?? Vector3(1, 0, 0);
  final front = across.cross(up);
  final torso = front.length < .1
      ? Matrix3.identity()
      : Matrix3.columns(up.cross(front).normalized(), up, front.normalized());
  final links = <int, Link>{0: (rotation: torso, shift: Vector3.zero())};
  for (final side in [1, -1]) {
    final i = side == 1 ? 0 : 1;
    for (final arm in [true, false]) {
      final start = arm ? i : i + 6;
      final a = arm ? Vector3(.20 * side, .49, 0) : Vector3(.09 * side, 0, 0);
      final b = arm
          ? Vector3(.29 * side, .19, 0)
          : Vector3(.11 * side, -.43, 0);
      final c = arm
          ? Vector3(.36 * side, -.07, 0)
          : Vector3(.12 * side, -.84, 0);
      final id = arm ? 1 : 3;
      var origin = torso.transformed(a);
      var basis = torso;
      for (int j = 0; j < 2; j++) {
        final root = j == 0 ? a : b, tip = j == 0 ? b : c;
        final direction = axis(start + j * 2, start + j * 2 + 2);
        if (direction != null) {
          final align = Quaternion.fromTwoVectors(
            basis.transformed(tip - root).normalized(),
            direction,
          );
          basis = align.asRotationMatrix()..multiply(basis);
        }
        final transform = basis.clone();
        final stretch = twin.ratios[id + j - 1] - 1;
        if (stretch != 0) {
          final u = (tip - root).normalized();
          final along = basis.transformed(u);
          for (int r = 0; r < 3; r++) {
            for (int k = 0; k < 3; k++) {
              transform.setEntry(
                r,
                k,
                basis.entry(r, k) + stretch * along[r] * u[k],
              );
            }
          }
        }
        final shift = origin - transform.transformed(root);
        links[side * (id + j)] = (rotation: transform, shift: shift);
        origin = transform.transformed(tip) + shift;
      }
    }
  }
  return links;
}

class Surface {
  Surface(this.mesh);
  final Atlas mesh;
  late final xy = Float32List(mesh.owner.length * 2),
      depth = Float32List(mesh.owner.length);
  late final colors = Int32List(depth.length),
      order = Uint16List(mesh.indices.length);
  late final next = Int32List(order.length ~/ 3);
  final heads = Int32List(1024);
  int count = 0;
  Region? pick(Offset at) {
    double cross(int a, int b) =>
        (xy[b * 2] - xy[a * 2]) * (at.dy - xy[a * 2 + 1]) -
        (xy[b * 2 + 1] - xy[a * 2 + 1]) * (at.dx - xy[a * 2]);
    for (int i = count - 3; i >= 0; i -= 3) {
      final a = order[i], b = order[i + 1], c = order[i + 2];
      if (cross(a, b) <= 0 && cross(b, c) <= 0 && cross(c, a) <= 0) {
        return mesh.regions[mesh.owner[a]];
      }
    }
    return null;
  }
}

// The original foot loft begins at y = -0.82 m. Keep it attached at the
// distal end of the shin while changing its orientation in educational poses.
Link guideFoot(Link shin, GuidePose pose, int side) {
  if (!pose.levelFoot(side)) return shin;
  final pivot = Vector3(.12 * side, -.84, 0);
  final rotation = Matrix3.rotationX(pose.footPitch);
  return (
    rotation: rotation,
    shift:
        shin.shift +
        shin.rotation.transformed(pivot) -
        rotation.transformed(pivot),
  );
}

class AtlasPainter extends CustomPainter {
  AtlasPainter(
    this.surface,
    this.lift,
    this.frame,
    this.yaw,
    this.zoom,
    this.selected,
    this.guide, [
    this.twin = Twin.standard,
    this.bones = false,
    this.isolate = false,
    this.days,
  ]);
  final bool bones, isolate;
  final Map<String, int>? days;
  final Twin twin;
  final Surface surface;
  final Lift? lift;
  final HeatFrame? frame;
  final double yaw, zoom;
  final String? selected;
  final bool guide;
  @override
  void paint(Canvas canvas, Size size) {
    final links = rig(frame, twin);
    final view = Matrix3.rotationY(yaw);
    final mesh = surface.mesh, xy = surface.xy, depth = surface.depth;
    final v = mesh.vertices, n = mesh.normals;
    double x0 = 10, x1 = -10, y0 = 10, y1 = -10;
    for (final part in mesh.regions) {
      var link = links[part.bone * part.side]!;
      // Original GLB foot loft starts at y = -0.82 m. The ankle pivot is
      // only animated by the teaching model. Recorded poses have no toe rig.
      if (guide &&
          frame is GuidePose &&
          part.bone == 4 &&
          part.count == 40 &&
          part.name.isEmpty &&
          (v[3 * part.start + 1] + .82).abs() < .001) {
        link = guideFoot(link, frame as GuidePose, part.side);
      }
      final m = (view.clone()..multiply(link.rotation)).storage;
      final d = view.transformed(link.shift);
      final key = regionName(part.name, lift);
      final scores = frame?.values[key];
      final score = scores == null
          ? null
          : scores[scores.length == 2 && part.side < 0 ? 1 : 0];
      final role = guide
          ? anatomy[lift]?.where((e) => e.$1 == key).firstOrNull?.$2
          : null;
      final frequency = days?[part.name] ?? 0;
      final rgb = days != null
          ? (frequency == 0
                ? 0xff465369
                : Color.lerp(
                    const Color(0xff8370dd),
                    const Color(0xff47ffca),
                    (frequency / 7).clamp(0, 1),
                  )!.toARGB32())
          : score != null
          ? palette[band(score)]
          : switch (role) {
              Role.primary => 0xff54edce,
              Role.secondary => 0xffb196ff,
              Role.stabiliser => 0xff71bede,
              _ => part.name.isEmpty ? 0xff465369 : palette.first,
            };
      for (int i = part.start; i < part.start + part.count; i++) {
        final k = i * 3;
        final x = m[0] * v[k] + m[3] * v[k + 1] + m[6] * v[k + 2] + d.x;
        final y = m[1] * v[k] + m[4] * v[k + 1] + m[7] * v[k + 2] + d.y;
        depth[i] = m[2] * v[k] + m[5] * v[k + 1] + m[8] * v[k + 2] + d.z;
        xy[i * 2] = x;
        xy[i * 2 + 1] = y;
        x0 = min(x, x0);
        x1 = max(x, x1);
        y0 = min(y, y0);
        y1 = max(y, y1);
        final light =
            (.49 +
                    .48 * (m[2] * n[k] + m[5] * n[k + 1] + m[8] * n[k + 2]) +
                    .20 * (m[1] * n[k] + m[4] * n[k + 1] + m[7] * n[k + 2]) -
                    .14 * (m[0] * n[k] + m[3] * n[k + 1] + m[6] * n[k + 2]))
                .clamp(.25, 1.0);
        final shade = selected == null || selected == key ? light : light * .48;
        surface.colors[i] =
            0xff000000 |
            ((((rgb >> 16) & 255) * shade).round()) << 16 |
            ((((rgb >> 8) & 255) * shade).round()) << 8 |
            ((rgb & 255) * shade).round();
      }
    }
    final scale =
        .94 * zoom * min(size.width / (x1 - x0), size.height / (y1 - y0));
    for (int i = 0; i < depth.length; i++) {
      xy[i * 2] = size.width / 2 + (xy[i * 2] - (x0 + x1) / 2) * scale;
      xy[i * 2 + 1] = size.height / 2 - (xy[i * 2 + 1] - (y0 + y1) / 2) * scale;
    }
    // Backface rejection and linear depth buckets keep one draw per frame.
    final t = mesh.indices, heads = surface.heads;
    heads.fillRange(0, heads.length, -1);
    for (int i = 0; i < t.length; i += 3) {
      if (isolate &&
          selected != null &&
          regionName(mesh.regions[mesh.owner[t[i]]].name, lift) != selected) {
        continue;
      }
      final a = t[i] * 2, b = t[i + 1] * 2, c = t[i + 2] * 2;
      if ((xy[b] - xy[a]) * (xy[c + 1] - xy[a + 1]) >=
          (xy[b + 1] - xy[a + 1]) * (xy[c] - xy[a])) {
        continue;
      }
      final bin =
          (512 + 110 * (depth[t[i]] + depth[t[i + 1]] + depth[t[i + 2]]))
              .round()
              .clamp(0, 1023);
      surface.next[i ~/ 3] = heads[bin];
      heads[bin] = i;
    }
    int count = 0;
    for (final head in heads) {
      for (int i = head; i >= 0; i = surface.next[i ~/ 3]) {
        surface.order[count++] = t[i];
        surface.order[count++] = t[i + 1];
        surface.order[count++] = t[i + 2];
      }
    }
    surface.count = count;
    if (count == 0) {
      return;
    }
    final batch = ui.Vertices.raw(
      ui.VertexMode.triangles,
      xy,
      colors: surface.colors,
      indices: Uint16List.sublistView(surface.order, 0, count),
    );
    canvas.drawVertices(batch, BlendMode.src, Paint()..isAntiAlias = false);
    batch.dispose();
    if (bones) {
      final pen = Paint()
        ..strokeWidth = 2.2
        ..color = Colors.white
        ..strokeCap = StrokeCap.round;
      Offset project(int id, Vector3 v) {
        final link = links[id]!;
        final p = view.transformed(link.rotation.transformed(v) + link.shift);
        return Offset(
          size.width / 2 + (p.x - (x0 + x1) / 2) * scale,
          size.height / 2 - (p.y - (y0 + y1) / 2) * scale,
        );
      }

      for (final side in [1, -1]) {
        final points = [
          project(2 * side, Vector3(.36 * side, -.07, 0)),
          project(1 * side, Vector3(.29 * side, .19, 0)),
          project(0, Vector3(.20 * side, .49, 0)),
          project(0, Vector3(.09 * side, 0, 0)),
          project(3 * side, Vector3(.11 * side, -.43, 0)),
          project(4 * side, Vector3(.12 * side, -.84, 0)),
        ];
        for (int i = 0; i < points.length; i++) {
          if (i > 0) {
            canvas.drawLine(points[i - 1], points[i], pen);
          }
          canvas.drawCircle(points[i], 3.5, pen);
        }
      }
    }
  }

  @override
  bool shouldRepaint(AtlasPainter old) =>
      old.days != days ||
      old.bones != bones ||
      old.isolate != isolate ||
      old.twin != twin ||
      old.frame != frame ||
      old.yaw != yaw ||
      old.zoom != zoom ||
      old.selected != selected ||
      old.lift != lift ||
      old.guide != guide;
}
