import 'blocks.dart';

import 'creator.dart';
import 'passport.dart';
import 'motion_studio.dart';
import '../data/plan_progress.dart';
import 'first_session.dart';
import '../vision/captions.dart';
import 'lab.dart';
import 'dashboard.dart';
import '../data/recap.dart' show bestSets;
import 'ask.dart';
import '../data/gear.dart';
import 'notes.dart';
import 'planner.dart';
import 'recap.dart';
import 'guide.dart';
import 'sync.dart';
import 'design.dart';
import 'analytics.dart';
import 'twin.dart';
import '../vision/loading.dart';
import 'metrics.dart';

import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../vision/motion.dart';
import 'body.dart';
import 'live.dart';

class Shell extends StatefulWidget {
  const Shell(this.journal, {super.key});
  final Journal journal;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  Journal get j => widget.journal;
  int page = 0;
  Lift lift = Lift.squat;
  String query = '';
  Gear? gear;
  String? muscle;
  int collection = 0;
  static const labels = [
    'Home',
    'Library',
    'Muscles',
    'History',
    'Profile',
    'Settings',
  ];
  static const icons = [
    Icons.dashboard_rounded,
    Icons.grid_view_rounded,
    Icons.accessibility_new_rounded,
    Icons.history_rounded,
    Icons.person_rounded,
  ];
  ColorScheme get colors => Theme.of(context).colorScheme;
  void go(int index) => setState(() {
    pulse(context);
    FocusScope.of(context).unfocus();
    page = index;
    filter = null;
    daysBack = 0;
    oldest = false;
    pageSize = 20;
    draft = null;
    query = '';
  });
  Future<void> live([Lift? direct]) async {
    pulse(context, confirm: true);
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => Live(j, direct ?? (page == 0 ? null : lift)),
      ),
    );
    if (mounted && saved == true) go(3);
  }

  Widget analyticsButton() => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: FilledButton.tonalIcon(
      icon: const Icon(Icons.insights),
      label: const Text('Workout analytics'),
      onPressed: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => AnalyticsPage(j))),
    ),
  );
  Widget panel(Widget child, {bool hero = false}) =>
      TrainingSurface(child, featured: hero);
  Widget headline(String text) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 14),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
      ),
    ),
  );
  Widget stat(String n, String text) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            n,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
        ),
        Text(text, textAlign: TextAlign.center),
      ],
    ),
  );
  Widget start() => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: mint,
      foregroundColor: const Color(0xff08261f),
    ),
    onPressed: live,
    icon: const Icon(Icons.play_arrow_rounded, size: 26),
    label: const Text('Start workout'),
  );
  Lift? filter;
  int daysBack = 0;
  bool oldest = false;
  int pageSize = 20;
  List<Widget> logbook() {
    if (j.entries.isEmpty) return [records(j.entries)];
    final d = DateTime.now();
    final from = DateTime(d.year, d.month, d.day - daysBack + 1);
    final rows = j.entries
        .where(
          (e) =>
              (filter == null || filter == e.lift) &&
              (daysBack == 0 || !e.time.isBefore(from)),
        )
        .toList();
    final sorted = oldest ? rows.reversed : rows;
    return [
      DropdownButtonFormField<Lift>(
        key: ValueKey(filter),
        initialValue: filter,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Filter exercise'),
        hint: const Text('All exercises'),
        items: [
          const DropdownMenuItem<Lift>(child: Text('All exercises')),
          for (final l in Lift.values)
            if (j.entries.any((e) => e.lift == l))
              DropdownMenuItem(value: l, child: Text(l.title)),
        ],
        onChanged: (v) => setState(() {
          filter = v;
          pageSize = 20;
        }),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final n in [0, 7, 30, 90])
            ChoiceChip(
              label: Text(n == 0 ? 'All time' : '${n}d'),
              selected: daysBack == n,
              onSelected: (_) => setState(() {
                daysBack = n;
                pageSize = 20;
              }),
            ),
          ActionChip(
            label: Text(oldest ? 'Oldest first' : 'Newest first'),
            onPressed: () => setState(() => oldest = !oldest),
          ),
        ],
      ),
      if (rows.isEmpty)
        const Text('No sets match these filters.')
      else ...[
        Text(
          '${rows.length} sets · ${rows.fold<int>(0, (a, b) => a + b.reps)} reps · ${clock(rows.fold<int>(0, (a, b) => a + b.seconds))}',
        ),
        records(sorted.take(pageSize)),
        if (rows.length > pageSize)
          TextButton(
            onPressed: () => setState(() => pageSize += 20),
            child: const Text('Load more sets'),
          ),
      ],
    ];
  }

  Widget records(Iterable<Entry> rows) => panel(
    rows.isEmpty
        ? Column(
            children: [
              Icon(Icons.timer_outlined, color: colors.primary, size: 32),
              const SizedBox(height: 10),
              const Text('No saved sets yet'),
              TextButton(
                onPressed: () => go(1),
                child: const Text('Choose an exercise'),
              ),
            ],
          )
        : Column(
            children: [
              for (final e in rows)
                ListTile(
                  onTap: () async {
                    final r = await j.report(e);
                    if (!mounted) return;
                    if (r != null) {
                      await showMetrics(context, r, journal: j, lift: e.lift);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'No movement report for this earlier set.',
                          ),
                        ),
                      );
                    }
                  },
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: e.lift.timed
                        ? const Icon(Icons.timer_outlined)
                        : Text('${e.reps}'),
                  ),
                  title: Text(e.lift.title),
                  subtitle: Text(
                    '${MaterialLocalizations.of(context).formatShortDate(e.time)}  ·  ${TimeOfDay.fromDateTime(e.time).format(context)}   ·   ${clock(e.seconds)}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Set notes and effort',
                    icon: const Icon(Icons.edit_note),
                    onPressed: () => editNote(context, j, e),
                  ),
                ),
            ],
          ),
  );
  Widget selector() => DropdownButtonFormField<Lift>(
    key: ValueKey(lift),
    initialValue: lift,
    itemHeight: null,
    isExpanded: true,
    decoration: const InputDecoration(
      labelText: 'Exercise',
      border: OutlineInputBorder(),
    ),
    items: [
      for (final x in Lift.values)
        DropdownMenuItem(value: x, child: Text(x.title)),
    ],
    onChanged: (x) => setState(() => lift = x!),
  );
  Widget shortcut(String title, IconData icon, Color tone, VoidCallback open) =>
      Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            pulse(context);
            open();
          },
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: tone.withAlpha(28),
                      child: Icon(icon, color: tone),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.north_east_rounded,
                      size: 19,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
        ),
      );
  List<Widget> home() {
    final now = DateTime.now();
    final date = localDay(now);
    final upcoming =
        j.schedule.keys.where((day) => !day.isBefore(date)).toList()..sort();
    final next = upcoming.firstOrNull;
    final today = next == date
        ? compareSchedule({date: j.schedule[date]!}, j.entries)[date]
        : null;
    final days = [
      for (int i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];
    final recent = j.entries
        .where((e) => !e.time.isBefore(days.first) && !e.time.isAfter(now))
        .toList();
    final totals = [
      for (final d in days)
        recent
            .where((e) => DateUtils.isSameDay(e.time, d))
            .fold(0, (a, b) => a + b.seconds),
    ];
    final first = j.entries.isEmpty;
    final featured = first ? Lift.lateral : j.entries.first.lift;
    final launch = panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (ctx, box) {
              final narrow =
                  box.maxWidth < 245 ||
                  MediaQuery.textScalerOf(ctx).scale(16) > 20;
              final intro = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.center_focus_strong, color: aqua, size: 18),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'LIVE COACH',
                          style: TextStyle(
                            color: aqua,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    first ? 'Your first set' : 'Train with AI',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.9,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    first
                        ? 'Allow camera access, step into view and tap Start.'
                        : 'Auto-detect exercises and follow live form cues.',
                    style: const TextStyle(
                      color: Color(0xffd1dfea),
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                ],
              );
              final figure = Semantics(
                label: 'Open interactive muscle guide for ${featured.title}',
                button: true,
                child: GestureDetector(
                  onTap: () {
                    lift = featured;
                    go(2);
                  },
                  child: SizedBox(
                    height: 184,
                    child: CustomPaint(
                      painter: const Orbit(),
                      child: Body(featured, compact: true, twin: j.twin),
                    ),
                  ),
                ),
              );
              return narrow
                  ? intro
                  : Row(
                      children: [
                        Expanded(flex: 6, child: intro),
                        Expanded(flex: 5, child: figure),
                      ],
                    );
            },
          ),
          const SizedBox(height: 12),
          start(),
          TextButton.icon(
            icon: const Icon(Icons.fullscreen),
            label: const Text('Gym mode · 5 s clear view'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => Live(j, null, gym: true)),
            ),
          ),
          if (first)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Video stays on your phone. No setup needed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xffc4d5e5), fontSize: 13),
              ),
            ),
        ],
      ),
      hero: true,
    );
    final week = first
        ? panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Camera setup',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                for (final tip in [
                  (Icons.phone_android_rounded, 'Prop your phone upright.'),
                  (Icons.wb_sunny_outlined, 'Face a light source.'),
                  (
                    Icons.accessibility_new_rounded,
                    'Keep hands and feet in frame.',
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: colors.primary.withAlpha(25),
                          child: Icon(tip.$1, size: 20, color: colors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(tip.$2)),
                      ],
                    ),
                  ),
              ],
            ),
          )
        : panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Last 7 days',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Open workout analytics',
                      onPressed: analytics,
                      icon: Icon(Icons.insights_rounded, color: colors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    stat('${recent.length}', 'Sets'),
                    stat('${recent.fold(0, (a, e) => a + e.reps)}', 'Reps'),
                    stat(
                      clock(recent.fold(0, (a, e) => a + e.seconds)),
                      'Time',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                WeekBars(days, totals),
                const SizedBox(height: 10),
                Text(
                  'Active time   ·   ${totals.where((t) => t > 0).length} of 7 days',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
    final last = j.entries.firstOrNull;
    final best = last == null ? null : bestSets(j.entries)[last.lift];
    String amount(Entry e) => e.lift.timed ? '${e.seconds}s' : '${e.reps} reps';
    final sections = <String, Widget>{
      'Routine': panel(
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.playlist_add_check_circle_outlined),
          title: const Text('My routine'),
          subtitle: Text(
            j.routine.isEmpty
                ? 'Build a sequence of sets'
                : '${j.routine.length} sets · starts with ${j.routine.first.lift.title}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final finished = await Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => Planner(j)),
            );
            if (mounted && finished == true) go(3);
          },
        ),
      ),

      'Weekly view': week,
      if (j.favourites.isNotEmpty)
        'Favourites': panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              headline('Favourites'),
              Wrap(
                spacing: 8,
                children: [
                  for (final item in j.favourites)
                    ActionChip(
                      avatar: const Icon(Icons.play_arrow),
                      label: Text(item.title),
                      onPressed: () => live(item),
                    ),
                ],
              ),
            ],
          ),
        ),
      if (last != null)
        'Last exercise': panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('LAST SET'),
              headline(last.lift.title),
              Text(
                '${amount(last)} · ${clock(last.seconds)}${best == null ? "" : " · Best count: ${amount(best)}"}',
              ),
              if (recent.isNotEmpty)
                Text(
                  'Last 7 days · ${recent.where((e) => e.reps > 0 || e.lift.timed && e.seconds > 0).map((e) => e.lift.primary).toSet().join(" · ")}',
                ),
              TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  builder: (_) => Ask(j, last.lift),
                ),
                child: const Text('Review technique'),
              ),
            ],
          ),
        ),
      'Explore': AdaptiveCards(
        [
          shortcut(
            'Digital twin',
            Icons.accessibility_new_rounded,
            colors.secondary,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => TwinPage(j)),
            ),
          ),
          shortcut(
            'Workout analytics',
            Icons.stacked_line_chart_rounded,
            colors.primary,
            analytics,
          ),
        ],
        minimum: 130,
        limit: 2,
      ),

      if (!first)
        'Recent sets': Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [headline('Recent sets'), records(j.entries.take(3))],
        ),
    };
    return [
      launch,
      if (first)
        ListTile(
          leading: const Icon(Icons.school_outlined),
          title: const Text('First workout'),
          subtitle: const Text('Choose a focus and practise with the camera'),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => FirstSession(j)),
          ),
        ),
      if (next != null)
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month),
                title: Text(
                  today != null
                      ? 'Scheduled today'
                      : 'Next · ${MaterialLocalizations.of(context).formatMediumDate(next)}',
                ),
                subtitle: Text(
                  today != null
                      ? 'Estimated · ${today.summary}'
                      : '${j.schedule[next]!.length} sets · ${j.schedule[next]!.first.lift.title} first',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Planner(j, initial: j.schedule[next]),
                  ),
                ),
              ),
              if (today != null &&
                  today.logged > 0 &&
                  today.unlogged.isNotEmpty &&
                  j.pending == null)
                OutlinedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Planner(j, initial: today.unlogged),
                    ),
                  ),
                  child: Text(
                    'Review unlogged sets (${today.unlogged.length})',
                  ),
                ),
            ],
          ),
        ),
      if (j.pending case final c?)
        panel(
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.play_circle_outline),
            title: const Text('Continue routine'),
            subtitle: Text(
              '${c.done.length} of ${c.plan.length} saved · ${c.next.description}',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    Live(j, c.next.lift, plan: c.plan, checkpoint: c),
              ),
            ),
          ),
        ),
      OutlinedButton.icon(
        icon: const Icon(Icons.center_focus_strong),
        label: const Text('Movement Lab'),
        onPressed: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => Lab(j))),
      ),
      TrainingSurface(
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(
            Icons.multiline_chart_rounded,
            color: aqua,
            size: 32,
          ),
          title: const Text(
            'Motion Studio',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
          subtitle: const Text(
            'Compare sets · Replay angles · Practice',
            style: TextStyle(color: Colors.white70),
          ),
          trailing: const Icon(Icons.arrow_forward_rounded, color: aqua),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MotionStudio(j)),
          ),
        ),
        featured: true,
      ),
      OutlinedButton.icon(
        icon: const Icon(Icons.show_chart),
        label: const Text('Technique Passport'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => Passport(j)),
        ),
      ),
      OutlinedButton.icon(
        icon: const Icon(Icons.add_circle_outline),
        label: const Text('Exercise Creator'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => Creator(j)),
        ),
      ),
      OutlinedButton.icon(
        icon: const Icon(Icons.calendar_month),
        label: const Text('Training blocks'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => Blocks(j)),
        ),
      ),
      manual(),
      if (first) week,
      for (final name in j.modules)
        if (sections.containsKey(name) && !(first && name == 'Weekly view'))
          sections[name]!,
      TextButton.icon(
        onPressed: () => editDashboard(context, j),
        icon: const Icon(Icons.tune),
        label: const Text('Customize home'),
      ),
    ];
  }

  Widget manual() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextButton.icon(
      icon: const Icon(Icons.grid_view_rounded),
      label: const Text('Choose an exercise'),
      onPressed: () => go(1),
    ),
  );
  void analytics() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => AnalyticsPage(j)),
  );
  List<Widget> library() {
    final matches = discover(
      gear,
      query,
      muscle: muscle,
      selection: switch (collection) {
        1 => j.favourites,
        2 => j.entries.map((e) => e.lift).toSet().take(6),
        _ => null,
      },
    );
    final groups =
        Lift.values
            .expand(
              (x) => [x.primary, x.secondary, ...anatomy[x]!.map((e) => e.$1)],
            )
            .toSet()
            .toList()
          ..sort();
    return [
      TextField(
        onChanged: (v) => setState(() => query = v.toLowerCase().trim()),
        decoration: const InputDecoration(
          filled: true,
          prefixIcon: Icon(Icons.search),
          hintText: 'Exercise or muscle',
          border: OutlineInputBorder(
            borderSide: BorderSide.none,
            borderRadius: BorderRadius.all(Radius.circular(18)),
          ),
        ),
      ),
      const SizedBox(height: 18),
      DropdownButton<Gear>(
        hint: const Text('All equipment'),
        value: gear,
        isExpanded: true,
        itemHeight: null,
        items: [
          const DropdownMenuItem<Gear>(
            value: null,
            child: Text('All equipment'),
          ),
          for (final g in Gear.values)
            DropdownMenuItem(value: g, child: Text(g.label)),
        ],
        onChanged: (v) => setState(() => gear = v),
      ),
      DropdownButton<String>(
        value: muscle,
        hint: const Text('All muscles'),
        isExpanded: true,
        itemHeight: null,
        items: [
          const DropdownMenuItem<String>(
            value: null,
            child: Text('All muscles'),
          ),
          for (final g in groups) DropdownMenuItem(value: g, child: Text(g)),
        ],
        onChanged: (v) => setState(() => muscle = v),
      ),
      ModeStrip(
        const ['All', 'Pinned', 'Recent'],
        collection,
        (v) => setState(() => collection = v),
      ),
      if (gear != null)
        const Text(
          'Selected manually. Check the movement guide and confirm resistance before training. Some variations have no loading estimate.',
        ),
      if (matches.isEmpty) const Text('No matching exercise'),
      AdaptiveCards([
        for (final x in matches)
          Material(
            color: colors.surface,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: IconButton(
                  tooltip: j.favourites.contains(x)
                      ? 'Unpin ${x.title}'
                      : 'Pin ${x.title}',
                  icon: Icon(
                    j.favourites.contains(x) ? Icons.star : Icons.star_outline,
                    color: colors.primary,
                  ),
                  onPressed: () async {
                    try {
                      await j.toggleFavourite(x);
                    } catch (_) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Could not update favourites.'),
                          ),
                        );
                      }
                    }
                  },
                ),
                title: Text(x.title),
                subtitle: Text('${x.primary} · ${x.secondary}\n${x.view}'),
                trailing: IconButton(
                  tooltip: 'Start ${x.title}',
                  icon: Icon(
                    Icons.play_circle_fill_rounded,
                    color: colors.primary,
                    size: 32,
                  ),
                  onPressed: () => live(x),
                ),
                onTap: () {
                  lift = x;
                  go(2);
                },
              ),
            ),
          ),
      ], minimum: 300),
    ];
  }

  List<Widget> muscles() => [
    selector(),
    MotionGuide(lift, key: ValueKey(lift)),
    OutlinedButton.icon(
      icon: const Icon(Icons.question_answer_outlined),
      label: const Text("Ask about this exercise"),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => Ask(j, lift),
      ),
    ),
    const SizedBox(height: 16),
    panel(
      Column(
        children: [
          SizedBox(
            height: 476,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Body(
                lift,
                twin: j.twin,
                days: muscleDays(j.entries, DateTime.now()),
                discover: (name) {
                  go(1);
                  setState(() {
                    muscle = name;
                    gear = null;
                    collection = 0;
                  });
                },
              ),
            ),
          ),
          const Text(
            'Drag to rotate · Pinch to zoom · Tap to inspect',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            children: [
              Text('●  ${lift.primary}', style: const TextStyle(color: mint)),
              Text(
                '●  ${lift.secondary}',
                style: const TextStyle(color: violet),
              ),
            ],
          ),
        ],
      ),
      hero: true,
    ),
    for (final role in Role.values)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          '${role.name.toUpperCase()}  ·  ${anatomy[lift]!.where((m) => m.$2 == role).map((m) => m.$1).join(", ")}',
        ),
      ),
    const Text(
      'Exercise targets only. The model highlights primary and supporting muscles. It cannot measure muscle tension or activation.',
    ),
    const SizedBox(height: 16),
    start(),
  ];
  Future<void> update(Future<void> operation) async {
    try {
      await operation;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save changes.')),
        );
      }
    }
  }

  List<Widget> profile() => [
    panel(
      Column(
        children: [
          CircleAvatar(
            radius: 34,
            child: Text(
              j.name.isEmpty ? 'M' : j.name.characters.first.toUpperCase(),
              style: const TextStyle(fontSize: 28),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: j.name,
            maxLength: 32,
            decoration: const InputDecoration(labelText: 'Display name'),
            onFieldSubmitted: (v) => update(j.preferences(user: v.trim())),
            onChanged: (v) => draft = v,
          ),
          TextButton.icon(
            onPressed: () => editBody(context, j),
            icon: const Icon(Icons.straighten),
            label: const Text('Body & resistance'),
          ),
          FilledButton(
            onPressed: () async {
              FocusScope.of(context).unfocus();
              await update(j.preferences(user: (draft ?? j.name).trim()));
              if (mounted) go(0);
            },
            child: const Text('Save profile'),
          ),
        ],
      ),
    ),
    panel(
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.settings_outlined),
        title: const Text('Settings'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => go(5),
      ),
    ),
  ];
  String? draft;
  List<Widget> settings() => [
    panel(
      Column(
        children: [
          DropdownButtonFormField(
            initialValue: j.theme,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(labelText: 'Appearance'),
            items: [
              for (final mode in ThemeMode.values)
                DropdownMenuItem(
                  value: mode,
                  child: Text(mode.name.toUpperCase()),
                ),
            ],
            onChanged: (v) => update(j.preferences(mode: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Prefer front camera'),
            value: j.front,
            onChanged: (v) => update(j.preferences(selfie: v)),
          ),
        ],
      ),
    ),
    panel(
      Column(
        children: [
          DropdownButtonFormField<CaptionLanguage>(
            initialValue: j.captions,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(
              labelText: 'Live correction text',
            ),
            items: [
              for (final l in CaptionLanguage.values)
                DropdownMenuItem(value: l, child: Text(l.label)),
            ],
            onChanged: (v) => update(j.coachOptions(language: v)),
          ),
          const Text(
            'Technique speech uses available local voices with English fallback. Setup and timer speech remain English.',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Fewer corrections'),
            subtitle: const Text(
              'Wait 12 seconds between technique cues instead of 6.5. Skip praise.',
            ),
            value: j.quiet,
            onChanged: (v) => update(j.coachOptions(less: v)),
          ),
        ],
      ),
    ),
    panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headline('Privacy'),
          const Text(
            'Video is processed on this device and discarded. Your device encrypts journal entries and measurements. CSV exports are readable files. Clearing sets removes reports. Clear measurements separately in Profile.',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('Private cloud copy'),
            subtitle: const Text('Manual only • encrypted totals'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => SyncSheet(j),
            ),
          ),
          TextButton(
            onPressed: j.entries.isEmpty
                ? null
                : () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete all saved sets?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (yes == true) await update(j.clear());
                  },
            child: Text('Clear history', style: TextStyle(color: colors.error)),
          ),
        ],
      ),
    ),
    TextButton(
      onPressed: () =>
          showLicensePage(context: context, applicationName: 'MYOVISION AI'),
      child: const Text('Open-source licenses'),
    ),
  ];
  Widget navigation() => Material(
    color: colors.surface,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (ctx, b) {
            final tight =
                b.maxWidth < 355 || MediaQuery.textScalerOf(ctx).scale(12) > 14;
            return Row(
              children: [
                for (int i = 0; i < 5; i++)
                  Expanded(
                    child: Semantics(
                      selected: page.clamp(0, 4) == i,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => go(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedContainer(
                                duration: MediaQuery.disableAnimationsOf(ctx)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                width: 48,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: page.clamp(0, 4) == i
                                      ? colors.primary.withAlpha(32)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  icons[i],
                                  color: page.clamp(0, 4) == i
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                labels[i],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: page.clamp(0, 4) == i
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontSize: tight ? 11 : 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final title = page == 0
        ? (j.name.isEmpty ? 'Today' : 'Hi, ${j.name}')
        : [
            '',
            'Exercise library',
            '3D muscle guide',
            'Workout history',
            'Personal profile',
            'Settings',
          ][page];
    return PopScope(
      canPop: page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) go(page == 5 ? 4 : 0);
      },
      child: Scaffold(
        bottomNavigationBar: navigation(),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: page == 0 || page == 1 ? 1040 : 680,
              ),
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                transitionBuilder: (w, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .025),
                      end: Offset.zero,
                    ).animate(a),
                    child: w,
                  ),
                ),
                child: ListView(
                  key: ValueKey(page),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
                  children: [
                    Row(
                      children: [
                        if (page == 5) BackButton(onPressed: () => go(4)),
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: colors.primary,
                          child: Icon(
                            Icons.graphic_eq_rounded,
                            size: 21,
                            color: colors.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Expanded(
                          child: Text(
                            'MYOVISION AI',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (page != 5)
                          IconButton(
                            tooltip: 'Settings',
                            onPressed: () => go(5),
                            icon: const Icon(Icons.tune_rounded),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 22),
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 32,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.2,
                        ),
                      ),
                    ),
                    ...switch (page) {
                      0 => home(),
                      1 => library(),
                      2 => muscles(),
                      3 => [
                        analyticsButton(),
                        if (j.entries.isNotEmpty)
                          ListTile(
                            leading: const Icon(Icons.calendar_month),
                            title: const Text('Weekly review'),
                            subtitle: const Text(
                              'Daily log and all-time best sets',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => Recap(j)),
                            ),
                          ),
                        ...logbook(),
                      ],
                      4 => profile(),
                      _ => settings(),
                    },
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

Map<String, int> muscleDays(Iterable<Entry> entries, DateTime now) {
  final seen = <String, Set<DateTime>>{};
  final start = DateTime(now.year, now.month, now.day - 27);
  for (final e in entries) {
    if (e.time.isBefore(start) ||
        e.time.isAfter(now) ||
        (e.lift.timed ? e.seconds : e.reps) < 1) {
      continue;
    }
    final day = DateUtils.dateOnly(e.time);
    for (final name in functions.keys) {
      if (anatomy[e.lift]!.any((m) => m.$1 == regionName(name, e.lift))) {
        (seen[name] ??= {}).add(day);
      }
    }
  }
  return seen.map((name, dates) => MapEntry(name, dates.length));
}
