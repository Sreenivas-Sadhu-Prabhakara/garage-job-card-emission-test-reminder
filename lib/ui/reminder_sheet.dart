import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/reminder.dart';
import '../domain/reminder_action.dart';
import 'app_scope.dart';
import 'common.dart';

/// Prepares a reminder for one due item and hands it to the user to send. The
/// app writes the message and builds a `wa.me` / `sms:` link; the user sends it
/// from their own app and comes back to mark it sent. Nothing is sent here, and
/// nothing shows as sent that the user did not confirm.
class ReminderSheet extends StatefulWidget {
  const ReminderSheet({required this.item, super.key});
  final DueItem item;

  @override
  State<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<ReminderSheet> {
  bool _prepared = false;

  @override
  void initState() {
    super.initState();
    // Preparing is recording that the message was written — not that it was
    // sent. Done once when the sheet opens, for a due date we actually have.
    final due = widget.item.dueDate;
    if (due != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await GarageScope.of(context).prepareReminder(
          vehicleId: widget.item.vehicle.id,
          kind: widget.item.kind,
          dueDate: due,
        );
        if (mounted) setState(() => _prepared = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final item = widget.item;
    final due = item.dueDate;
    final scheme = Theme.of(context).colorScheme;

    if (due == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reminder')),
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Add the certificate / renewal date (or record a '
            'service) before preparing a reminder, so the message names a '
            'real date.',
          ),
        ),
      );
    }

    final message = reminderMessage(store.garage, item);
    final action = store.garage.reminderFor(item.vehicle.id, item.kind, due);
    final wa = whatsAppLink(item.vehicle, message);
    final sms = smsLink(item.vehicle, message);

    return Scaffold(
      appBar: AppBar(
        title: Text('Reminder \u2014 ${item.vehicle.registration}'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            '${item.kind.label} \u00b7 due ${due.display}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'This app does not send messages. Copy the text or open a link, '
            'send it from your own WhatsApp or SMS, then mark it sent.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Text('Message', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          CopyableBox(message, copyLabel: 'Copy message'),
          const SizedBox(height: 18),
          Text(
            'Open on your device',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            item.vehicle.phone.trim().isEmpty
                ? 'No phone saved, so these open the app for you to pick the '
                      'contact. Add a phone to the vehicle to open the chat '
                      'directly.'
                : 'These open a chat with ${item.vehicle.phone.trim()}.',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          _LinkRow(label: 'WhatsApp link', value: wa),
          const SizedBox(height: 10),
          _LinkRow(label: 'SMS link', value: sms),
          const SizedBox(height: 22),
          _StatusLine(action: action),
          const SizedBox(height: 10),
          FilledButton.icon(
            icon: const Icon(Icons.check),
            label: Text(
              action?.isSent == true
                  ? 'Already marked sent'
                  : 'Mark as sent by me',
            ),
            onPressed: (action == null || action.isSent)
                ? null
                : () => _markSent(context, action),
          ),
          if (!_prepared)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Recording that this reminder was prepared\u2026',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _markSent(BuildContext context, ReminderAction action) async {
    await GarageScope.of(context).markReminderSent(action.id);
    if (context.mounted) setState(() {});
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        CopyableBox(value, copyLabel: 'Copy $label'),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.action});
  final ReminderAction? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (action == null) {
      return Text(
        'Not prepared yet.',
        style: TextStyle(color: scheme.onSurfaceVariant),
      );
    }
    final prepared =
        'Prepared ${formatTimestamp(action!.preparedAt.toLocal())}';
    final sent = action!.isSent
        ? ' \u00b7 sent ${formatTimestamp(action!.sentAt!.toLocal())}'
        : ' \u00b7 not marked sent';
    return Text(
      '$prepared$sent',
      style: TextStyle(color: scheme.onSurfaceVariant),
    );
  }
}
