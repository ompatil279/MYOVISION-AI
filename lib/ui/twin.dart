import 'compare.dart';

import 'package:material_ui/material_ui.dart';

import '../data/analytics.dart';
import '../data/journal.dart';
import '../data/twin.dart';
import '../vision/motion.dart';
import '../vision/twin.dart';
import 'body.dart';
import 'metrics.dart' show editBody;

const _gap = SizedBox(height: 14);

class TwinPage extends StatefulWidget {
  const TwinPage(this.journal, {super.key});
  final Journal journal;
  @override
  State<TwinPage> createState() => _TwinPageState();
}

class _TwinPageState extends State<TwinPage> {
  late final data = twinHistory(widget.journal);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<TwinSet>>(
    future: data,
    builder: (ctx, s) {
      if (!s.hasData) {
        return Scaffold(
          appBar: AppBar(title: Text('Digital twin')),
          body: Center(
            child: s.hasError
                ? Text('Unable to load saved movement.')
                : const CircularProgressIndicator(),
          ),
        );
      }
      return TwinView(widget.journal, s.requireData);
    },
  );
}

class TwinView extends StatefulWidget {
  const TwinView(this.journal, this.records, {super.key, this.initial = 0});
  final Journal journal;
  final List<TwinSet> records;
  final int initial;
  @override
  State<TwinView> createState() => _TwinViewState();
}

class _TwinViewState extends State<TwinView> {
  ColorScheme get colors => Theme.of(context).colorScheme;
  TextStyle get _hint =>
      TextStyle(fontSize: 14, height: 1.4, color: colors.onSurfaceVariant);
  Journal get j => widget.journal;
  late Twin draft = j.twin;
  late int tab = widget.initial;
  late Lift lift = widget.records.firstOrNull?.entry.lift ?? Lift.squat;
  int selected = 0;
  bool busy = false;
  Widget box(List<Widget> children) => Material(
    color: colors.surface,
    borderRadius: BorderRadius.circular(20),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
  Widget title(String s) =>
      Text(s, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold));
  String quantity(double? x, String unit) =>
      x == null ? 'Unset' : '${x.toStringAsFixed(1)} $unit';
  Future<void> save() async {
    setState(() => busy = true);
    try {
      await j.saveTwin(draft);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Twin saved on this device.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save changes.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void arc(double? value) {
    final arcs = {...draft.arcs};
    if (value == null) {
      arcs.remove(lift.name);
    } else {
      arcs[lift.name] = value;
    }
    setState(() => draft = Twin.read({...draft.encode(), 'arcs': arcs}));
  }

  Future<void> compare(TwinSet current, List<TwinSet> options) async {
    final other = await showModalBottomSheet<TwinSet>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Choose another recording')),
            for (final s in options)
              ListTile(
                title: Text('Set #${s.summary.id} · ${stamp(s.entry.time)}'),
                onTap: () => Navigator.pop(ctx, s),
              ),
          ],
        ),
      ),
    );
    if (!mounted || other == null) return;
    try {
      Future<List<PoseClip>> read(TwinSet set) async => PoseClip.read(
        set.summary.id,
        lift,
        (await j.report(set.entry))?['heat'],
      );
      final a = await read(current), b = await read(other);
      if (!mounted) return;
      if (a.isEmpty || b.isEmpty) throw StateError('Missing samples');
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Compare(current.entry.lift, draft, a, b),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Choose two sets with playable samples.'),
          ),
        );
      }
    }
  }

  Future<void> replay(TwinSet set) async {
    final data = await j.report(set.entry);
    if (!mounted || data?['heat'] == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HeatReplay(data!['heat'], twin: draft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sets = widget.records.where((s) => s.entry.lift == lift).toList();
    final current = sets.isEmpty ? null : sets[selected];
    final options = sets.where((s) => s.heat && s != current).toList();
    final ref = Reference.matched(lift, draft, sets.skip(selected).toList());
    final cm = j.height;
    final arcValue = draft.arcs[lift.name];
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          title: Text('Digital twin'),
          actions: [
            TextButton(
              onPressed: busy || draft == j.twin ? null : save,
              child: Text(
                busy ? 'Saving…' : 'Save',
                style: TextStyle(
                  color: draft == j.twin
                      ? colors.onSurfaceVariant
                      : colors.primary,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    for (int i = 0; i < 3; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ChoiceChip(
                            showCheckmark: false,
                            label: Text(['Model', 'Body', 'Patterns'][i]),
                            selected: tab == i,
                            selectedColor: colors.primary,
                            labelStyle: TextStyle(
                              color: tab == i
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context).colorScheme.onSurface,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (_) => setState(() => tab = i),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  key: ValueKey(tab),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                  children: [
                    _gap,
                    if (tab != 1) ...[
                      DropdownButton<Lift>(
                        itemHeight: null,
                        isExpanded: true,
                        value: lift,
                        items: [
                          for (final l in Lift.values)
                            DropdownMenuItem(value: l, child: Text(l.title)),
                        ],
                        onChanged: (x) => setState(() {
                          lift = x!;
                          selected = 0;
                        }),
                      ),
                      if (current != null)
                        DropdownButton<int>(
                          itemHeight: null,
                          isExpanded: true,
                          value: selected,
                          items: [
                            for (int i = 0; i < sets.length; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text(
                                  'Set #${sets[i].summary.id}   ·   ${stamp(sets[i].entry.time)}',
                                  style: _hint,
                                ),
                              ),
                          ],
                          onChanged: (x) => setState(() => selected = x!),
                        ),
                      _gap,
                    ],
                    if (tab == 0) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: SizedBox(
                          height: 466,
                          child: Body(
                            lift,
                            twin: draft,
                            frame: current?.preview,
                            guide: current?.preview == null,
                          ),
                        ),
                      ),
                      _gap,
                      if (current?.heat == true) ...[
                        FilledButton.icon(
                          onPressed: () => replay(current!),
                          icon: const Icon(Icons.play_arrow),
                          label: Text('Replay in 3D'),
                        ),
                        if (options.isNotEmpty)
                          OutlinedButton(
                            onPressed: () => compare(current!, options),
                            child: const Text('Compare recordings'),
                          ),
                        _gap,
                        Text(
                          'First clip at midpoint. Replay uses current proportions and the original estimated demand. Missing joints may follow the rest pose.',
                          style: _hint,
                        ),
                      ] else
                        Text(
                          'Neutral anatomy guide. Enable 3D replay in camera options before your set to save poses.',
                          style: _hint,
                        ),
                      _gap,
                      box([
                        title('Your profile'),
                        _gap,
                        Text(
                          '${quantity(cm, "cm")}    /    ${quantity(j.weight, "kg")}    /    ${sets.length} saved sets',
                          style: _hint,
                        ),
                        _gap,
                        Text(
                          'Approximate anatomy for movement review. This is a simplified visual model, unsuitable for clinical assessment.',
                          style: _hint,
                        ),
                      ]),
                    ],
                    if (tab == 1) ...[
                      box([
                        title('Body measurements'),
                        _gap,
                        Text(
                          '${quantity(cm, "cm")}    /    ${quantity(j.weight, "kg")}',
                          style: TextStyle(
                            fontSize: 22,
                            color: colors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await editBody(context, j);
                            if (mounted) setState(() {});
                          },
                          child: Text('Edit measurements & resistance'),
                        ),
                        Text(
                          'Height sets the approximate scale. Weight informs supported body-weight exercises. The viewer automatically fits your model to the screen.',
                          style: _hint,
                        ),
                      ]),
                      _gap,
                      box([
                        title('Limb proportions'),
                        _gap,
                        Text(
                          'Adjust both sides together. 100% follows the reference model. Lengths are approximate.',
                          style: _hint,
                        ),
                        _gap,
                        for (int i = 0; i < 4; i++) ...[
                          Text(
                            '${Twin.labels[i]}    ·    ${(draft.ratios[i] * 100).round()}%${cm == null ? "" : "    /    ${quantity(draft.length(i, cm), "cm")}"}',
                          ),
                          Slider(
                            value: draft.ratios[i],
                            min: .85,
                            max: 1.15,
                            divisions: 30,
                            activeColor: colors.primary,
                            onChanged: (v) => setState(
                              () => draft = Twin.read({
                                ...draft.encode(),
                                'ratios': [...draft.ratios]..[i] = v,
                              }),
                            ),
                          ),
                        ],
                        TextButton(
                          onPressed: () => setState(
                            () => draft = Twin.read({'arcs': draft.arcs}),
                          ),
                          child: Text('Reset proportions'),
                        ),
                      ]),
                      _gap,
                      box([
                        title('Estimated loading'),
                        _gap,
                        Text(
                          'Forearm reach ×${draft.lever(false, cm).toStringAsFixed(2)}   ·   Full arm ×${draft.lever(true, cm).toStringAsFixed(2)}',
                          style: TextStyle(color: colors.primary),
                        ),
                        _gap,
                        Text(
                          'Saved reach factors adjust future dumbbell estimates when resistance is available. Grip and recorded results stay unchanged. These factors are experimental.',
                          style: _hint,
                        ),
                      ]),
                    ],
                    if (tab == 2) ...[
                      box([
                        title(
                          lift.timed
                              ? 'Hold history'
                              : '${lift.joint} movement',
                        ),
                        _gap,
                        if (!lift.timed) ...[
                          Text(
                            'Reference   ${displayValue("range", ref.range)}',
                            style: TextStyle(
                              fontSize: 24,
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          _gap,
                          Text(
                            arcValue == null
                                ? 'Using your earlier median range when available.'
                                : 'Using your entered comfortable range.',
                            style: _hint,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Use my own range'),
                            value: arcValue != null,
                            onChanged: (v) => arc(
                              v
                                  ? (ref.typical('range') ??
                                            (lift.home - lift.target).abs())
                                        .clamp(1, 180)
                                        .toDouble()
                                  : null,
                            ),
                          ),
                          if (arcValue != null)
                            Slider(
                              min: 1,
                              max: 180,
                              divisions: 179,
                              value: arcValue.clamp(1, 180).toDouble(),
                              label: '${arcValue.round()}°',
                              activeColor: colors.primary,
                              onChanged: arc,
                            ),
                          if (current?.summary.values['range'] != null &&
                              ref.range != null)
                            Text(
                              'Selected set minus reference    ${(current!.summary.values['range']! - ref.range!).toStringAsFixed(1)}°',
                              style: _hint,
                            ),
                          _gap,
                          Text(
                            'A comparison only. This does not prescribe a target or change rep counting.',
                            style: _hint,
                          ),
                        ] else
                          Text(
                            'Compare recorded hold duration with earlier sets.',
                            style: _hint,
                          ),
                      ]),
                      _gap,
                      box([
                        title('Movement patterns'),
                        _gap,
                        Text(
                          'Selected set  /  median of ${ref.prior.length} earlier sets',
                          style: _hint,
                        ),
                        _gap,
                        for (final key in [
                          if (!lift.timed) ...['range', 'speed', 'tempo'],
                          'duration',
                          'stability',
                          'demand',
                        ]) ...[
                          Text(measures[key]!.$1, style: _hint),
                          Wrap(
                            children: [
                              Text(
                                displayValue(key, current?.summary.values[key]),
                                style: TextStyle(
                                  color: colors.primary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '    /    ${displayValue(key, ref.typical(key))}',
                                style: TextStyle(
                                  color: colors.secondary,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          'Medians need three earlier comparable sets among up to 12 matches. Exercise, variation, view, tracked side, equipment and recorded weights must match. Uncertain or older observations stay blank.',
                          style: _hint,
                        ),
                      ]),
                    ],
                    if (draft != j.twin) ...[
                      _gap,
                      Text(
                        'Unsaved changes • Tap Save before leaving.',
                        style: TextStyle(color: colors.primary),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
