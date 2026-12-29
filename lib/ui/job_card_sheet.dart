import 'package:flutter/material.dart';

import '../domain/jobcard.dart';
import '../domain/money.dart';
import 'app_scope.dart';

/// Edits an **open** job-card draft: odometer, complaints, work done, and the
/// parts and labour lines. Saving closes the draft into a fixed record.
class JobCardSheet extends StatefulWidget {
  const JobCardSheet({required this.cardId, super.key});
  final String cardId;

  @override
  State<JobCardSheet> createState() => _JobCardSheetState();
}

class _JobCardSheetState extends State<JobCardSheet> {
  final _odo = TextEditingController();
  final _complaints = TextEditingController();
  final _work = TextEditingController();
  List<LineItem> _items = <LineItem>[];
  bool _seeded = false;
  String? _error;

  @override
  void dispose() {
    _odo.dispose();
    _complaints.dispose();
    _work.dispose();
    super.dispose();
  }

  void _seedFrom(JobCard card) {
    if (_seeded) return;
    _seeded = true;
    _odo.text = card.odometerKm?.toString() ?? '';
    _complaints.text = card.complaints;
    _work.text = card.workDone;
    _items = List<LineItem>.from(card.items);
  }

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final card = store.garage.cardById(widget.cardId);
    if (card == null || card.isClosed) {
      // Closed or gone while open: nothing to edit here.
      return const Scaffold(
        body: Center(child: Text('This draft is no longer open.')),
      );
    }
    _seedFrom(card);
    final vehicle = store.garage.vehicleById(card.vehicleId);
    final currency = store.garage.currency;
    final total = _items.fold<int>(0, (s, i) => s + i.amountMinor);

    return Scaffold(
      appBar: AppBar(
        title: Text(card.correctsCardId == null ? 'Job card' : 'Correction'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (vehicle != null)
            Text(
              vehicle.registration,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          if (card.correctsCardId != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'This corrects an earlier card. Saving it supersedes that one; '
                'the original stays in the history.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _odo,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Odometer (km)',
              hintText: 'e.g. 23450',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _complaints,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(
              labelText: 'Customer complaints',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _work,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(
              labelText: 'Work done',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Parts and labour',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_items.isEmpty)
            const Text(
              'No lines yet. Add the parts sold and the labour '
              'charged.',
            ),
          for (var i = 0; i < _items.length; i++)
            _LineRow(
              item: _items[i],
              currency: currency,
              onDelete: () => setState(() => _items.removeAt(i)),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add part'),
                onPressed: () => _addLine(context, LineKind.part),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add labour'),
                onPressed: () => _addLine(context, LineKind.labour),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _TotalRow(
            label: 'Total (parts + labour)',
            value: formatMoney(total, currency),
          ),
          Text(
            'Before any GST / VAT, which the garage adds per the current rules.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => _saveAndClose(context, card),
            child: const Text('Save & close card'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => _saveDraft(context, card),
            child: const Text('Save as draft'),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => _discard(context),
            child: Text(
              'Discard draft',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  JobCard _applyEdits(JobCard card) {
    final odoText = _odo.text.replaceAll(RegExp(r'[,\s]'), '');
    final odo = odoText.isEmpty ? null : int.tryParse(odoText);
    return card.copyWith(
      odometerKm: odo,
      clearOdometer: odoText.isEmpty,
      complaints: _complaints.text.trim(),
      workDone: _work.text.trim(),
      items: _items,
    );
  }

  bool _validate() {
    final odoText = _odo.text.replaceAll(RegExp(r'[,\s]'), '');
    if (odoText.isNotEmpty && int.tryParse(odoText) == null) {
      setState(() => _error = 'The odometer must be a whole number of km.');
      return false;
    }
    setState(() => _error = null);
    return true;
  }

  Future<void> _saveDraft(BuildContext context, JobCard card) async {
    if (!_validate()) return;
    final error = await GarageScope.of(context).updateDraft(_applyEdits(card));
    if (!context.mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _saveAndClose(BuildContext context, JobCard card) async {
    if (!_validate()) return;
    final store = GarageScope.of(context);
    final err1 = await store.updateDraft(_applyEdits(card));
    if (!context.mounted) return;
    if (err1 != null) {
      setState(() => _error = err1);
      return;
    }
    final err2 = await store.closeCard(card.id);
    if (!context.mounted) return;
    if (err2 != null) {
      setState(() => _error = err2);
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _discard(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard this draft?'),
        content: const Text(
          'The draft and its lines will be removed. This '
          'cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    await GarageScope.of(context).discardDraft(widget.cardId);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _addLine(BuildContext context, LineKind kind) async {
    final currency = GarageScope.of(context).garage.currency;
    final item = await showDialog<LineItem>(
      context: context,
      builder: (ctx) => _LineDialog(kind: kind, currency: currency),
    );
    if (item != null) setState(() => _items.add(item));
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.item,
    required this.currency,
    required this.onDelete,
  });
  final LineItem item;
  final Currency currency;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.description.isEmpty ? item.kind.label : item.description,
                ),
                Text(
                  item.kind.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMoney(item.amountMinor, currency),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          IconButton(
            tooltip: 'Remove line',
            icon: const Icon(Icons.close),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ],
    );
  }
}

class _LineDialog extends StatefulWidget {
  const _LineDialog({required this.kind, required this.currency});
  final LineKind kind;
  final Currency currency;

  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  final _desc = TextEditingController();
  final _amount = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add ${widget.kind.label.toLowerCase()}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _desc,
            autofocus: true,
            decoration: InputDecoration(
              labelText: widget.kind == LineKind.part ? 'Part' : 'Labour',
              hintText: widget.kind == LineKind.part
                  ? 'e.g. Oil filter'
                  : 'e.g. General service',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount (${widget.currency.symbol})',
              hintText: 'e.g. 350 or 350.50',
              errorText: _error,
              errorMaxLines: 3,
            ),
            onSubmitted: (_) => _submit(context),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => _submit(context),
          child: const Text('Add'),
        ),
      ],
    );
  }

  void _submit(BuildContext context) {
    final desc = _desc.text.trim();
    if (desc.isEmpty) {
      setState(() => _error = 'Enter a description.');
      return;
    }
    try {
      final minor = parseMoneyInput(
        _amount.text,
        grouping: widget.currency.grouping,
      );
      if (minor <= 0) {
        setState(() => _error = 'The amount must be more than zero.');
        return;
      }
      Navigator.of(
        context,
      ).pop(LineItem(description: desc, kind: widget.kind, amountMinor: minor));
    } on MoneyParseError catch (e) {
      setState(() => _error = e.message);
    }
  }
}

/// Read-only view of a **closed** card, with a way to correct it. Shown from
/// the service history.
class JobCardDetail extends StatelessWidget {
  const JobCardDetail({required this.cardId, super.key});
  final String cardId;

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final card = store.garage.cardById(cardId);
    if (card == null) {
      return const Scaffold(body: Center(child: Text('This card is gone.')));
    }
    final vehicle = store.garage.vehicleById(card.vehicleId);
    final currency = store.garage.currency;
    final superseded = store.garage.isSuperseded(card.id);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Job card')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (vehicle != null)
            Text(
              vehicle.registration,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          const SizedBox(height: 4),
          if (card.closedAt != null)
            Text(
              'Closed ${card.closedAt!.toLocal().toString().substring(0, 16)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (superseded)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Superseded by a later correction. Kept for the record.',
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          const SizedBox(height: 14),
          if (card.odometerKm != null)
            _detail(context, 'Odometer', '${card.odometerKm} km'),
          if (card.complaints.isNotEmpty)
            _detail(context, 'Complaints', card.complaints),
          if (card.workDone.isNotEmpty)
            _detail(context, 'Work done', card.workDone),
          const SizedBox(height: 10),
          for (final i in card.items)
            _LineRowStatic(item: i, currency: currency),
          const Divider(height: 24),
          _TotalRow(
            label: 'Parts',
            value: formatMoney(card.partsTotal, currency),
          ),
          _TotalRow(
            label: 'Labour',
            value: formatMoney(card.labourTotal, currency),
          ),
          const SizedBox(height: 4),
          _TotalRow(
            label: 'Total',
            value: formatMoney(card.grandTotal, currency),
          ),
          const SizedBox(height: 24),
          if (!superseded)
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_note),
              label: const Text('Correct this card'),
              onPressed: () => _correct(context),
            ),
        ],
      ),
    );
  }

  Widget _detail(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }

  Future<void> _correct(BuildContext context) async {
    final store = GarageScope.of(context);
    final draft = await store.correctCard(cardId);
    if (draft == null || !context.mounted) return;
    Navigator.of(context).pop();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => JobCardSheet(cardId: draft.id)),
    );
  }
}

class _LineRowStatic extends StatelessWidget {
  const _LineRowStatic({required this.item, required this.currency});
  final LineItem item;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.description.isEmpty ? item.kind.label : item.description,
                ),
                Text(
                  item.kind.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMoney(item.amountMinor, currency),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
