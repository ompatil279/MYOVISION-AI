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
    page = index;
    draft = null;
    query = '';
  });
  Future<void> live() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => Live(j, page == 0 ? null : lift)),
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
  Widget panel(Widget child, {bool hero = false}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: hero ? null : colors.surface,
      borderRadius: BorderRadius.circular(26),
      gradient: hero
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff102331), Color(0xff113e44)],
            )
          : null,
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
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
    icon: const Icon(Icons.center_focus_strong),
    label: const Text('Start workout'),
  );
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
                      await showMetrics(context, r);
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
                    '${MaterialLocalizations.of(context).formatShortDate(e.time)}  ·  ${TimeOfDay.fromDateTime(e.time).format(context)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(clock(e.seconds)),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
            ],
          ),
  );
  Widget selector() => DropdownButtonFormField<Lift>(
    key: ValueKey(lift),
    initialValue: lift,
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
  List<Widget> home() {
    final now = DateTime.now(), today = DateUtils.dateOnly(now);
    final days = [
      for (int i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    final recent = j.entries.where(
      (e) => !e.time.isBefore(days.first) && !e.time.isAfter(now),
    );
    return [
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'LIVE COACH',
                        style: TextStyle(
                          color: mint,
                          fontSize: 11,
                          letterSpacing: 2,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        lift.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 27,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lift.timed
                            ? 'Timed hold'
                            : '${lift.joint} angle & reps',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: mint,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => go(1),
                        child: const Text('Change exercise'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SizedBox(
                    height: 192,
                    child: Body(lift, compact: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            start(),
            TextButton(
              onPressed: () => go(2),
              child: Text(
                'Track ${lift.title} manually',
                style: const TextStyle(color: mint),
              ),
            ),
          ],
        ),
        hero: true,
      ),
      headline('Last 7 days'),
      panel(
        Column(
          children: [
            Row(
              children: [
                stat('${recent.length}', 'Sets'),
                stat('${recent.fold(0, (a, e) => a + e.reps)}', 'Reps'),
                stat(clock(recent.fold(0, (a, e) => a + e.seconds)), 'Time'),
              ],
            ),
            const Divider(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final d in days)
                  Column(
                    children: [
                      Text('MTWTFSS'[d.weekday - 1]),
                      const SizedBox(height: 6),
                      CircleAvatar(
                        radius: 15,
                        backgroundColor:
                            recent.any((e) => DateUtils.isSameDay(e.time, d))
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                        child: recent.any((e) => DateUtils.isSameDay(e.time, d))
                            ? Icon(
                                Icons.check,
                                size: 16,
                                color: colors.onPrimary,
                              )
                            : Text(
                                '${d.day}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.onSurface,
                                ),
                              ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
      FilledButton.tonalIcon(
        onPressed: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => TwinPage(j))),
        icon: const Icon(Icons.accessibility_new),
        label: const Text('Digital twin'),
      ),
      const SizedBox(height: 10),
      analyticsButton(),
      headline('Recent sets'),
      records(j.entries.take(3)),
    ];
  }

  List<Widget> library() {
    final matches = Lift.values.where(
      (x) => '${x.title} ${x.primary} ${x.secondary}'.toLowerCase().contains(
        query,
      ),
    );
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
      if (matches.isEmpty) const Text('No matching exercise'),
      for (final x in matches)
        panel(
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              child: Icon(
                x.metric == Metric.knee
                    ? Icons.directions_walk
                    : Icons.fitness_center,
              ),
            ),
            title: Text(x.title),
            subtitle: Text('${x.primary} · ${x.secondary}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              lift = x;
              go(2);
            },
          ),
        ),
    ];
  }

  List<Widget> muscles() => [
    selector(),
    const SizedBox(height: 16),
    panel(
      Column(
        children: [
          SizedBox(height: 476, child: Body(lift)),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headline('Privacy'),
          const Text(
            'Video is processed on this device and discarded. Your journal stores set reports, trajectory samples and entered measurements locally. Clearing sets removes reports. Clear measurements separately in Profile.',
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
  @override
  Widget build(BuildContext context) {
    final title = page == 0
        ? (j.name.isEmpty ? 'Your workout' : 'Hi, ${j.name}')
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
        bottomNavigationBar: NavigationBar(
          selectedIndex: page.clamp(0, 4),
          onDestinationSelected: go,
          destinations: [
            for (int i = 0; i < 5; i++)
              NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: ListView(
                  key: ValueKey(page),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
                  children: [
                    Row(
                      children: [
                        if (page == 5) BackButton(onPressed: () => go(4)),
                        Icon(Icons.graphic_eq_rounded, color: colors.primary),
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
                      3 => [analyticsButton(), records(j.entries)],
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
