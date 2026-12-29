import 'package:flutter/material.dart';

import '../data/garage_store.dart';
import '../domain/export.dart';
import '../domain/garage.dart';
import '../domain/puc.dart';
import 'app_scope.dart';
import 'common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name;
  bool _seeded = false;

  @override
  void dispose() {
    if (_seeded) _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final s = store.garage.settings;
    if (!_seeded) {
      _name = TextEditingController(text: s.garageName);
      _seeded = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SectionHeader('Garage'),
          DropdownButtonFormField<Country>(
            initialValue: s.country,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Country',
              helperText:
                  'Sets the currency and what the expiry reminder '
                  'means: an Indian PUC certificate, or a Philippine '
                  'registration renewal.',
              helperMaxLines: 4,
            ),
            items: [
              for (final c in Country.values)
                DropdownMenuItem<Country>(
                  value: c,
                  child: Text('${c.label} (${c.currency.symbol})'),
                ),
            ],
            onChanged: (c) {
              if (c != null) store.setSettings(s.copyWith(country: c));
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Garage name (optional)',
              helperText: 'Signed at the end of reminder messages.',
            ),
            onChanged: (v) => store.setSettings(s.copyWith(garageName: v)),
          ),
          const SectionHeader('Reminder policy (your own)'),
          Text(
            'How soon to remind and when to suggest the next service. These are '
            'the garage\u2019s own choices, not a legal rule.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          _NumRow(
            label: 'Service interval (months)',
            value: s.serviceIntervalMonths,
            onChanged: (v) =>
                store.setSettings(s.copyWith(serviceIntervalMonths: v)),
          ),
          _NumRow(
            label: 'Service interval (km)',
            value: s.serviceIntervalKm,
            onChanged: (v) =>
                store.setSettings(s.copyWith(serviceIntervalKm: v)),
          ),
          _NumRow(
            label: 'Remind this many days before a due date',
            value: s.reminderLeadDays,
            onChanged: (v) =>
                store.setSettings(s.copyWith(reminderLeadDays: v)),
          ),
          if (s.country == Country.india) _pucSection(context, store, s),
          const SectionHeader('Backup'),
          Text(
            'There is no cloud backup and no sync. Export now and then and keep '
            'the file yourself.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.download_outlined),
            label: const Text('Export (CSV and summary)'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _ExportScreen()),
            ),
          ),
          const SectionHeader('Data'),
          OutlinedButton.icon(
            icon: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            label: Text(
              'Delete all data',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onPressed: () => _confirmDeleteAll(context, store),
          ),
          const SectionHeader('What this app does not do'),
          const _NotList(),
        ],
      ),
    );
  }

  Widget _pucSection(
    BuildContext context,
    GarageStore store,
    GarageSettings s,
  ) {
    final r = s.pucRules;
    final scheme = Theme.of(context).colorScheme;
    void update(PucRuleSet next) =>
        store.setPucRules(next.copyWith(confirmedByUser: false));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('PUC validity (India)'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: r.confirmedByUser
                  ? scheme.outlineVariant
                  : scheme.error.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.confirmedByUser
                    ? 'Confirmed by you.'
                    : 'UNVERIFIED. These periods suggest the next PUC expiry '
                          'only. Check them against the current rule, then tick '
                          'the box.',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: r.confirmedByUser ? scheme.onSurface : scheme.error,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Source: ${PucRuleSet.source}. Effective ${PucRuleSet.effective}. '
                'The reminder always uses the date on the certificate, never '
                'these periods.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _NumRow(
          label: 'BS-I / II / III (months)',
          value: r.bs123Months,
          onChanged: (v) => update(r.copyWith(bs123Months: v)),
        ),
        _NumRow(
          label: 'BS-IV (months)',
          value: r.bs4Months,
          onChanged: (v) => update(r.copyWith(bs4Months: v)),
        ),
        _NumRow(
          label: 'BS-VI private, up to ${r.youngMaxYears} yrs (months)',
          value: r.bs6Private.upToYoungMonths,
          onChanged: (v) => update(
            r.copyWith(bs6Private: r.bs6Private.copyWithMonths(upToYoung: v)),
          ),
        ),
        _NumRow(
          label:
              'BS-VI private, ${r.youngMaxYears}\u2013${r.midMaxYears} yrs (months)',
          value: r.bs6Private.youngToMidMonths,
          onChanged: (v) => update(
            r.copyWith(bs6Private: r.bs6Private.copyWithMonths(youngToMid: v)),
          ),
        ),
        _NumRow(
          label: 'BS-VI private, over ${r.midMaxYears} yrs (months)',
          value: r.bs6Private.overMidMonths,
          onChanged: (v) => update(
            r.copyWith(bs6Private: r.bs6Private.copyWithMonths(overMid: v)),
          ),
        ),
        _NumRow(
          label: 'BS-VI transport, up to ${r.youngMaxYears} yrs (months)',
          value: r.bs6Transport.upToYoungMonths,
          onChanged: (v) => update(
            r.copyWith(
              bs6Transport: r.bs6Transport.copyWithMonths(upToYoung: v),
            ),
          ),
        ),
        _NumRow(
          label:
              'BS-VI transport, ${r.youngMaxYears}\u2013${r.midMaxYears} yrs (months)',
          value: r.bs6Transport.youngToMidMonths,
          onChanged: (v) => update(
            r.copyWith(
              bs6Transport: r.bs6Transport.copyWithMonths(youngToMid: v),
            ),
          ),
        ),
        _NumRow(
          label: 'BS-VI transport, over ${r.midMaxYears} yrs (months)',
          value: r.bs6Transport.overMidMonths,
          onChanged: (v) => update(
            r.copyWith(bs6Transport: r.bs6Transport.copyWithMonths(overMid: v)),
          ),
        ),
        _NumRow(
          label: 'Renewal grace (days before expiry)',
          value: r.renewalGraceDays,
          onChanged: (v) => update(r.copyWith(renewalGraceDays: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('I have checked these against the current rule'),
          value: r.confirmedByUser,
          onChanged: (v) => store.setPucRules(r.copyWith(confirmedByUser: v)),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAll(
    BuildContext context,
    GarageStore store,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'Every vehicle, job card and reminder on this '
          'device will be removed. There is no backup. This cannot be '
          'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    await store.startFresh();
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('All data deleted')));
    }
  }
}

class _NumRow extends StatefulWidget {
  const _NumRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_NumRow> createState() => _NumRowState();
}

class _NumRowState extends State<_NumRow> {
  late final TextEditingController _c;

  @override
  void initState() {
    super.initState();
    _c = TextEditingController(text: widget.value.toString());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: _c,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: widget.label),
        onChanged: (text) {
          final n = int.tryParse(text.trim());
          if (n != null && n >= 0) widget.onChanged(n);
        },
      ),
    );
  }
}

class _NotList extends StatelessWidget {
  const _NotList();

  @override
  Widget build(BuildContext context) {
    const points = <String>[
      'No cloud, no account, no sync. The book lives on this one device, and '
          'there is no automatic backup \u2014 export it yourself.',
      'It does not send any message. It writes reminders and builds links; you '
          'send them from your own WhatsApp or SMS.',
      'It is not an accounting, GST/VAT or tax-filing tool. The total is parts '
          'plus labour, before any tax.',
      'It does not decide if a vehicle is road-legal. It reminds you of dates '
          'you entered; the PUC validity figures are a suggestion you confirm.',
      'In the Philippines it reminds on the registration-renewal date; it does '
          'not track an emission-test certificate or assume how long one is '
          'valid.',
    ];
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in points)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '\u2022  ',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                Expanded(
                  child: Text(
                    p,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ExportScreen extends StatelessWidget {
  const _ExportScreen();

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final csv = exportCardsCsv(store.garage);
    final summary = exportVehicleSummary(store.garage, DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Export')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Summary', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          CopyableBox(summary, copyLabel: 'Copy summary'),
          const SizedBox(height: 20),
          Text(
            'Job cards (CSV)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          CopyableBox(csv, copyLabel: 'Copy CSV'),
        ],
      ),
    );
  }
}
