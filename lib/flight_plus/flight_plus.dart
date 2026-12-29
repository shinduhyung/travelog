/// The Flights rebuild (flight deck, passport, year review and tools).
///
/// On in every build. `--dart-define=FLIGHT_PLUS=false` leaves it out of a
/// release.
library;

const kFlightPlus = bool.fromEnvironment('FLIGHT_PLUS', defaultValue: true);
