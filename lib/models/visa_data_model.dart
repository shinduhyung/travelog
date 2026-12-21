// lib/models/visa_data_model.dart

import 'dart:convert';

import 'package:flutter/services.dart';

/// What a passport holder needs for a short tourist stay. [code] is how the
/// status is written in assets/visa_data.json, e.g. `free:90` or `evisa`.
enum VisaStatus {
  home('home', 'Home Country', 'Your own country or territory.'),
  visaFree('free', 'Visa free', 'No visa is needed for a short tourist stay.'),
  onArrival('voa', 'Visa on arrival', 'The visa is issued when you arrive.'),
  eta('eta', 'Travel permit (eTA)',
      'No visa, but online approval is needed before departure.'),
  eVisa('evisa', 'e-Visa', 'Apply online and receive the visa before departure.'),
  required('req', 'Visa required',
      'Apply to an embassy or visa center before travel.'),
  restricted('no', 'Entry restricted',
      'Tourist entry is refused or suspended for this passport.'),
  unknown('', 'No data', 'No entry information for this destination.');

  const VisaStatus(this.code, this.label, this.explanation);
  final String code;
  final String label;
  final String explanation;

  static VisaStatus fromRaw(String raw) {
    final code = raw.split(':').first;
    return values.firstWhere(
      (status) => status.code == code && code.isNotEmpty,
      orElse: () => unknown,
    );
  }

  /// Counted in the passport score: no visa has to be obtained before travel.
  bool get countsAsVisaFree =>
      this == visaFree || this == onArrival || this == eta;
}

class DestinationVisaInfo {
  final String destinationIsoA3;
  final String rawStatus;

  const DestinationVisaInfo({
    required this.destinationIsoA3,
    required this.rawStatus,
  });

  VisaStatus get status => VisaStatus.fromRaw(rawStatus);

  /// Longest stay in days. 0 means no fixed limit, null means it is not known.
  int? get days {
    final parts = rawStatus.split(':');
    return parts.length > 1 ? int.tryParse(parts[1]) : null;
  }

  /// English display text for the length of stay, empty when not known.
  String get durationText => switch (days) {
        null => '',
        0 => 'No stay limit',
        final days => '$days days',
      };
}

class PassportData {
  final String passportName;
  final int powerRank;
  final int visaFreeCountries;
  final List<DestinationVisaInfo> visaRequirements;

  PassportData({
    required this.passportName,
    required this.powerRank,
    required this.visaFreeCountries,
    required this.visaRequirements,
  });
}

/// Entry conditions per destination (assets/visa_notes.json).
class VisaNotes {
  const VisaNotes(this.updated, this._notes);

  factory VisaNotes.fromJson(Map<String, dynamic> json) => VisaNotes(
        DateTime.tryParse(json['updated'] as String? ?? ''),
        json['notes'] as Map<String, dynamic>? ?? const {},
      );

  static Future<VisaNotes> load() async => VisaNotes.fromJson(
        json.decode(await rootBundle.loadString('assets/visa_notes.json'))
            as Map<String, dynamic>,
      );

  final DateTime? updated;
  final Map<String, dynamic> _notes;

  /// The notes for [destination] that apply to this passport and status.
  List<String> forTrip(
      String destination, String passport, VisaStatus status) {
    return [
      for (final note in _notes[destination] as List? ?? const [])
        if ((note['for'] as List).contains(status.code) &&
            ((note['only'] as List?)?.contains(passport) ?? true) &&
            !((note['except'] as List?)?.contains(passport) ?? false))
          note['text'] as String,
    ];
  }
}
