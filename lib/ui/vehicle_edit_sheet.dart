import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/garage.dart';
import '../domain/puc.dart';
import 'app_scope.dart';
import 'common.dart';

/// Add a new vehicle, or edit an existing one. Returns the saved vehicle's id,
/// or null if the user backed out.
class VehicleEditSheet extends StatefulWidget {
  const VehicleEditSheet({this.vehicle, super.key});

  /// The vehicle being edited, or null when adding.
  final Vehicle? vehicle;

  @override
  State<VehicleEditSheet> createState() => _VehicleEditSheetState();
}

class _VehicleEditSheetState extends State<VehicleEditSheet> {
  late final TextEditingController _reg;
  late final TextEditingController _model;
  late final TextEditingController _owner;
  late final TextEditingController _phone;
  late VehicleClass _class;
  late BsStage _bs;
  Day? _firstReg;
  Day? _expiry;
  String? _error;

  @override
  void initState() {
    super.initState();
    final v = widget.vehicle;
    _reg = TextEditingController(text: v?.registration ?? '');
    _model = TextEditingController(text: v?.model ?? '');
    _owner = TextEditingController(text: v?.ownerName ?? '');
    _phone = TextEditingController(text: v?.phone ?? '');
    _class = v?.vehicleClass ?? VehicleClass.private;
    _bs = v?.bsStage ?? BsStage.unknown;
    _firstReg = v?.firstRegistration;
    _expiry = v?.expiry;
  }

  @override
  void dispose() {
    _reg.dispose();
    _model.dispose();
    _owner.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = GarageScope.of(context);
    final garage = store.garage;
    final country = garage.settings.country;
    final isIndia = country == Country.india;
    final editing = widget.vehicle != null;

    // Look-alike: a different vehicle whose plate matches once normalised.
    final match = store.existingByRegistration(_reg.text);
    final lookAlike = (match != null && match.id != widget.vehicle?.id)
        ? match
        : null;

    // PUC suggestion (India only): what a certificate renewed today would
    // expire on, for this vehicle. A suggestion, never the stored value.
    Day? suggestion;
    if (isIndia && _bs != BsStage.unknown && _firstReg != null) {
      suggestion = suggestNextExpiry(
        garage.settings.pucRules,
        stage: _bs,
        cls: _class,
        firstRegistration: _firstReg!,
        issueDay: Day.from(DateTime.now()),
        currentExpiry: _expiry,
      );
    }

    final expiryLabel = isIndia
        ? 'Current PUC expiry (from the certificate)'
        : 'Registration renewal date';
    final expiryHelper = isIndia
        ? 'The date printed on the vehicle\u2019s PUC certificate.'
        : 'The date the vehicle\u2019s registration is due for renewal. '
              'Renewal needs an emission test (PETC) or a PMVIC inspection.';

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit vehicle' : 'Add vehicle')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _reg,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Registration number',
              hintText: 'e.g. KA 01 AB 1234',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (lookAlike != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _LookAlikeBanner(
                vehicle: lookAlike,
                onOpen: () => Navigator.of(context).pop(lookAlike.id),
              ),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _model,
            decoration: const InputDecoration(
              labelText: 'Make / model (optional)',
              hintText: 'e.g. Honda Activa',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _owner,
            decoration: const InputDecoration(
              labelText: 'Owner name (optional)',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone (optional)',
              helperText:
                  'Used only so you can pick the chat yourself. '
                  'The app never messages anyone.',
              helperMaxLines: 3,
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<VehicleClass>(
            initialValue: _class,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Vehicle class'),
            items: [
              for (final c in VehicleClass.values)
                DropdownMenuItem<VehicleClass>(value: c, child: Text(c.label)),
            ],
            onChanged: (v) => setState(() => _class = v ?? _class),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<BsStage>(
            initialValue: _bs,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Emission norm (BS stage)',
              helperText:
                  'Used only to suggest a PUC validity, never to '
                  'override the date on the certificate.',
              helperMaxLines: 3,
            ),
            items: [
              for (final s in BsStage.values)
                DropdownMenuItem<BsStage>(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _bs = v ?? _bs),
          ),
          const SizedBox(height: 14),
          DayPickerField(
            label: 'First registration date (optional)',
            value: _firstReg,
            helper: 'Needed for the PUC validity suggestion.',
            onChanged: (d) => setState(() => _firstReg = d),
          ),
          const SizedBox(height: 14),
          DayPickerField(
            label: expiryLabel,
            value: _expiry,
            helper: expiryHelper,
            onChanged: (d) => setState(() => _expiry = d),
          ),
          if (suggestion != null) ...[
            const SizedBox(height: 10),
            _SuggestionCard(
              suggestion: suggestion,
              confirmed: garage.settings.pucRules.confirmedByUser,
              onUse: () => setState(() => _expiry = suggestion),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: lookAlike != null ? null : () => _save(context),
            child: Text(editing ? 'Save changes' : 'Save vehicle'),
          ),
          if (lookAlike != null)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'That plate is already saved. Open the existing vehicle, or '
                'change the number.',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context) async {
    final store = GarageScope.of(context);
    final reg = _reg.text.trim();
    if (reg.isEmpty) {
      setState(() => _error = 'Enter the registration number.');
      return;
    }
    if (widget.vehicle == null) {
      final v = await store.addOrGetVehicle(
        registration: reg,
        model: _model.text,
        ownerName: _owner.text,
        phone: _phone.text,
        vehicleClass: _class,
        bsStage: _bs,
        firstRegistration: _firstReg,
        expiry: _expiry,
      );
      if (context.mounted) Navigator.of(context).pop(v.id);
    } else {
      final updated = widget.vehicle!.copyWith(
        registration: reg,
        model: _model.text.trim(),
        ownerName: _owner.text.trim(),
        phone: _phone.text.trim(),
        vehicleClass: _class,
        bsStage: _bs,
        firstRegistration: _firstReg,
        clearFirstRegistration: _firstReg == null,
        expiry: _expiry,
        clearExpiry: _expiry == null,
      );
      final error = await store.updateVehicle(updated);
      if (error != null) {
        setState(() => _error = error);
        return;
      }
      if (context.mounted) Navigator.of(context).pop(updated.id);
    }
  }
}

class _LookAlikeBanner extends StatelessWidget {
  const _LookAlikeBanner({required this.vehicle, required this.onOpen});
  final Vehicle vehicle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Already saved as ${vehicle.registration}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'This is the same vehicle once spacing and punctuation '
            'are ignored. Open it so its history stays in one place.',
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              onPressed: onOpen,
              child: const Text('Open it'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.confirmed,
    required this.onUse,
  });
  final Day suggestion;
  final bool confirmed;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Suggested next PUC expiry if renewed today: ${suggestion.display}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Suggestion only, from ${PucRuleSet.source}, effective '
            '${PucRuleSet.effective}. Always use the date printed on the issued '
            'certificate.${confirmed ? '' : ' These periods are UNVERIFIED '
                      'until you confirm them in Settings.'}',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: onUse,
              child: const Text('Use as expiry'),
            ),
          ),
        ],
      ),
    );
  }
}
