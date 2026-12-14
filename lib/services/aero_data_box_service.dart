// lib/services/aero_data_box_service.dart

import 'package:cloud_functions/cloud_functions.dart';
import 'dart:convert';

import 'package:jidoapp/models/flight_info.dart';

/// Flight number lookup. The AeroDataBox key lives only in the lookupFlight
/// Cloud Function, never in the app.
class AeroDataBoxService {
  Future<FlightInfo?> getFlightInfo(String flightNumber, String date) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('lookupFlight')
        .call<Map<dynamic, dynamic>>({
          'flightNumber': flightNumber,
          'date': date,
        });
    final flight = result.data['flight'];
    if (flight == null) return null;
    // Callable results come back as Map<Object?, Object?> at every level; the
    // JSON round trip gives the Map<String, dynamic> the parser expects.
    return FlightInfo.fromAeroDataBoxJson(
      json.decode(json.encode(flight)) as Map<String, dynamic>,
    );
  }
}
