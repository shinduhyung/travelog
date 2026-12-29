import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airport_provider.dart';

/// Years for a visit's year menu: unknown, next year down to 80 years ago, and
/// always the year already saved.
List<int?> airportVisitYears(int? saved) {
  final next = DateTime.now().year + 1;
  final years = List.generate(81, (i) => next - i);
  return [
    null,
    if (saved != null && !years.contains(saved)) saved,
    ...years,
  ];
}

/// Saves the memo and photos of one use of an airport.
void saveAirportVisitMemo(
  AirportProvider provider,
  String iataCode,
  int index,
  String memo,
  List<String> photos,
) {
  final entries = provider.getVisitEntries(iataCode);
  if (index < 0 || index >= entries.length) return;
  final entry = entries[index]
    ..memo = memo.trim().isEmpty ? null : memo.trim()
    ..photos = List.of(photos);
  // Stores the entry and tells the screens.
  provider.updateVisitEntry(
    iataCode,
    index,
    loungeDurationInMinutes: entry.loungeDurationInMinutes,
  );
}

/// Sets or clears the hub, asking first when another airport is the hub.
Future<void> changeAirportHub(
  BuildContext context,
  AirportProvider provider,
  Airport airport,
  bool enable,
) async {
  final current = provider.currentHubIata;
  if (enable && current != null && current != airport.iataCode) {
    var currentName = current;
    for (final a in provider.allAirports) {
      if (a.iataCode == current) currentName = a.name;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Change Hub Airport')),
        content: Text(
          tr(
            'Currently "$currentName" is set as your Hub. Do you want to change it to "${airport.name}"?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('No')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('Yes')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
  }
  provider.updateHubStatus(airport.iataCode, enable);
}

/// Hours and minutes spent in a lounge.
class LoungeDurationFields extends StatefulWidget {
  const LoungeDurationFields({
    super.key,
    required this.minutes,
    required this.onChanged,
  });

  final int? minutes;

  /// Null when both fields are empty or zero.
  final ValueChanged<int?> onChanged;

  @override
  State<LoungeDurationFields> createState() => _LoungeDurationFieldsState();
}

class _LoungeDurationFieldsState extends State<LoungeDurationFields> {
  late final _hours = TextEditingController(text: _text(_saved ~/ 60));
  late final _minutes = TextEditingController(text: _text(_saved % 60));

  int get _saved => widget.minutes ?? 0;

  int get _typed =>
      (int.tryParse(_hours.text) ?? 0) * 60 +
      (int.tryParse(_minutes.text) ?? 0);

  static String _text(int value) => value == 0 ? '' : '$value';

  @override
  void didUpdateWidget(LoungeDurationFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Changed elsewhere, not by typing here.
    if (_saved != _typed) {
      _hours.text = _text(_saved ~/ 60);
      _minutes.text = _text(_saved % 60);
    }
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label) => Expanded(
    child: TextFormField(
      controller: controller,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: tr(label),
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) {
        final total = _typed;
        if (total != _saved) widget.onChanged(total > 0 ? total : null);
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _field(_hours, 'H'),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 4),
        child: Text(':', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      _field(_minutes, 'M'),
    ],
  );
}
