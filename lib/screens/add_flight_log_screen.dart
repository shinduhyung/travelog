import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart' show FlightTotals;
import 'package:jidoapp/widgets/flight_log_actions.dart';
import 'package:jidoapp/widgets/flight_log_delete.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_plus.dart';
import 'package:jidoapp/flight_plus/import_screen.dart';
import 'package:jidoapp/utils/flight_input.dart';
// lib/screens/add_flight_log_screen.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/services/aero_data_box_service.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart'; // TODO: 실제 경로로 수정 (subscription_sheet.dart 파일 위치 확인)
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/utils/visit_photos.dart';

class AddFlightLogScreen extends StatefulWidget {
  final FlightLog? initialLog;

  /// Day of a new flight.
  final DateTime? initialDate;
  final bool isEditing;
  final String? initialAirlineName;

  /// Airport codes and the number of a new flight.
  final String? initialFrom, initialTo, initialFlightNumber;
  final bool initialIsMileage;
  final bool startWithUpgradeView;
  final String? scrollToSection;
  final String? defaultUpgradeAirline;

  const AddFlightLogScreen({
    super.key,
    this.initialLog,
    this.isEditing = false,
    this.initialAirlineName,
    this.initialFrom,
    this.initialTo,
    this.initialFlightNumber,
    this.initialDate,
    this.initialIsMileage = false,
    this.startWithUpgradeView = false,
    this.scrollToSection,
    this.defaultUpgradeAirline,
  });

  @override
  State<AddFlightLogScreen> createState() => _AddFlightLogScreenState();
}

class _AddFlightLogScreenState extends State<AddFlightLogScreen> {
  final Map<String, GlobalKey> _sectionKeys = {'Ticket': GlobalKey()};

  final Map<String, Color> _seatClassColors = {
    'Economy': Colors.blue.shade700,
    'Premium Economy': Colors.indigo.shade700,
    'Business': Colors.purple.shade700,
    'First': Colors.pink.shade700,
  };

  final _dateController = TextEditingController();
  final _departureHoursController = TextEditingController();
  final _departureMinutesController = TextEditingController();
  final _arrivalHoursController = TextEditingController();
  final _arrivalMinutesController = TextEditingController();
  final _departureAirportController = TextEditingController();
  final _destinationAirportController = TextEditingController();
  final _flightNumberController = TextEditingController();
  final _airlineController = TextEditingController();
  final _aircraftController = TextEditingController();
  final _durationHoursController = TextEditingController();
  final _durationMinutesController = TextEditingController();
  final _delayHoursController = TextEditingController();
  final _delayMinutesController = TextEditingController();
  final _departureTerminalController = TextEditingController();
  final _departureGateController = TextEditingController();
  final _arrivalTerminalController = TextEditingController();
  final _arrivalGateController = TextEditingController();
  final _memoController = TextEditingController();

  final _bookingDateController = TextEditingController();
  final _ticketPriceController = TextEditingController();
  final _vatController = TextEditingController();
  final _mileageAirlineController = TextEditingController();

  final _upgradeDateController = TextEditingController();
  final _upgradePriceController = TextEditingController();
  final _upgradeVatController = TextEditingController();
  final _upgradeMileageAirlineController = TextEditingController();

  static bool _blank(TextEditingController c) => c.text.trim().isEmpty;
  bool get _isDateUnknown => _blank(_dateController);
  bool get _isDepartureTimeUnknown =>
      _blank(_departureHoursController) && _blank(_departureMinutesController);
  bool get _isArrivalTimeUnknown =>
      _blank(_arrivalHoursController) && _blank(_arrivalMinutesController);
  bool get _isFlightNumberUnknown => _blank(_flightNumberController);
  bool get _isAircraftUnknown => _blank(_aircraftController);
  bool get _isAirlineUnknown => _blank(_airlineController);
  bool get _isDurationUnknown =>
      _blank(_durationHoursController) && _blank(_durationMinutesController);
  bool get _isDepartureTerminalUnknown => _blank(_departureTerminalController);
  bool get _isDepartureGateUnknown => _blank(_departureGateController);
  bool get _isArrivalTerminalUnknown => _blank(_arrivalTerminalController);
  bool get _isArrivalGateUnknown => _blank(_arrivalGateController);
  bool get _isTicketPriceUnknown => _blank(_ticketPriceController);
  bool get _isBookingDateUnknown => _blank(_bookingDateController);
  bool get _isVatUnknown => _blank(_vatController);
  bool get _isUpgradePriceUnknown => _blank(_upgradePriceController);
  bool get _isUpgradeDateUnknown => _blank(_upgradeDateController);

  bool _isMileageTicket = false;

  bool _wasUpgraded = false;
  bool _isUpgradeInMiles = false;

  List<String> _aircraftModels = [];

  /// Empty until picked; saved as 'Unknown'.
  String _selectedSeatClass = '';
  bool _isCanceled = false;
  bool _isLoading = false;
  String? _ticketPhotoPath;
  List<String> _flightLogPhotos = [];
  double _rating = 0.0;
  bool _isThroughTicket = false;
  Itinerary? _currentItinerary;
  bool _showTicket = false;
  bool _showScore = false;
  List<FlightLog> _linkedLogs = [];

  /// A search has filled the form, so the next one replaces what it left.
  bool _hasSearched = false;

  final AeroDataBoxService _aeroDataBoxService = AeroDataBoxService();

  @override
  void initState() {
    super.initState();
    _showTicket =
        widget.scrollToSection == 'Ticket' ||
        widget.initialIsMileage ||
        widget.startWithUpgradeView;
    _loadAircraftModels().then((_) {
      if (!mounted) return;
      if (widget.isEditing && widget.initialLog != null) {
        _populateFieldsForEditing();
      } else {
        _initializeNewLog();
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (widget.isEditing && widget.startWithUpgradeView) {
          if (mounted) {
            setState(() {
              if (!_wasUpgraded) {
                _isUpgradeInMiles = true;
                _upgradeMileageAirlineController.text =
                    widget.defaultUpgradeAirline ?? '';
              }
              if (_selectedSeatClass.isEmpty ||
                  _selectedSeatClass == 'Economy') {
                _selectedSeatClass = 'Premium Economy';
              }
              _wasUpgraded = true;
              if (widget.initialLog?.upgradeDate == null ||
                  widget.initialLog!.upgradeDate!.isEmpty) {
                _upgradeDateController.text = DateFormat(
                  'yyyy-MM-dd',
                ).format(DateTime.now());
              }
            });
          }
        }

        if (widget.scrollToSection != null &&
            _sectionKeys.containsKey(widget.scrollToSection)) {
          final key = _sectionKeys[widget.scrollToSection]!;
          if (key.currentContext != null) {
            Scrollable.ensureVisible(
              key.currentContext!,
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
            );
          }
        }
      });
    });
  }

  Future<void> _loadAircraftModels() async {
    final String response = await rootBundle.loadString(
      'assets/aircraft_models.json',
    );
    final data = await json.decode(response) as List;
    final models = data.map((e) => e.toString()).toList();
    if (mounted) {
      setState(() {
        _aircraftModels = models;
      });
    }
  }

  void _initializeNewLog() {
    setState(() {
      if (widget.initialDate case final day?) {
        _dateController.text = DateFormat('yyyy-MM-dd').format(day);
      }
      if (widget.initialAirlineName != null &&
          widget.initialAirlineName!.isNotEmpty) {
        _airlineController.text = widget.initialAirlineName!;
      }
      _departureAirportController.text = widget.initialFrom ?? '';
      _destinationAirportController.text = widget.initialTo ?? '';
      _flightNumberController.text = widget.initialFlightNumber ?? '';

      if (widget.initialIsMileage) {
        _isMileageTicket = true;
        if (_airlineController.text.isNotEmpty) {
          _mileageAirlineController.text = _airlineController.text;
        }
      }
    });
  }

  void _populateFieldsForEditing() {
    final log = widget.initialLog!;
    final provider = Provider.of<AirlineProvider>(context, listen: false);

    if (log.itineraryId != null) {
      try {
        _currentItinerary = provider.itineraries.firstWhere(
          (i) => i.id == log.itineraryId,
        );
        _isThroughTicket = true;
        _linkedLogs = _currentItinerary!.flightLogIds
            .where((id) => id != log.id)
            .map((id) => provider.getFlightLogById(id))
            .whereType<FlightLog>()
            .toList();
        if (_currentItinerary!.ticketPrice != null) {
          _ticketPriceController.text = amountText(
            _currentItinerary!.ticketPrice!,
          );
        }
        _isMileageTicket = _currentItinerary!.isMileageTicket;
        if (_isMileageTicket) {
          _mileageAirlineController.text =
              log.mileageAirline ?? log.airlineName ?? '';
        }
        if (_currentItinerary!.vat != null) {
          _vatController.text = amountText(_currentItinerary!.vat!);
        }
        if (_currentItinerary!.bookingDate != null &&
            _currentItinerary!.bookingDate != 'Unknown') {
          _bookingDateController.text = _currentItinerary!.bookingDate!;
        }
      } catch (e) {
        log.itineraryId = null;
        _isThroughTicket = false;
      }
    }

    _fill(_dateController, log.date);
    _fillTime(
      log.scheduledDepartureTime,
      _departureHoursController,
      _departureMinutesController,
    );
    _fillTime(
      log.scheduledArrivalTime,
      _arrivalHoursController,
      _arrivalMinutesController,
    );
    _fill(_flightNumberController, log.flightNumber);
    _fill(_airlineController, log.airlineName);
    _fill(_aircraftController, log.aircraft);
    _departureAirportController.text = log.departureIata ?? '';
    _destinationAirportController.text = log.arrivalIata ?? '';
    _isCanceled = log.isCanceled;
    _parseDurationString(
      log.duration,
      _durationHoursController,
      _durationMinutesController,
    );
    _parseDurationString(
      log.delay,
      _delayHoursController,
      _delayMinutesController,
    );
    _fill(_departureTerminalController, log.departureTerminal);
    _fill(_departureGateController, log.departureGate);
    _fill(_arrivalTerminalController, log.arrivalTerminal);
    _fill(_arrivalGateController, log.arrivalGate);
    _fill(_dateController, log.date);
    if (log.seatClass != null && log.seatClass != 'Unknown')
      _selectedSeatClass = log.seatClass!;

    if (!_isThroughTicket) {
      _fill(_bookingDateController, log.bookingDate);
      if (log.ticketPrice != null) {
        _ticketPriceController.text = amountText(log.ticketPrice!);
      }
      _isMileageTicket = log.isMileageTicket;
      if (_isMileageTicket) {
        _mileageAirlineController.text =
            log.mileageAirline ?? log.airlineName ?? '';
      }
      if (log.vat != null) {
        _vatController.text = amountText(log.vat!);
      }
    }

    if (log.upgradePrice != null ||
        log.upgradeVat != null ||
        log.isUpgradedWithMiles ||
        (log.upgradeDate ?? '').isNotEmpty) {
      _wasUpgraded = true;
      if (log.upgradePrice != null) {
        _upgradePriceController.text = amountText(log.upgradePrice!);
      }
      _isUpgradeInMiles = log.isUpgradedWithMiles;
      _fill(_upgradeDateController, log.upgradeDate);
      if (_isUpgradeInMiles) {
        _upgradeMileageAirlineController.text =
            log.upgradeMileageAirline ?? log.airlineName ?? '';
      }
      if (log.upgradeVat != null) {
        _upgradeVatController.text = amountText(log.upgradeVat!);
      }
    }

    _ticketPhotoPath = log.ticketPhoto;
    _memoController.text = log.memo ?? '';
    _flightLogPhotos = List.from(log.photos ?? []);
    _rating = log.rating;

    setState(() {});
  }

  void _fill(TextEditingController controller, String? value) {
    controller.text = value == null || value == 'Unknown' ? '' : value;
  }

  void _fillTime(
    String? value,
    TextEditingController h,
    TextEditingController m,
  ) {
    final parts = (value ?? '').split(':');
    h.text = parts.length == 2 ? parts[0] : '';
    m.text = parts.length == 2 ? parts[1] : '';
  }

  void _parseDurationString(
    String? durationStr,
    TextEditingController hoursController,
    TextEditingController minutesController,
  ) {
    if (durationStr == null ||
        durationStr.trim().isEmpty ||
        durationStr == 'Unknown') {
      return;
    }
    final totalMinutes = FlightTotals.minutesOf(durationStr);
    if (totalMinutes > 0) {
      final h = totalMinutes ~/ 60;
      final m = totalMinutes % 60;
      hoursController.text = h > 0
          ? '$h'
          : (durationStr.toLowerCase().contains('h') ? '0' : '');
      minutesController.text =
          (m > 0 || h > 0 || durationStr.toLowerCase().contains('m'))
          ? '$m'
          : '';
      return;
    }
    final parts = durationStr.split(' ');
    for (var part in parts) {
      if (part.endsWith('h')) hoursController.text = part.replaceAll('h', '');
      if (part.endsWith('m')) minutesController.text = part.replaceAll('m', '');
    }
  }

  @override
  void dispose() {
    _dateController.dispose();
    _departureHoursController.dispose();
    _departureMinutesController.dispose();
    _arrivalHoursController.dispose();
    _arrivalMinutesController.dispose();
    _departureAirportController.dispose();
    _destinationAirportController.dispose();
    _flightNumberController.dispose();
    _airlineController.dispose();
    _aircraftController.dispose();
    _bookingDateController.dispose();
    _ticketPriceController.dispose();
    _durationHoursController.dispose();
    _durationMinutesController.dispose();
    _delayHoursController.dispose();
    _delayMinutesController.dispose();
    _departureTerminalController.dispose();
    _departureGateController.dispose();
    _arrivalTerminalController.dispose();
    _arrivalGateController.dispose();
    _memoController.dispose();
    _vatController.dispose();
    _mileageAirlineController.dispose();
    _upgradeDateController.dispose();
    _upgradePriceController.dispose();
    _upgradeVatController.dispose();
    _upgradeMileageAirlineController.dispose();
    super.dispose();
  }

  Future<void> _findFlight() async {
    if (_isDateUnknown) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('Please enter a date to search.'),
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (_isFlightNumberUnknown) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('Please enter a flight number to search.'),
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final flightInfo = await _aeroDataBoxService.getFlightInfo(
        _flightNumberController.text,
        _dateController.text,
      );
      if (!mounted) return;
      if (flightInfo != null) {
        setState(() {
          _flightNumberController.text = _flightNumberController.text
              .toUpperCase();
          _airlineController.text = flightInfo.airlineName;
          _fill(_aircraftController, flightInfo.aircraftModel);
          _departureAirportController.text = flightInfo.departureIata;
          _destinationAirportController.text = flightInfo.arrivalIata;
          _fillTime(
            flightInfo.scheduledDepartureTime,
            _departureHoursController,
            _departureMinutesController,
          );
          _fillTime(
            flightInfo.scheduledArrivalTime,
            _arrivalHoursController,
            _arrivalMinutesController,
          );
          if (flightInfo.status != null) {
            _isCanceled =
                flightInfo.status!.toLowerCase() == 'cancelled' ||
                flightInfo.status!.toLowerCase() == 'canceled';
          }
          if (_hasSearched) {
            _durationHoursController.clear();
            _durationMinutesController.clear();
          }
          _parseDurationString(
            flightInfo.duration,
            _durationHoursController,
            _durationMinutesController,
          );
          _delayHoursController.clear();
          _delayMinutesController.clear();
          _parseDurationString(
            flightInfo.delay,
            _delayHoursController,
            _delayMinutesController,
          );
          void put(TextEditingController c, String? v) {
            if (v != null || _hasSearched) c.text = v ?? '';
          }

          put(_departureTerminalController, flightInfo.departureTerminal);
          put(_departureGateController, flightInfo.departureGate);
          put(_arrivalTerminalController, flightInfo.arrivalTerminal);
          put(_arrivalGateController, flightInfo.arrivalGate);
          _hasSearched = true;
          if (_isMileageTicket) {
            _mileageAirlineController.text = flightInfo.airlineName;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Flight info synced!')),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Flight not found.')),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Error: $e')), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _saveFlightLog() {
    if (_blank(_departureAirportController) ||
        _blank(_destinationAirportController)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Please enter the departure and arrival airports.')),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (_hasInvalidInput) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Invalid Input')),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );

    final currentLogId =
        widget.initialLog?.id ??
        DateTime.now().microsecondsSinceEpoch.toString();
    if (_isThroughTicket) {
      final allLinkedIds = [currentLogId, ..._linkedLogs.map((log) => log.id)];

      final itinerary = _currentItinerary ?? Itinerary(flightLogIds: []);
      for (final id in itinerary.flightLogIds) {
        if (allLinkedIds.contains(id)) continue;
        // Unlinked here: it no longer shares the price of this ticket.
        final unlinked = airlineProvider.getFlightLogById(id);
        if (unlinked == null) continue;
        unlinked.itineraryId = null;
        if (unlinked.ticketPrice == itinerary.ticketPrice) {
          unlinked.ticketPrice = null;
          unlinked.vat = null;
        }
      }
      itinerary.flightLogIds = allLinkedIds.toSet().toList();
      itinerary.ticketPrice = _isTicketPriceUnknown
          ? null
          : parseAmount(_ticketPriceController.text);
      itinerary.isMileageTicket = _isMileageTicket;
      itinerary.vat = _isVatUnknown
          ? null
          : parseAmount(_vatController.text);
      itinerary.bookingDate = _isBookingDateUnknown
          ? 'Unknown'
          : _bookingDateController.text;

      airlineProvider.addOrUpdateItinerary(itinerary);

      final currentLog = _buildFlightLogObject(
        id: currentLogId,
        itineraryId: itinerary.id,
      );
      if (widget.isEditing) {
        airlineProvider.updateFlightLog(widget.initialLog!, currentLog);
      } else {
        airlineProvider.addDetailedFlightLog(
          currentLog.airlineName ?? 'Unknown',
          currentLog,
        );
      }
    } else {
      if (widget.initialLog?.itineraryId != null) {
        final oldItinerary = airlineProvider.itineraries
            .where((i) => i.id == widget.initialLog!.itineraryId)
            .firstOrNull;
        if (oldItinerary != null) {
          final wasPrimary =
              oldItinerary.flightLogIds.isNotEmpty &&
              oldItinerary.flightLogIds.first == widget.initialLog!.id;
          oldItinerary.flightLogIds.remove(widget.initialLog!.id);
          if (oldItinerary.flightLogIds.length < 2) {
            airlineProvider.removeItinerary(
              oldItinerary.id,
              excludedLogIds: wasPrimary && !_isTicketPriceUnknown
                  ? [currentLogId]
                  : const [],
            );
          } else {
            airlineProvider.addOrUpdateItinerary(oldItinerary);
          }
        }
      }
      final newLog = _buildFlightLogObject(id: currentLogId);
      if (widget.isEditing) {
        airlineProvider.updateFlightLog(widget.initialLog!, newLog);
      } else {
        airlineProvider.addDetailedFlightLog(
          newLog.airlineName ?? 'Unknown',
          newLog,
        );
      }
    }

    if (!widget.isEditing && !_isCanceled) {
      final DateTime? date = DateTime.tryParse(_dateController.text);
      if (date != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final depDay = DateTime(date.year, date.month, date.day);
        final depCode = _departureAirportController.text.trim().toUpperCase();
        if (!depDay.isAfter(today) &&
            depCode.isNotEmpty &&
            depCode != 'UNKNOWN') {
          _recordAirportVisit(airportProvider, depCode, depDay);
        }
        final arrCode = _destinationAirportController.text.trim().toUpperCase();
        if (arrCode.isNotEmpty && arrCode != 'UNKNOWN') {
          final landed = _arrivalDay(airportProvider) ?? date;
          final arrDay = DateTime(landed.year, landed.month, landed.day);
          if (!arrDay.isAfter(today)) {
            _recordAirportVisit(airportProvider, arrCode, arrDay);
          }
        }
      }
    }

    Navigator.of(context).pop();
  }

  void _recordAirportVisit(AirportProvider airports, String iata, DateTime day) {
    if (iata.isEmpty || iata == 'UNKNOWN' || iata == 'N/A') return;
    try {
      if (airports.isDuplicateVisit(iata, day)) return;
    } on NoSuchMethodError {
      try {
        final dup = airports.getVisitEntries(iata).any(
          (e) => e.year == day.year && e.month == day.month && e.day == day.day,
        );
        if (dup) return;
      } on NoSuchMethodError {
        // Proceed to addVisitEntry if mock only implements addVisitEntry.
      }
    }
    try {
      airports.addVisitEntry(
        iata,
        year: day.year,
        month: day.month,
        day: day.day,
      );
    } on NoSuchMethodError {
      // Test fake without addVisitEntry.
    }
  }

  bool get _hasInvalidInput {
    bool badAmount(TextEditingController c) =>
        !_blank(c) && parseAmount(c.text) == null;
    bool badTime(TextEditingController h, TextEditingController m) =>
        (int.tryParse(h.text) ?? 0) > 23 || (int.tryParse(m.text) ?? 0) > 59;
    return badAmount(_ticketPriceController) ||
        badAmount(_vatController) ||
        (_wasUpgraded &&
            (badAmount(_upgradePriceController) ||
                badAmount(_upgradeVatController))) ||
        badTime(_departureHoursController, _departureMinutesController) ||
        badTime(_arrivalHoursController, _arrivalMinutesController);
  }

  /// The local day of landing, or null when the clock times are not known.
  DateTime? _arrivalDay(AirportProvider airports) {
    if (_isDepartureTimeUnknown || _isArrivalTimeUnknown) return null;
    try {
      final log = _buildFlightLogObject();
      final timing = FlightTiming.of(log, {
        for (final airport in airports.allAirports)
          if (airport.iataCode == log.departureIata ||
              airport.iataCode == log.arrivalIata)
            airport.iataCode: airport,
      });
      if (timing.from == null || timing.to == null) return null;
      return timing.arrivalLocal;
    } catch (_) {
      return null;
    }
  }

  /// The code of the airline named in the form. Many airlines share a code or
  /// have none in the flight number, so the name decides.
  String? _airlineCode() {
    final name = _airlineController.text;
    final log = widget.initialLog;
    if (log?.airlineName == name && log?.airlineCode != null) {
      return log!.airlineCode;
    }
    for (final airline in context.read<AirlineProvider>().airlines) {
      if (airline.name == name) return airline.code;
    }
    return null;
  }

  FlightLog _buildFlightLogObject({String? id, String? itineraryId}) {
    String? formatDuration(TextEditingController h, TextEditingController m) {
      if (h.text.isEmpty && m.text.isEmpty) return null;
      final total =
          (int.tryParse(h.text) ?? 0) * 60 + (int.tryParse(m.text) ?? 0);
      return '${total ~/ 60}h ${total % 60}m';
    }

    String formatTime(TextEditingController h, TextEditingController m) {
      final hour = h.text.padLeft(2, '0');
      final minute = m.text.padLeft(2, '0');
      return '$hour:$minute';
    }

    return FlightLog(
      id: id ?? widget.initialLog?.id,
      times: widget.isEditing ? widget.initialLog?.times ?? 1 : 1,
      flightNumber: _isFlightNumberUnknown
          ? 'Unknown'
          : _flightNumberController.text.toUpperCase(),
      date: _isDateUnknown ? 'Unknown' : _dateController.text,
      airlineName: _isAirlineUnknown ? 'Unknown' : _airlineController.text,
      airlineCode: _airlineCode(),
      aircraft: _isAircraftUnknown ? 'Unknown' : _aircraftController.text,
      departureIata: _departureAirportController.text.toUpperCase(),
      arrivalIata: _destinationAirportController.text.toUpperCase(),
      scheduledDepartureTime: _isDepartureTimeUnknown
          ? 'Unknown'
          : formatTime(_departureHoursController, _departureMinutesController),
      scheduledArrivalTime: _isArrivalTimeUnknown
          ? 'Unknown'
          : formatTime(_arrivalHoursController, _arrivalMinutesController),
      duration: _isCanceled || _isDurationUnknown
          ? 'Unknown'
          : formatDuration(
              _durationHoursController,
              _durationMinutesController,
            ),
      delay: _isCanceled
          ? null
          : formatDuration(_delayHoursController, _delayMinutesController),
      isCanceled: _isCanceled,
      departureTerminal: _isDepartureTerminalUnknown
          ? 'Unknown'
          : _departureTerminalController.text,
      departureGate: _isDepartureGateUnknown
          ? 'Unknown'
          : _departureGateController.text,
      arrivalTerminal: _isArrivalTerminalUnknown
          ? 'Unknown'
          : _arrivalTerminalController.text,
      arrivalGate: _isArrivalGateUnknown
          ? 'Unknown'
          : _arrivalGateController.text,
      seatClass: _selectedSeatClass.isEmpty ? 'Unknown' : _selectedSeatClass,
      ticketPrice: _isTicketPriceUnknown
          ? null
          : parseAmount(_ticketPriceController.text),
      isMileageTicket: _isMileageTicket,
      mileageAirline: _isMileageTicket && !_blank(_mileageAirlineController)
          ? _mileageAirlineController.text
          : null,
      vat: _isVatUnknown ? null : parseAmount(_vatController.text),
      bookingDate: _isBookingDateUnknown
          ? 'Unknown'
          : _bookingDateController.text,
      ticketPhoto: _ticketPhotoPath,
      memo: _memoController.text,
      photos: _flightLogPhotos,
      rating: _rating,
      itineraryId: itineraryId,
      upgradePrice: _wasUpgraded && !_isUpgradePriceUnknown
          ? parseAmount(_upgradePriceController.text)
          : null,
      isUpgradedWithMiles: _wasUpgraded && _isUpgradeInMiles,
      upgradeVat: _wasUpgraded
          ? parseAmount(_upgradeVatController.text)
          : null,
      upgradeDate: _wasUpgraded && !_isUpgradeDateUnknown
          ? _upgradeDateController.text
          : null,
      upgradeMileageAirline: _wasUpgraded && _isUpgradeInMiles
          ? _upgradeMileageAirlineController.text
          : null,
    );
  }

  Future<void> _selectDate(TextEditingController controller) async {
    final firstDate = DateTime(1950);
    final lastDate = DateTime(2101);
    final current = DateTime.tryParse(controller.text);
    DateTime? picked = await showAppDatePicker(
      context: context,
      initialDate:
          current == null ||
              current.isBefore(firstDate) ||
              current.isAfter(lastDate)
          ? DateTime.now()
          : current,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      setState(() => controller.text = DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  // ------------------------------------------------------------------ layout

  static const _ink = Color(0xFF1F2430);
  static const _grey = Color(0xFF8A8F9C);
  static const _field = Color(0xFFF4F5F8);
  static const _purple = Color(0xFF6D4AE0);
  static const _blue = Color(0xFF3B7BF6);
  static const _orange = Color(0xFFF07B3F);
  static const _pink = Color(0xFFE5487F);
  String get _empty => widget.isEditing ? '--' : '';

  static const _digits2 = 2;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      backgroundColor: _field,
      appBar: AppBar(
        backgroundColor: _field,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _ink,
        title: Text(
          tr(widget.isEditing ? 'Edit Flight' : 'Add Flight'),
          style: const TextStyle(fontWeight: FontWeight.w900, color: _ink),
        ),
        actions: [
          if (kFlightPlus && !widget.isEditing)
            TextButton.icon(
              key: const ValueKey('add-import'),
              style: TextButton.styleFrom(foregroundColor: _purple),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const FlightImportScreen(),
                ),
              ),
              icon: const Icon(Icons.download_rounded, size: 20),
              label: Text(tr('Import')),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildFastSearch(),
                const SizedBox(height: 12),
                _node(_purple, 'Departure', _departureNode()),
                _node(_blue, 'In the Air', _airNode()),
                _node(_orange, 'Arrival', _arrivalNode()),
                _node(_pink, 'After the Flight', _afterNode(), last: true),
              ],
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withValues(alpha: .4),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(top: false, child: _buildBottomButtons()),
    );
  }

  /// The search that fills in the whole form, deliberately the loudest block.
  Widget _buildFastSearch() {
    final locked =
        !widget.isEditing && !context.watch<SubscriptionService>().isPremium;
    Widget box(Widget child) => Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
    return Container(
      key: const Key('fast-search'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6A11CB), Color(0xFF2575FC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: .35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.flash_on, color: Color(0xFFFFD54F), size: 30),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Fast Search'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      tr('Fill in your flight automatically'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (locked) const Icon(Icons.lock, color: Colors.white70),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: box(
                  _bare(
                    'Flight Number',
                    _flightNumberController,
                    formatters: [UpperCaseTextFormatter()],
                    fieldKey: const Key('search-number'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: box(_dateBody('Date', _dateController))),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const Key('search-button'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFFD54F),
              foregroundColor: _ink,
              minimumSize: const Size.fromHeight(48),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _isLoading
                ? null
                : () => locked
                      ? SubscriptionSheet.show(
                          context,
                          triggerContext: 'fast_search_lock',
                        )
                      : _findFlight(),
            icon: const Icon(Icons.search),
            label: Text(tr('Search Flight')),
          ),
          const SizedBox(height: 6),
          Text(
            tr('Only searching for flights within the last 6 months'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _node(Color color, String title, Widget body, {bool last = false}) {
    return Stack(
      children: [
        if (!last)
          Positioned(
            left: 5,
            top: 22,
            bottom: 0,
            child: Container(width: 2, color: const Color(0xFFDDE0E8)),
          ),
        Positioned(
          left: 0,
          top: 14,
          child: CircleAvatar(radius: 6, backgroundColor: color),
        ),
        Container(
          margin: const EdgeInsets.only(left: 22, bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(title).toUpperCase(),
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              body,
            ],
          ),
        ),
      ],
    );
  }

  Widget _line(List<Widget> tiles) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: tile),
          ],
        ],
      ),
    ),
  );

  Widget _tile(Widget child, {VoidCallback? onTap, Key? key}) => Material(
    color: _field,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
        child: child,
      ),
    ),
  );

  Widget _label(String text, {bool required = false}) => Text(
    required ? '${tr(text)} *' : tr(text),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
      color: _grey,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    ),
  );

  TextStyle _valueStyle(double size, {bool empty = false}) => TextStyle(
    color: empty ? const Color(0xFFB0B4C0) : _ink,
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );

  /// A borderless text input that shows "--" while nothing is typed.
  Widget _input(
    TextEditingController controller, {
    double size = 15,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    TextAlign align = TextAlign.start,
    Key? fieldKey,
  }) => TextField(
    key: fieldKey,
    controller: controller,
    keyboardType: keyboardType,
    inputFormatters: formatters,
    textAlign: align,
    onChanged: (_) => setState(() {}),
    style: _valueStyle(size),
    decoration: InputDecoration(
      isDense: true,
      filled: false,
      contentPadding: const EdgeInsets.only(top: 2),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      hintText: _empty,
      hintStyle: _valueStyle(size, empty: true),
    ),
  );

  Widget _bare(
    String label,
    TextEditingController controller, {
    double size = 15,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    Key? fieldKey,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _label(label),
      _input(
        controller,
        size: size,
        keyboardType: keyboardType,
        formatters: formatters,
        fieldKey: fieldKey,
      ),
    ],
  );

  Widget _text(
    String label,
    TextEditingController controller, {
    double size = 15,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    Key? fieldKey,
  }) => _tile(
    _bare(
      label,
      controller,
      size: size,
      keyboardType: keyboardType,
      formatters: formatters,
      fieldKey: fieldKey,
    ),
  );

  Widget _number(String label, TextEditingController controller) => _text(
    label,
    controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
  );

  Widget _airportTile(String label, TextEditingController controller) => _tile(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _label(label, required: true),
        _input(
          controller,
          size: 24,
          fieldKey: Key('airport-$label'),
          formatters: [
            LengthLimitingTextInputFormatter(3),
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z]')),
            UpperCaseTextFormatter(),
          ],
        ),
      ],
    ),
  );

  /// Two number inputs in one tile: a clock time or a length of time.
  Widget _pair(
    String label,
    TextEditingController h,
    TextEditingController m, {
    bool duration = false,
  }) {
    Widget number(TextEditingController c) => SizedBox(
      width: 26,
      child: _input(
        c,
        keyboardType: TextInputType.number,
        align: TextAlign.center,
        formatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(_digits2),
        ],
      ),
    );
    Widget unit(String text) => Text(text, style: _valueStyle(14));
    return _tile(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(label),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                number(h),
                unit(duration ? 'h ' : ':'),
                number(m),
                if (duration) unit('m'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A value chosen from a picker, with a clear button once it has one.
  Widget _pickerBody(
    String label,
    String value, {
    VoidCallback? onClear,
    Color? color,
  }) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _label(label),
            const SizedBox(height: 2),
            Text(
              value.isEmpty ? _empty : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _valueStyle(
                15,
                empty: value.isEmpty,
              ).copyWith(color: value.isEmpty ? null : color),
            ),
          ],
        ),
      ),
      if (value.isNotEmpty && onClear != null)
        GestureDetector(
          onTap: onClear,
          child: const Icon(Icons.close, size: 15, color: _grey),
        ),
    ],
  );

  Widget _dateBody(String label, TextEditingController controller) => InkWell(
    onTap: () => _selectDate(controller),
    child: _pickerBody(
      label,
      controller.text,
      onClear: () => setState(controller.clear),
    ),
  );

  Widget _date(String label, TextEditingController controller) =>
      _tile(_dateBody(label, controller), onTap: () => _selectDate(controller));

  Widget _airlineTile(String label, TextEditingController controller) => _tile(
    _pickerBody(
      label,
      controller.text,
      onClear: () => setState(controller.clear),
    ),
    onTap: () => _showAirlineSearchDialog(controller),
  );

  Widget _departureNode() => Column(
    children: [
      _line([
        _airportTile('Airport', _departureAirportController),
        _date('Date', _dateController),
        _pair('Time', _departureHoursController, _departureMinutesController),
      ]),
      _line([
        _text('Terminal', _departureTerminalController),
        _text('Gate', _departureGateController),
      ]),
    ],
  );

  Widget _airNode() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _line([
        _airlineTile('Airline', _airlineController),
        _text(
          'Flight Number',
          _flightNumberController,
          formatters: [UpperCaseTextFormatter()],
        ),
      ]),
      _line([
        _tile(
          _pickerBody(
            'Aircraft',
            _aircraftController.text,
            onClear: () => setState(_aircraftController.clear),
          ),
          onTap: _showAircraftDialog,
          key: const Key('aircraft'),
        ),
        _pair(
          'Duration',
          _durationHoursController,
          _durationMinutesController,
          duration: true,
        ),
      ]),
      _line([
        _seatClassTile(),
        _pair(
          'Delay',
          _delayHoursController,
          _delayMinutesController,
          duration: true,
        ),
      ]),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          _chip('Flown', !_isCanceled, () {
            setState(() => _isCanceled = false);
          }),
          _chip('Canceled', _isCanceled, () {
            setState(() => _isCanceled = true);
          }),
        ],
      ),
    ],
  );

  Widget _seatClassTile() => PopupMenuButton<String>(
    key: const Key('seat-class'),
    tooltip: '',
    onSelected: (value) => setState(() => _selectedSeatClass = value),
    itemBuilder: (_) => [
      const PopupMenuItem(value: '', child: Text('--')),
      for (final name in _seatClassColors.keys)
        PopupMenuItem(
          value: name,
          child: Text(
            trSeatClass(name),
            style: TextStyle(
              color: _seatClassColors[name],
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
    ],
    child: Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
      decoration: BoxDecoration(
        color: _field,
        borderRadius: BorderRadius.circular(12),
      ),
      child: _pickerBody(
        'Seat Class',
        _selectedSeatClass.isEmpty ? '' : trSeatClass(_selectedSeatClass),
        color: _seatClassColors[_selectedSeatClass],
      ),
    ),
  );

  Widget _arrivalNode() => Column(
    children: [
      _line([
        _airportTile('Airport ', _destinationAirportController),
        _pair('Time', _arrivalHoursController, _arrivalMinutesController),
      ]),
      _line([
        _text('Terminal', _arrivalTerminalController),
        _text('Gate', _arrivalGateController),
      ]),
    ],
  );

  Widget _chip(String label, bool on, VoidCallback onTap, {Key? key}) =>
      ChoiceChip(
        key: key,
        label: Text(tr(label)),
        selected: on,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: _purple,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? _purple : const Color(0xFFD9DCE6)),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          color: on ? Colors.white : _ink,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      );

  Widget _afterNode() {
    final memoFilled =
        _memoController.text.isNotEmpty || _flightLogPhotos.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            _chip('Ticket & Price', _showTicket, () {
              setState(() => _showTicket = !_showTicket);
            }, key: const Key('chip-ticket')),
            _chip('My Score', _showScore, () {
              setState(() => _showScore = !_showScore);
            }, key: const Key('chip-score')),
            _chip(
              'Memo & Photos',
              memoFilled,
              _showMemoDialog,
              key: const Key('chip-memo'),
            ),
          ],
        ),
        if (_showTicket)
          KeyedSubtree(key: _sectionKeys['Ticket'], child: _ticketSection()),
        if (_showScore) _scoreSection(),
      ],
    );
  }

  Widget _unitSwitch(bool miles, ValueChanged<bool> onChanged) => _tile(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          child: Row(
            children: [
              _chip('USD', !miles, () => onChanged(false)),
              const SizedBox(width: 4),
              _chip('Miles', miles, () => onChanged(true)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _ticketSection() {
    final premium = [
      'Premium Economy',
      'Business',
      'First',
    ].contains(_selectedSeatClass);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line([
          _number('Price', _ticketPriceController),
          _unitSwitch(_isMileageTicket, (miles) {
            setState(() {
              _isMileageTicket = miles;
              if (miles) {
                _mileageAirlineController.text = _airlineController.text;
              } else {
                _vatController.clear();
              }
            });
          }),
        ]),
        if (_isMileageTicket)
          _line([
            _airlineTile('Mileage Program', _mileageAirlineController),
            _number('VAT', _vatController),
          ]),
        _line([
          _date('Booking Date', _bookingDateController),
          _tile(
            _pickerBody(
              'Ticket Photo',
              (_ticketPhotoPath ?? '').isEmpty ? '' : '✓',
              onClear: () => setState(() => _ticketPhotoPath = ''),
            ),
            onTap: () =>
                _pickImage((path) => setState(() => _ticketPhotoPath = path)),
          ),
        ]),
        if ((_ticketPhotoPath ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(height: 140, child: _photo(_ticketPhotoPath!)),
            ),
          ),
        _switchRow(
          'Through-ticket',
          '(link flights with same price)',
          _isThroughTicket,
          _isTicketPriceUnknown && !_isThroughTicket
              ? null
              : (value) => setState(() {
                  _isThroughTicket = value;
                  if (!value) {
                    if (_currentItinerary != null &&
                        widget.initialLog != null &&
                        _currentItinerary!.flightLogIds.isNotEmpty &&
                        _currentItinerary!.flightLogIds.first !=
                            widget.initialLog!.id &&
                        parseAmount(_ticketPriceController.text) ==
                            _currentItinerary!.ticketPrice) {
                      _ticketPriceController.clear();
                      _vatController.clear();
                    }
                    _linkedLogs.clear();
                    _currentItinerary = null;
                  }
                }),
        ),
        if (_isThroughTicket) _buildLinkedFlightsSection(),
        if (premium) _upgradeSection(),
      ],
    );
  }

  Widget _switchRow(
    String title,
    String? subtitle,
    bool value,
    ValueChanged<bool>? onChanged,
  ) => SwitchListTile(
    key: Key('switch-$title'),
    contentPadding: EdgeInsets.zero,
    dense: true,
    activeTrackColor: _purple,
    title: Text(
      tr(title),
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
    ),
    subtitle: subtitle == null
        ? null
        : Text(tr(subtitle), style: const TextStyle(fontSize: 11.5)),
    value: value,
    onChanged: onChanged,
  );

  Widget _upgradeSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _switchRow('Seat Upgrade', null, _wasUpgraded, (value) {
        setState(() {
          _wasUpgraded = value;
          if (!value) {
            _isUpgradeInMiles = false;
            _upgradePriceController.clear();
            _upgradeVatController.clear();
            _upgradeDateController.clear();
            _upgradeMileageAirlineController.clear();
          }
        });
      }),
      if (_wasUpgraded) ...[
        _line([
          _number('Upgrade Price', _upgradePriceController),
          _unitSwitch(_isUpgradeInMiles, (miles) {
            setState(() {
              _isUpgradeInMiles = miles;
              if (miles) {
                _upgradeMileageAirlineController.text = _airlineController.text;
              } else {
                _upgradeVatController.clear();
              }
            });
          }),
        ]),
        if (_isUpgradeInMiles)
          _line([
            _airlineTile('Mileage Program', _upgradeMileageAirlineController),
            _number('VAT', _upgradeVatController),
          ]),
        _line([_date('Upgrade Date', _upgradeDateController)]),
      ],
    ],
  );

  Widget _scoreSection() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: _tile(
      Column(
        children: [
          Text(
            _rating == 0 ? _empty : '${_rating.toStringAsFixed(1)} ★',
            style: _valueStyle(
              22,
              empty: _rating == 0,
            ).copyWith(color: _rating == 0 ? null : Colors.amber.shade800),
          ),
          FittedBox(
            child: RatingBar.builder(
              initialRating: _rating,
              minRating: 0,
              allowHalfRating: true,
              itemCount: 5,
              itemPadding: const EdgeInsets.symmetric(horizontal: 4),
              itemBuilder: (context, _) =>
                  Icon(Icons.star_rate_rounded, color: Colors.amber.shade700),
              unratedColor: Colors.grey.shade300,
              onRatingUpdate: (rating) => setState(() => _rating = rating),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _photo(String path) {
    Widget broken(BuildContext _, Object _, StackTrace? _) =>
        const Icon(Icons.broken_image_outlined, color: _grey);
    return kIsWeb || path.startsWith('http')
        ? Image.network(path, fit: BoxFit.cover, errorBuilder: broken)
        : Image.file(photoFile(path), fit: BoxFit.cover, errorBuilder: broken);
  }

  Future<void> _showAircraftDialog() async {
    var query = '';
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final found = _aircraftModels
              .where((m) => m.toLowerCase().contains(query.toLowerCase()))
              .toList();
          final typed = query.trim();
          return AlertDialog(
            title: Text(tr('Aircraft')),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    onChanged: (v) => setDialogState(() => query = v),
                    decoration: InputDecoration(
                      labelText: tr('Search'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        // Anything typed can be used as it is.
                        if (typed.isNotEmpty)
                          ListTile(
                            leading: const Icon(Icons.edit),
                            title: Text(typed),
                            subtitle: Text(tr('Direct Input')),
                            onTap: () => Navigator.pop(context, typed),
                          ),
                        for (final model in found)
                          ListTile(
                            title: Text(model),
                            onTap: () => Navigator.pop(context, model),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr('Cancel')),
              ),
            ],
          );
        },
      ),
    );
    if (picked != null) setState(() => _aircraftController.text = picked);
  }

  // 🚀 [통일] Airline 및 Mileage Program 검색용 통합 다이얼로그
  Future<void> _showAirlineSearchDialog(
    TextEditingController controller,
  ) async {
    final provider = Provider.of<AirlineProvider>(context, listen: false);
    final allAirlines = provider.airlines.map((a) => a.name).toList();

    final selectedAirline = await showDialog<String>(
      context: context,
      builder: (context) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final filteredAirlines = allAirlines
                .where(
                  (airline) =>
                      airline.toLowerCase().contains(searchQuery.toLowerCase()),
                )
                .toList();

            return AlertDialog(
              title: Text(tr('Search Airline')),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      onChanged: (value) {
                        setDialogState(() {
                          searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        labelText: tr('Search'),
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      autofocus: true,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: filteredAirlines.length,
                        itemBuilder: (context, index) {
                          final airlineName = filteredAirlines[index];
                          return ListTile(
                            title: Text(airlineName),
                            onTap: () {
                              Navigator.of(context).pop(airlineName);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(tr('Cancel')),
                ),
              ],
            );
          },
        );
      },
    );

    if (selectedAirline != null) {
      setState(() {
        controller.text = selectedAirline;
        // Airline을 선택했을 때 만약 Mileage Ticket 상태라면 Mileage Airline도 자동으로 채워줌
        if (controller == _airlineController && _isMileageTicket) {
          _mileageAirlineController.text = selectedAirline;
        }
      });
    }
  }

  Widget _buildBottomButtons() => FlightLogActions(
    busy: _isLoading,
    onCancel: () => Navigator.pop(context),
    onSave: _saveFlightLog,
    onDelete: widget.isEditing && widget.initialLog != null
        ? () async {
            final removed = await deleteFlightLog(context, widget.initialLog!);
            if (removed && mounted) Navigator.pop(context);
          }
        : null,
  );

  Future<void> _pickImage(Function(String) onImagePicked) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(tr('Photo Library')),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: Text(tr('Camera')),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final pickedFile = await keepPhoto(await picker.pickImage(source: source));
    if (pickedFile != null && mounted) {
      onImagePicked(pickedFile.path);
    }
  }

  void _showMemoDialog() {
    final tempMemoController = TextEditingController(
      text: _memoController.text,
    );
    final tempPhotos = List<String>.from(_flightLogPhotos);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Widget photoPreview(String path, int index) {
              return Stack(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _photo(path),
                    ),
                  ),
                  Positioned(
                    top: -8,
                    right: -8,
                    child: IconButton(
                      icon: const Icon(
                        Icons.remove_circle,
                        color: Colors.red,
                        size: 20,
                      ),
                      onPressed: () =>
                          setStateDialog(() => tempPhotos.removeAt(index)),
                    ),
                  ),
                ],
              );
            }

            return AlertDialog(
              title: Text(tr('Memo & Photos')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Memo:'),
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: tempMemoController,
                      maxLines: 5,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: tr('Write notes...'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      tr('Photos:'),
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        GestureDetector(
                          onTap: () => _pickImage(
                            (path) {
                              if (dialogContext.mounted) {
                                setStateDialog(() => tempPhotos.add(path));
                              }
                            },
                          ),
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.add_a_photo,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ),
                        ...tempPhotos.asMap().entries.map(
                          (e) => photoPreview(e.value, e.key),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: Text(tr('Cancel')),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                ElevatedButton(
                  child: Text(tr('Save')),
                  onPressed: () {
                    setState(() {
                      _memoController.text = tempMemoController.text;
                      _flightLogPhotos = tempPhotos;
                    });
                    Navigator.of(dialogContext).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildLinkedFlightsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            children: [
              if (_linkedLogs.isNotEmpty)
                ..._linkedLogs.map(
                  (log) => ListTile(
                    leading: const Icon(Icons.flight),
                    title: Text(tr('${log.airlineName} ${log.flightNumber}')),
                    subtitle: Text(
                      tr(
                        '${flagIata(log.departureIata)} → ${flagIata(log.arrivalIata)}',
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.link_off, color: Colors.red),
                      onPressed: () {
                        setState(() {
                          _linkedLogs.remove(log);
                        });
                      },
                    ),
                  ),
                ),
              Center(
                child: ElevatedButton.icon(
                  onPressed: _showLinkFlightDialog,
                  icon: const Icon(Icons.add_link),
                  label: Text(tr('Add Flight to Link')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLinkFlightDialog() {
    final provider = Provider.of<AirlineProvider>(context, listen: false);
    final currentLogId = widget.initialLog?.id;
    final linkedLogIds = _linkedLogs.map((log) => log.id).toSet();
    final availableLogs = provider.allFlightLogs.where((log) {
      return log.id != currentLogId &&
          !linkedLogIds.contains(log.id) &&
          log.itineraryId == null;
    }).toList();

    final Set<FlightLog> selectedLogs = {};

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(tr('Select Flights to Link')),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  itemCount: availableLogs.length,
                  itemBuilder: (context, index) {
                    final log = availableLogs[index];
                    return CheckboxListTile(
                      title: Text(tr('${log.airlineName} ${log.flightNumber}')),
                      subtitle: Text(
                        tr(
                          '${log.date} / ${flagIata(log.departureIata)}→${flagIata(log.arrivalIata)}',
                        ),
                      ),
                      value: selectedLogs.contains(log),
                      onChanged: (isSelected) {
                        setStateDialog(() {
                          if (isSelected ?? false) {
                            selectedLogs.add(log);
                          } else {
                            selectedLogs.remove(log);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(tr('Cancel')),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _linkedLogs.addAll(selectedLogs);
                    });
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(tr('Link Selected')),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
