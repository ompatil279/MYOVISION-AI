import '../data/technique_pdf.dart';
import '../data/local_log.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/journal.dart';
import '../data/passport.dart';
import '../vision/motion.dart';
import '../vision/motion_profile.dart';
import 'design.dart';
import 'investigator.dart';
import 'lab.dart';
import 'motion_studio.dart';
import 'metrics.dart';

class Passport extends StatefulWidget {
  const Passport(this.j, {super.key});
  final Journal j;
  @override
  State<Passport> createState() => _PassportState();
}

class _PassportState extends State<Passport> {
  late Lift lift =
      widget.j.entries.where((e) => !e.lift.timed).firstOrNull?.lift ??
      Lift.squat;
  int days = 90, index = 0;
  bool range = true;
  MotionKey? key;
  late Future<List<SessionMark>> history = load();
  Future<List<SessionMark>> load() =>
      marks(widget.j, lift, DateTime.now().subtract(Duration(days: days)));
  void refresh() {
    setState(() {
      key = null;
      index = 0;
      history = load();
    });
  }

  Future<void> open(SessionMark s, SessionMark? b, bool report) async {
    final a = await widget.j.report(s.entry);
    final ref = b == null ? null : await widget.j.report(b.entry);
    if (!mounted || a == null) return;
    if (report) {
      await showMetrics(context, a, journal: widget.j, lift: lift);
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              Investigator(a, reference: ref, lift: lift, journal: widget.j),
        ),
      );
    }
    if (mounted) refresh();
  }

  Future<void> export(List<SessionMark> rows, {bool pdf = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Export readable ${pdf ? "PDF" : "CSV"}?'),
        content: Text(
          'Includes dates, resistance, motion summaries and coaching counts for ${rows.length} matched sets. Choose a private destination.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    String msg;
    try {
      final saved = await const MethodChannel('myovision/reports')
          .invokeMethod<bool>(
            pdf ? 'savePdf' : 'saveCsv',
            pdf ? techniquePdf(rows) : progressCsv(rows),
          );
      msg = saved == true ? 'Report saved' : 'Export cancelled';
    } catch (_) {
      msg = 'Could not export. Try a different location.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  String stamp(DateTime t) =>
      MaterialLocalizations.of(context).formatMediumDate(t);
  Widget buildMarks(List<SessionMark> all) {
    if (all.isEmpty) {
      return const TrainingSurface(
        Text(
          'No matching sets yet. Save three full, clearly tracked reps on one side with a confirmed view and equipment. Use camera replay for the multi-joint timeline.',
        ),
      );
    }
    final keys = all.map((m) => m.profile.key).toSet();
    final group = key ?? keys.first;
    final rows = all.where((m) => m.profile.key == group).toList();
    final active = rows[index];
    final earlier = rows.elementAtOrNull(index + 1);
    final vals = rows
        .map((s) => range ? s.profile.median.span : s.profile.median.ms / 1000)
        .toList();
    final issues = promptTotals(rows).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final unit = range ? '°' : ' s';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButton<MotionKey>(
          value: group,
          isExpanded: true,
          items: [
            for (final k in keys)
              DropdownMenuItem(
                value: k,
                child: Text(
                  '${k.side == 0 ? "Left" : "Right"} · ${k.view} · ${k.variation} · ${k.load} kg · ${k.setup}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() {
            index = 0;
            key = v;
          }),
        ),
        ModeStrip(
          const ['Range', 'Rep time'],
          range ? 0 : 1,
          (n) => setState(() => range = n == 0),
        ),
        TrainingSurface(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${rows.length} MATCHED SETS    /    ${stamp(active.entry.time)}',
                style: const TextStyle(
                  color: aqua,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${vals[index].toStringAsFixed(range ? 1 : 2)}$unit',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Median · ${active.profile.reps.length} tracked reps · typical spread ${(active.spread(range) / (range ? 1 : 1000)).toStringAsFixed(2)}$unit',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = 0; i < vals.length; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => index = i),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          height: 5 + 90 * relativeBar(vals[i], vals),
                          decoration: BoxDecoration(
                            color: index == i ? aqua : const Color(0xff697cb1),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (rows.length > 1)
                Slider(
                  activeColor: aqua,
                  value: index.toDouble(),
                  max: rows.length - 1.0,
                  divisions: rows.length - 1,
                  onChanged: (v) => setState(() => index = v.round()),
                ),
              const Text(
                'Newest first · spread is median absolute deviation. Camera estimates include pauses.',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
          featured: true,
        ),
        Text(
          '${active.entry.reps} reps · ${active.profile.key.load} kg external · effort ${active.effort ?? "—"} / 10',
        ),
        if (active.target != null)
          Text('Planned ${active.target} · completed ${active.entry.reps}'),
        if (earlier != null)
          Text(
            'Previous · ${stamp(earlier.entry.time)} · ${vals[index + 1].toStringAsFixed(2)}$unit',
          ),
        FilledButton.icon(
          onPressed: () => open(active, earlier, false),
          icon: const Icon(Icons.timeline),
          label: Text(
            earlier == null
                ? 'Investigate selected set'
                : 'Compare with previous set',
          ),
        ),
        OutlinedButton(
          onPressed: () => open(active, null, true),
          child: const Text('Open original workout report'),
        ),
        Text('Coaching history', style: Theme.of(context).textTheme.titleLarge),
        if (issues.isEmpty)
          const Text('No timed corrections available for these sets.'),
        for (final issue in issues)
          ListTile(
            title: Text(issue.key),
            subtitle: Text('${issue.value} issued cues across matched sets'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(
              rows.firstWhere((s) => s.prompts.contains(issue.key)),
              null,
              false,
            ),
          ),
        TextButton.icon(
          onPressed: () => export(rows),
          icon: const Icon(Icons.file_download_outlined),
          label: const Text('Export matched sets · CSV'),
        ),
        TextButton.icon(
          onPressed: () => export(rows, pdf: true),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: const Text('Save technique report · PDF'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Technique Passport')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          DropdownButton<Lift>(
            value: lift,
            isExpanded: true,
            items: [
              for (final l in Lift.values)
                if (!l.timed) DropdownMenuItem(value: l, child: Text(l.title)),
            ],
            onChanged: (l) {
              if (l != null) {
                lift = l;
                refresh();
              }
            },
          ),
          ModeStrip(
            const ['30 days', '90 days', '1 year'],
            [30, 90, 365].indexOf(days),
            (n) {
              days = [30, 90, 365][n];
              refresh();
            },
          ),
          const Text('Up to 120 saved sets per exercise'),
          FutureBuilder<List<SessionMark>>(
            future: history,
            builder: (_, s) {
              if (s.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (s.hasError) {
                return TextButton(
                  onPressed: refresh,
                  child: const Text('Could not load reports · Retry'),
                );
              }
              return buildMarks(s.requireData);
            },
          ),
          TextButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MotionStudio(widget.j, initial: lift),
                ),
              );
              if (mounted) refresh();
            },
            child: const Text('Choose a personal reference'),
          ),
          TextButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => Lab(widget.j, initial: lift)),
              );
              if (mounted) refresh();
            },
            child: const Text('Open Movement Lab'),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: widget.j.readBook(Book.practice),
            builder: (_, snapshot) {
              final rows =
                  snapshot.data
                      ?.where((e) => e['lift'] == lift.name)
                      .toList() ??
                  [];
              return ExpansionTile(
                title: Text('Saved practice · ${rows.length}'),
                children: [
                  for (final r in rows)
                    ListTile(
                      title: Text(
                        stamp(DateTime.fromMillisecondsSinceEpoch(r['stamp'])),
                      ),
                      subtitle: Text(
                        '${r["variation"]} · ${r["reps"]} reps · ${r["seconds"]} s',
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete practice summary',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await widget.j.amend(
                            Book.practice,
                            (items) => items.removeWhere(
                              (x) => x['stamp'] == r['stamp'],
                            ),
                          );
                          if (mounted) refresh();
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
