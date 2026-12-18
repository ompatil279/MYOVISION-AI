import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/sync.dart';

class SyncSheet extends StatefulWidget {
  const SyncSheet(this.journal, {super.key});
  final Journal journal;
  @override
  State<SyncSheet> createState() => _SyncSheetState();
}

class _SyncSheetState extends State<SyncSheet> {
  final address = TextEditingController(), token = TextEditingController();
  bool consent = false, busy = false;
  String? status;
  SyncAction action = SyncAction.upload;
  late final summary = totals(widget.journal.entries);
  @override
  void dispose() {
    address.dispose();
    token.dispose();
    super.dispose();
  }

  void reset() => setState(() {
    consent = false;
    status = null;
  });
  Future<void> submit() async {
    if (!consent || busy) return;
    FocusScope.of(context).unfocus();
    final allowed = consent;
    setState(() {
      busy = true;
      consent = false;
      status = null;
    });
    try {
      status = await syncOnce(
        consent: allowed,
        action: action,
        vault: widget.journal.vault,
        server: address.text,
        token: token.text.trim(),
        summary: summary,
      );
    } on FormatException catch (e) {
      status = e.message;
    } catch (_) {
      status = 'Unable to confirm this request. Check the address, token, network and device key.';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Private cloud copy',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Off by default. Send only encrypted totals to your own server. No photos, landmarks, profile or automatic uploads. Only this device key can read the copy.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: address,
            enabled: !busy,
            onChanged: (_) => reset(),
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'HTTPS server'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: token,
            enabled: !busy,
            onChanged: (_) => reset(),
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Server token • never saved',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final a in SyncAction.values)
                ChoiceChip(
                  label: Text(['Sync', 'Read', 'Delete'][a.index]),
                  selected: a == action,
                  onSelected: busy
                      ? null
                      : (_) {
                          action = a;
                          reset();
                        },
                ),
            ],
          ),
          if (action == SyncAction.upload)
            Text(
              '${summary["sets"]} sets   ·   ${summary["reps"]} reps   ·   ${summary["seconds"]} seconds',
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(switch (action) {
              SyncAction.upload =>
                'I agree to replace the remote copy with these totals once.',
              SyncAction.delete => 'Delete the remote copy permanently.',
              SyncAction.read => 'Contact this server once to view my totals.',
            }),
            value: consent,
            onChanged: busy
                ? null
                : (v) => setState(() => consent = v ?? false),
          ),
          FilledButton(
            onPressed: consent && !busy ? submit : null,
            child: Text(
              busy
                  ? 'Working…'
                  : ['Sync once', 'Read once', 'Delete copy'][action.index],
            ),
          ),
          if (status != null) Semantics(liveRegion: true, child: Text(status!)),
          const SizedBox(height: 12),
          const Text(
            'The server sees your network address and request time. Clearing local history leaves the remote copy intact. Delete it separately here.',
          ),
        ],
      ),
    ),
  );
}
