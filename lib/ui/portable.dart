import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/local_log.dart';
import '../data/portable.dart';
import '../vision/motion.dart';
import 'design.dart';

class PortableVault extends StatefulWidget {
  const PortableVault(this.j, {super.key});
  final Journal j;
  @override
  State<PortableVault> createState() => _VaultState();
}

class _VaultState extends State<PortableVault> {
  static const files = MethodChannel('myovision/reports');
  bool busy = false;
  String status = '';
  Journal get j => widget.j;

  Future<void> run(Future<String?> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '';
    });
    String? message;
    try {
      message = await work();
    } on ArchiveTooLarge {
      message =
          'Limit of 16 MiB or 10,000 sets per file. Select fewer exercises.';
    } on PlatformException {
      message = 'Transfer unavailable. Check storage, access and the 16 MiB file limit.';
    } catch (_) {
      message =
          'Transfer could not be verified. Check the file, version and key.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          status = message ?? 'Cancelled';
        });
      }
    }
  }

  Future<bool> confirm(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(text)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<Set<Lift>?> choose(Map<Lift, int> counts, {int? total}) {
    final selected = counts.keys.toSet();
    return showDialog<Set<Lift>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          title: Text(
            total == null ? 'Back up workout sets?' : 'Restore selected sets?',
          ),
          scrollable: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                total == null
                    ? 'Includes reports, notes and saved movement traces. Store the file locally.'
                    : 'Integrity checked · ${total - counts.values.fold(0, (a, b) => a + b)} already saved. Existing sets stay unchanged.',
              ),
              for (final e in counts.entries)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.key.title),
                  subtitle: Text('${e.value} sets'),
                  value: selected.contains(e.key),
                  onChanged: (checked) => update(() {
                    if (checked == true) {
                      selected.add(e.key);
                    } else {
                      selected.remove(e.key);
                    }
                  }),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, selected),
              child: Text(total == null ? 'Prepare backup' : 'Restore'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> backup() async {
    final counts = <Lift, int>{};
    for (final e in j.entries) {
      counts.update(e.lift, (n) => n + 1, ifAbsent: () => 1);
    }
    final selected = await choose(counts);
    if (selected == null || !mounted) return null;
    final bundle = await WorkoutArchive.create(j, selected);
    if (!mounted) return null;
    bool checked = false;
    final ready = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          scrollable: true,
          title: const Text('Save this recovery key'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Keep it separate from the file. It unlocks only this backup. The app cannot recover it.',
              ),
              const SizedBox(height: 16),
              SelectableText(
                bundle.code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('I saved my key separately'),
                value: checked,
                onChanged: (v) => update(() => checked = v == true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: checked ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Export encrypted file'),
            ),
          ],
        ),
      ),
    );
    if (ready != true || !mounted) return null;
    final saved = await files.invokeMethod<bool>('saveVault', bundle.file);
    return saved == true ? 'Encrypted backup saved. Keep your key safe.' : null;
  }

  Future<String?> restore() async {
    if (!await confirm(
          'Open a local backup?',
          'Choose your own MYOVISION sets file and enter its key. Review the exercises before saving anything.',
          'Choose file',
        ) ||
        !mounted) {
      return null;
    }
    final bytes = await files.invokeMethod<Uint8List>('openVault');
    if (bytes == null || !mounted) return null;
    String input = '';
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter recovery key'),
        content: TextField(
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 64,
          onChanged: (v) => input = v,
          decoration: const InputDecoration(labelText: 'Backup key'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, input),
            child: const Text('Check backup'),
          ),
        ],
      ),
    );
    if (code == null || !mounted) return null;
    final archive = await WorkoutArchive.open(bytes, code);
    final counts = await archive.preview(j);
    if (counts.isEmpty) return 'All ${archive.length} sets are already here.';
    if (!mounted) return null;
    final selected = await choose(counts, total: archive.length);
    if (selected == null || !mounted) return null;
    final n = await archive.restore(j, selected);
    return 'Restored $n sets. Existing sets were preserved.';
  }

  Future<String?> removeBooks() async {
    if (!await confirm(
          'Clear additional logs?',
          'Permanently remove custom exercises, their logs, practice summaries and training blocks. Saved workout sets and any separate backup files are retained.',
          'Delete logs',
        ) ||
        !mounted) {
      return null;
    }
    await j.db.transaction((tx) async {
      for (final b in Book.values) {
        await tx.delete(
          'settings',
          where: 'key=?',
          whereArgs: ['phase4.${b.name}'],
        );
      }
    });
    return 'Additional logs deleted.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Workout vault')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TrainingSurface(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lock_outline, color: aqua, size: 28),
                const SizedBox(height: 16),
                Text(
                  '${j.entries.length} saved sets',
                  style: StudioStyle.display,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Transfer journal sets, notes and saved reports using a key unique to each file.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
            featured: true,
          ),
          if (busy) const LinearProgressIndicator(),
          if (status.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(status),
              ),
            ),
          FilledButton.icon(
            icon: const Icon(Icons.save_alt),
            label: const Text('Create encrypted backup'),
            onPressed: busy || j.entries.isEmpty ? null : () => run(backup),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.restore),
            label: const Text('Restore from file'),
            onPressed: busy ? null : () => run(restore),
          ),
          const SizedBox(height: 16),
          const Text(
            'Choose on-device storage in the picker for a local copy. Cloud locations may sync through their provider.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Version 1 · Up to 16 MiB and 10,000 sets per file. Preferences, plans, custom logs, practice and training blocks stay on this device.',
          ),
          const Divider(height: 32),
          TextButton.icon(
            icon: const Icon(Icons.delete_outline),
            onPressed: busy ? null : () => run(removeBooks),
            label: const Text('Clear additional logs'),
          ),
          const Text(
            'To delete journal sets and reports, use Clear history in Settings. Delete exported files separately.',
          ),
        ],
      ),
    ),
  );
}
