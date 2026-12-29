import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/screens/purchase_stats_screen.dart';

void main() {
  FlightLog log(
    String airline, {
    double? price,
    bool miles = false,
    double? upgrade,
    bool upgradeMiles = false,
    String? program,
    String? upgradeProgram,
    String? itinerary,
  }) => FlightLog(
    id: '$airline-$price-$upgrade-$itinerary',
    flightNumber: 'X1',
    airlineName: airline,
    ticketPrice: price,
    isMileageTicket: miles,
    mileageAirline: program,
    upgradePrice: upgrade,
    isUpgradedWithMiles: upgradeMiles,
    upgradeMileageAirline: upgradeProgram,
    itineraryId: itinerary,
  );

  Map<String, List<num>> rank(
    List<FlightLog> logs, {
    required bool miles,
    bool program = false,
  }) => {
    for (final r in purchaseRanking(
      logs,
      logs,
      isMileage: miles,
      byMileageProgram: program,
      groupByItinerary: true,
    ))
      r['name'] as String: [r['totalAmount'] as double, r['flightCount'] as int],
  };

  test('dollars and miles are never added together', () {
    final logs = [
      log(
        'Korean Air',
        price: 500,
        upgrade: 40000,
        upgradeMiles: true,
        upgradeProgram: 'Delta',
      ),
    ];
    expect(rank(logs, miles: false), {
      'Korean Air': [500.0, 1],
    });
    expect(rank(logs, miles: true), {
      'Korean Air': [40000.0, 1],
    });
    expect(rank(logs, miles: true, program: true), {
      'Delta': [40000.0, 1],
    });
  });

  test('ticket counts once per itinerary, upgrades on every leg', () {
    final logs = [
      log('ANA', price: 900, itinerary: 'a'),
      log('ANA', price: 900, upgrade: 100, itinerary: 'a'),
    ];
    expect(rank(logs, miles: false), {
      'ANA': [1000.0, 1],
    });
  });

  test('mileage ticket with a mileage upgrade keeps one purchase', () {
    final logs = [
      log('ANA', price: 30000, miles: true, upgrade: 9000, upgradeMiles: true),
    ];
    expect(rank(logs, miles: true), {
      'ANA': [39000.0, 1],
    });
    expect(rank(logs, miles: false), isEmpty);
  });
}
