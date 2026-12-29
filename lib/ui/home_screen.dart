import 'package:flutter/material.dart';

import '../data/garage_store.dart';
import '../domain/garage.dart';
import '../domain/reminder.dart';
import '../domain/reminder_action.dart';
import 'app_scope.dart';
import 'common.dart';
import 'settings_screen.dart';
import 'vehicle_edit_sheet.dart';
import 'vehicle_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final garage = store.garage;
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Garage Job Cards'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: store.dataUnreadable
          ? _Unreadable(store: store)
          : _Body(garage: garage, now: now),
      floatingActionButton: store.dataUnreadable
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _addVehicle(context),
              icon: const Icon(Icons.add),
              label: const Text('Add vehicle'),
            ),
    );
  }

  Future<void> _addVehicle(BuildContext context) async {
    final id = await Navigator.of(
      context,
    ).push(MaterialPageRoute<String>(builder: (_) => const VehicleEditSheet()));
    if (id != null && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => VehicleScreen(vehicleId: id)),
      );
    }
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.garage, required this.now});
  final Garage garage;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    if (garage.vehicles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions_car_outlined, size: 56),
              const SizedBox(height: 12),
              Text(
                'No vehicles yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Add a vehicle by its registration number to start a job card '
                'and track its PUC / renewal date.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final all = garageDueItems(garage, now);
    final attention = all.where((i) => i.status.needsAttention).toList();
    // The dangerous group: statutory dates nobody entered. Surfaced loudly so
    // a missing date never reads as "all clear" (trap #11).
    final missingDates = all
        .where(
          (i) => i.status == DueStatus.unknown && i.kind == ReminderKind.expiry,
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        if (attention.isEmpty && missingDates.isEmpty)
          _AllClear(leadDays: garage.settings.reminderLeadDays)
        else ...[
          if (attention.isNotEmpty) ...[
            const SectionHeader('Needs attention'),
            for (final i in attention) _DueCard(item: i),
          ],
          if (missingDates.isNotEmpty) ...[
            SectionHeader(
              garage.settings.country == Country.india
                  ? 'PUC date not entered'
                  : 'Renewal date not entered',
            ),
            for (final i in missingDates) _DueCard(item: i),
          ],
        ],
        SectionHeader('Vehicles (${garage.vehicles.length})'),
        for (final v in garage.vehicles)
          _VehicleRow(vehicle: v, worst: _worstStatus(garage, v, now)),
      ],
    );
  }

  DueStatus _worstStatus(Garage garage, Vehicle v, DateTime now) {
    final e = expiryDueItem(garage, v, now).status;
    final s = serviceDueItem(garage, v, now).status;
    int rank(DueStatus st) => switch (st) {
      DueStatus.overdue => 0,
      DueStatus.dueSoon => 1,
      DueStatus.unknown => 2,
      DueStatus.ok => 3,
    };
    return rank(e) <= rank(s) ? e : s;
  }
}

class _AllClear extends StatelessWidget {
  const _AllClear({required this.leadDays});
  final int leadDays;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: scheme.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nothing due in the next $leadDays days, and every vehicle has a '
              'date. Anything missing a date is listed above, not here.',
              style: TextStyle(color: scheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard({required this.item});
  final DueItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final due = item.dueDate;
    final sub = due == null
        ? (item.kind == ReminderKind.service
              ? 'No service recorded'
              : 'Add the date to track it')
        : 'Due ${due.display}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VehicleScreen(vehicleId: item.vehicle.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.vehicle.registration,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.kind.label} \u00b7 $sub',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(item.status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VehicleRow extends StatelessWidget {
  const _VehicleRow({required this.vehicle, required this.worst});
  final Vehicle vehicle;
  final DueStatus worst;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = [
      if (vehicle.model.isNotEmpty) vehicle.model,
      if (vehicle.ownerName.isNotEmpty) vehicle.ownerName,
    ].join(' \u00b7 ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VehicleScreen(vehicleId: vehicle.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vehicle.registration,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(worst),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Unreadable extends StatelessWidget {
  const _Unreadable({required this.store});
  final GarageStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 56, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              'Saved data could not be read',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'The stored file is present but damaged, so the app has not '
              'opened it and will not write over it. If you have an export, '
              'you can start fresh and re-enter from it. Starting fresh clears '
              'the damaged file.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _startFresh(context),
              child: const Text('Start fresh (clears saved data)'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startFresh(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start fresh?'),
        content: const Text(
          'This clears the damaged file and starts an empty '
          'book. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Start fresh'),
          ),
        ],
      ),
    );
    if (yes == true) await store.startFresh();
  }
}
