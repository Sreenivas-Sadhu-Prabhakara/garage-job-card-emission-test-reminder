import 'package:flutter/material.dart';

import '../data/garage_store.dart';
import '../domain/garage.dart';
import '../domain/jobcard.dart';
import '../domain/money.dart';
import '../domain/reminder.dart';
import '../domain/reminder_action.dart';
import 'app_scope.dart';
import 'common.dart';
import 'job_card_sheet.dart';
import 'reminder_sheet.dart';
import 'vehicle_edit_sheet.dart';

class VehicleScreen extends StatelessWidget {
  const VehicleScreen({required this.vehicleId, super.key});
  final String vehicleId;

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final vehicle = store.garage.vehicleById(vehicleId);
    if (vehicle == null) {
      return const Scaffold(
        body: Center(child: Text('This vehicle is no longer saved.')),
      );
    }
    final now = DateTime.now(); // "today", taken at build time (trap #21)
    final expiry = expiryDueItem(store.garage, vehicle, now);
    final service = serviceDueItem(store.garage, vehicle, now);
    final cards = store.garage.cardsFor(vehicleId);
    final openDraft = store.garage.openCardFor(vehicleId);
    final currency = store.garage.currency;

    return Scaffold(
      appBar: AppBar(
        title: Text(vehicle.registration),
        actions: [
          IconButton(
            tooltip: 'Edit vehicle',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<String>(
                builder: (_) => VehicleEditSheet(vehicle: vehicle),
              ),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _confirmDelete(context, vehicle);
            },
            itemBuilder: (_) => const [
              PopupMenuItem<String>(
                value: 'delete',
                child: Text('Delete vehicle'),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (vehicle.model.isNotEmpty || vehicle.ownerName.isNotEmpty)
            Text(
              [
                if (vehicle.model.isNotEmpty) vehicle.model,
                if (vehicle.ownerName.isNotEmpty) vehicle.ownerName,
              ].join(' \u00b7 '),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          const SectionHeader('Reminders'),
          _ReminderTile(item: expiry, store: store),
          const SizedBox(height: 10),
          _ReminderTile(item: service, store: store),
          SectionHeader(
            'Service history',
            trailing: Text(
              '${cards.length} card${cards.length == 1 ? '' : 's'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (openDraft != null)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.edit_note),
              label: const Text('Continue open draft'),
              onPressed: () => _openCard(context, openDraft),
            )
          else
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('New job card'),
              onPressed: () => _newCard(context, vehicleId),
            ),
          const SizedBox(height: 12),
          if (cards.isEmpty)
            const Text('No job cards yet.')
          else
            for (final c in cards)
              _CardTile(
                card: c,
                currency: currency,
                superseded: store.garage.isSuperseded(c.id),
                onTap: () => _openCard(context, c),
              ),
        ],
      ),
    );
  }

  Future<void> _newCard(BuildContext context, String vehicleId) async {
    final card = await GarageScope.of(context).openDraftFor(vehicleId);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => JobCardSheet(cardId: card.id)),
    );
  }

  void _openCard(BuildContext context, JobCard card) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => card.isOpen
            ? JobCardSheet(cardId: card.id)
            : JobCardDetail(cardId: card.id),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Vehicle vehicle) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${vehicle.registration}?'),
        content: const Text(
          'This removes the vehicle and its whole service '
          'history from this device. There is no backup. This cannot be '
          'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    await GarageScope.of(context).deleteVehicle(vehicle.id);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.item, required this.store});
  final DueItem item;
  final GarageStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final due = item.dueDate;
    final action = due == null
        ? null
        : store.garage.reminderFor(item.vehicle.id, item.kind, due);
    final sub = switch (item.status) {
      DueStatus.unknown =>
        item.kind == ReminderKind.service
            ? 'No service recorded yet.'
            : 'No date entered. Add it to track this.',
      _ =>
        'Due ${due!.display}'
            '${item.daysUntil == null ? '' : _daysPhrase(item.daysUntil!)}',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.kind.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(item.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(sub, style: TextStyle(color: scheme.onSurfaceVariant)),
            if (action != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  action.isSent ? 'Reminder sent' : 'Reminder prepared',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.chat_outlined),
                label: const Text('Prepare reminder'),
                onPressed: due == null
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReminderSheet(item: item),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _daysPhrase(int days) {
    if (days < 0) return ' \u00b7 ${-days} day${days == -1 ? '' : 's'} ago';
    if (days == 0) return ' \u00b7 today';
    return ' \u00b7 in $days day${days == 1 ? '' : 's'}';
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.card,
    required this.currency,
    required this.superseded,
    required this.onTap,
  });
  final JobCard card;
  final Currency currency;
  final bool superseded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final when = card.closedAt ?? card.createdAt;
    final date = when.toLocal().toString().substring(0, 10);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        date,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      formatMoney(card.grandTotal, currency),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  card.odometerKm == null
                      ? 'Odometer not noted'
                      : '${card.odometerKm} km',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                if (card.workDone.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      card.workDone,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    if (card.isOpen) _tag(context, 'Draft', scheme.tertiary),
                    if (superseded) _tag(context, 'Superseded', scheme.error),
                    if (card.correctsCardId != null)
                      _tag(context, 'Correction', scheme.primary),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tag(BuildContext context, String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: 0.5)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}
