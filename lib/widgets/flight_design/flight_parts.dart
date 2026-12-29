// Data and building blocks shared by every flight design.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/utils/airline_merge.dart';
import 'package:jidoapp/widgets/flight_design/airline_banner.dart';
import 'package:provider/provider.dart';

enum Cabin { economy, premium, business, first }

bool _known(String? v) =>
    v != null && v.trim().isNotEmpty && v.trim().toLowerCase() != 'unknown';

/// A saved airport code, not one of the placeholders for a missing one.
bool isAirportCode(String? code) => _known(code) && code != 'N/A';

extension FlownFlights on Airline {
  /// Flights actually taken up through today: cancelled and future ones do not count.
  int get flownTimes {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 59, 59);
    return logs.fold(0, (sum, log) {
      if (log.isCanceled) return sum;
      final d = DateTime.tryParse(log.date);
      if (d != null && d.isAfter(today)) return sum;
      return sum + log.times;
    });
  }
}

/// The airline a flight was logged under. The name decides, because many
/// airlines share a code.
Airline? airlineOfLog(FlightLog log, List<Airline> airlines) =>
    findAirlineFor(airlines, log.airlineName ?? '', log.airlineCode ?? 'N/A');

Color parseAirlineColor(String? hex) {
  if (hex == null || hex.isEmpty) return Colors.deepPurple.shade700;
  final value = hex.replaceFirst('#', '');
  return Color(
    int.tryParse(value.length == 6 ? 'ff$value' : value, radix: 16) ??
        0xFF512DA8,
  );
}

/// One logged flight, ready to draw.
class FlightView {
  FlightView({required this.log, required this.airline, this.from, this.to});

  factory FlightView.of(
    FlightLog log,
    Iterable<Airline> airlines,
    Map<String, Airport> airports,
  ) {
    return FlightView(
      log: log,
      airline: airlineOfLog(
        log,
        airlines is List<Airline> ? airlines : airlines.toList(),
      ),
      from: airports[log.departureIata],
      to: airports[log.arrivalIata],
    );
  }

  final FlightLog log;
  final Airline? airline;
  final Airport? from;
  final Airport? to;

  String get airlineName => _known(log.airlineName) ? log.airlineName! : '--';
  String get airlineCode => log.airlineCode ?? '';
  Color get rawColor => parseAirlineColor(airline?.themeColorHex ?? '#673AB7');

  /// Cancelled flights lose their livery.
  Color get color => cancelled ? const Color(0xFF8E9099) : rawColor;

  /// The airline colour, darkened enough to read as text on white.
  Color get ink {
    final hsl = HSLColor.fromColor(color);
    return color.computeLuminance() < .35
        ? color
        : hsl.withLightness(math.min(hsl.lightness, .33)).toColor();
  }

  String get bannerPath => airlineBannerPath(airline);

  String get dep => flagIata(log.departureIata);
  String get arr => flagIata(log.arrivalIata);
  String get depCity => _city(from) ?? dep;
  String get arrCity => _city(to) ?? arr;
  static String? _city(Airport? a) =>
      a == null ? null : (_known(a.city) ? a.city : null);

  DateTime? get day => DateTime.tryParse(log.date);
  String get date => _format(DateFormat.MMMd);
  String get longDate => _format(DateFormat.yMMMd);
  String _format(DateFormat Function(String) pattern) {
    final d = day;
    if (d == null) return _known(log.date) ? tr(log.date) : '--';
    try {
      return pattern(AppLocale.instance.locale.languageCode).format(d);
    } catch (_) {
      // Date symbols for this language are not loaded yet.
      return log.date;
    }
  }

  String get flightNo =>
      _known(log.flightNumber) ? log.flightNumber.toUpperCase() : '--';
  String get depTime => _known(log.scheduledDepartureTime)
      ? log.scheduledDepartureTime!
      : '--:--';
  String get arrTime =>
      _known(log.scheduledArrivalTime) ? log.scheduledArrivalTime! : '--:--';
  String? get duration => _known(log.duration) ? log.duration : null;
  String? get delay => !cancelled && _known(log.delay) ? log.delay : null;
  String? get aircraft => _known(log.aircraft) ? log.aircraft : null;
  bool get cancelled => log.isCanceled;

  /// Logged ahead of time: has not landed yet.
  bool get upcoming =>
      !cancelled &&
      FlightTiming.of(log, {
        if (from != null) from!.iataCode: from!,
        if (to != null) to!.iataCode: to!,
      }).isUpcoming(DateTime.now());
  double get rating => cancelled ? 0 : log.rating;

  static String _or(String? v) => _known(v) ? v! : '--';
  String get terminal => _or(log.departureTerminal);
  String get gate => _or(log.departureGate);
  String get arrTerminal => _or(log.arrivalTerminal);
  String get arrGate => _or(log.arrivalGate);

  Cabin get cabin => switch (log.seatClass) {
    'First' => Cabin.first,
    'Business' => Cabin.business,
    'Premium Economy' => Cabin.premium,
    _ => Cabin.economy,
  };

  /// First and Business get a frame and a tint in every design.
  bool get isPremiumCabin => cabin == Cabin.first || cabin == Cabin.business;
  Color get cabinColor => switch (cabin) {
    Cabin.first => const Color(0xFFC2185B),
    Cabin.business => const Color(0xFF7B1FA2),
    Cabin.premium => const Color(0xFF3949AB),
    Cabin.economy => const Color(0xFF6B7280),
  };
  Color get cabinTint => switch (cabin) {
    Cabin.first => const Color(0xFFFCE4EC),
    Cabin.business => const Color(0xFFF3E5F5),
    _ => Colors.white,
  };
  double get cabinBorderWidth => switch (cabin) {
    Cabin.first => 3.5,
    Cabin.business => 2.5,
    _ => 0,
  };
  Border? get cabinBorder => isPremiumCabin
      ? Border.all(color: cabinColor, width: cabinBorderWidth)
      : null;
  String get cabinName => trSeatClass(log.seatClass ?? 'Economy');
}

/// The cabin pill. Economy shows nothing unless [showEconomy].
class CabinBadge extends StatelessWidget {
  const CabinBadge(this.flight, {super.key, this.showEconomy = false});

  final FlightView flight;
  final bool showEconomy;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final cabin = flight.cabin;
    if (flight.cancelled || (cabin == Cabin.economy && !showEconomy)) {
      return const SizedBox.shrink();
    }
    final colors = switch (cabin) {
      Cabin.first => const [Color(0xFF880E4F), Color(0xFFE0457B)],
      Cabin.business => const [Color(0xFF4A148C), Color(0xFF9C4DCC)],
      Cabin.premium => const [Color(0xFF283593), Color(0xFF5C6BC0)],
      Cabin.economy => const [Color(0xFF6B7280), Color(0xFF6B7280)],
    };
    final icon = switch (cabin) {
      Cabin.first => Icons.diamond_rounded,
      Cabin.business => Icons.star_rounded,
      Cabin.premium => Icons.grade_rounded,
      Cabin.economy => Icons.airline_seat_recline_normal_rounded,
    };
    final accent = cabin == Cabin.first
        ? const Color(0xFFFFD54F)
        : Colors.white;
    return Container(
      key: ValueKey('cabin-${cabin.name}'),
      padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(20),
        border: cabin == Cabin.first
            ? Border.all(color: const Color(0xFFFFD54F), width: 1.2)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: accent),
          const SizedBox(width: 3),
          Flexible(
            child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(
              flight.cabinName,
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: .4,
              ),
            )),
          ),
        ],
      ),
    );
  }
}

/// The airline's banner logo, or its name when there is no image.
class AirlineLogo extends StatelessWidget {
  const AirlineLogo(
    this.flight, {
    super.key,
    this.height = 20,
    this.chip = false,
    this.fallbackColor,
  });

  final FlightView flight;
  final double height;

  /// Sets the logo on a white plate, for coloured backgrounds.
  final bool chip;
  final Color? fallbackColor;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      flight.bannerPath,
      height: height,
      width: height * 4,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      errorBuilder: (_, _, _) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: height * 7),
        child: Text(
          flight.airlineName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: height * .65,
            fontWeight: FontWeight.w800,
            color: chip ? flight.ink : (fallbackColor ?? flight.ink),
          ),
        ),
      ),
    );
    final logo = flight.cancelled
        ? ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.srcATop),
            child: image,
          )
        : image;
    return Semantics(
      label: flight.airlineName,
      child: chip
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(7),
              ),
              child: logo,
            )
          : logo,
    );
  }
}

/// The user's rating, drawn as airplanes.
class PlaneStars extends StatelessWidget {
  const PlaneStars(this.rating, {super.key, this.size = 14, this.empty});

  final double rating;
  final double size;
  final Color? empty;

  @override
  Widget build(BuildContext context) {
    if (rating <= 0) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Stack(
            children: [
              Icon(
                Icons.airplanemode_active,
                size: size,
                color: empty ?? const Color(0xFFDADDE5),
              ),
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: (rating - i).clamp(0, 1).toDouble(),
                  child: Icon(
                    Icons.airplanemode_active,
                    size: size,
                    color: const Color(0xFFFFB300),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// "+ 35m" or "CANCELED"; nothing otherwise.
class StatusTag extends StatelessWidget {
  const StatusTag(this.flight, {super.key, this.dark = false});

  final FlightView flight;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    if (!flight.cancelled) {
      if (flight.delay == null) return const SizedBox.shrink();
      // A delay is a footnote, not a warning: quiet text, no badge.
      return Text(
        '+ ${tr(flight.delay!)}',
        maxLines: 1,
        style: TextStyle(
          color: dark ? const Color(0x99FFFFFF) : const Color(0xFF9497A3),
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      );
    }
    final text = tr('CANCELED');
    final color = dark ? const Color(0xFFFF6B6B) : const Color(0xFFD32F2F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .6)),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: .4,
        ),
      ),
    );
  }
}

/// Departure and arrival terminal and gate. Every design carries these.
class TerminalStrip extends StatelessWidget {
  const TerminalStrip(
    this.flight, {
    super.key,
    this.color = const Color(0xFF1F2430),
    this.muted = const Color(0xFF80869A),
    this.fill,
    this.font,
  });

  final FlightView flight;
  final Color color;
  final Color muted;
  final Color? fill;
  final String? font;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    Widget cell(String label, String value) => Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tr(label),
              maxLines: 1,
              style: TextStyle(
                fontSize: 9,
                color: muted,
                fontFamily: font,
                fontFamilyFallback: font == null ? null : const ['monospace'],
              ),
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
              fontFamily: font,
              fontFamilyFallback: font == null ? null : const ['monospace'],
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          cell('Terminal', flight.terminal),
          cell('Gate', flight.gate),
          cell('Arr. Terminal', flight.arrTerminal),
          cell('Arr. Gate', flight.arrGate),
        ],
      ),
    );
  }
}

/// Text that shrinks instead of overflowing.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(text, maxLines: 1, style: style),
  );
}

// ---------------------------------------------------------------- maps

/// Web Mercator position on a world [worldSize] units wide.
Offset mercator(double lat, double lon) {
  final clamped = lat.clamp(-84.0, 84.0) * math.pi / 180;
  final y = math.log(math.tan(math.pi / 4 + clamped / 2));
  return Offset(
    (lon + 180) / 360 * worldSize,
    (1 - y / math.pi) / 2 * worldSize,
  );
}

const worldSize = 1024.0;

/// The great circle between two airports, broken at the date line.
List<List<Offset>> greatCircle(Airport a, Airport b, {int steps = 40}) {
  double rad(double d) => d * math.pi / 180;
  final lat1 = rad(a.latitude), lon1 = rad(a.longitude);
  final lat2 = rad(b.latitude), lon2 = rad(b.longitude);
  final d = math.acos(
    (math.sin(lat1) * math.sin(lat2) +
            math.cos(lat1) * math.cos(lat2) * math.cos(lon2 - lon1))
        .clamp(-1.0, 1.0),
  );
  if (d < .001) {
    return [
      [mercator(a.latitude, a.longitude), mercator(b.latitude, b.longitude)],
    ];
  }
  final antipodal = (math.pi - d).abs() < .001;
  final dLon = ((b.longitude - a.longitude + 540) % 360) - 180;
  final parts = <List<Offset>>[[]];
  double? last;
  for (var i = 0; i <= steps; i++) {
    final f = i / steps;
    final double lat;
    final double lon;
    if (antipodal) {
      lat = a.latitude + (b.latitude - a.latitude) * f;
      lon = ((a.longitude + dLon * f + 540) % 360) - 180;
    } else {
      final p = math.sin((1 - f) * d) / math.sin(d);
      final q = math.sin(f * d) / math.sin(d);
      final x =
          p * math.cos(lat1) * math.cos(lon1) +
          q * math.cos(lat2) * math.cos(lon2);
      final y =
          p * math.cos(lat1) * math.sin(lon1) +
          q * math.cos(lat2) * math.sin(lon2);
      final z = p * math.sin(lat1) + q * math.sin(lat2);
      lat = math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi;
      lon = math.atan2(y, x) * 180 / math.pi;
    }
    if (last != null && (lon - last).abs() > 180) parts.add([]);
    last = lon;
    parts.last.add(mercator(lat, lon));
  }
  return parts;
}

/// Joins the pieces of a route that was broken at the date line into one
/// unbroken line, carrying on past the edge of the map (x beyond 0..[worldSize]).
List<Offset> _joinAcrossDateLine(List<List<Offset>> parts) {
  final joined = <Offset>[];
  var shift = 0.0;
  for (final part in parts) {
    for (final p in part) {
      if (joined.isNotEmpty) {
        final previous = joined.last.dx - shift;
        if (p.dx - previous > worldSize / 2) {
          shift -= worldSize;
        } else if (previous - p.dx > worldSize / 2) {
          shift += worldSize;
        }
      }
      joined.add(Offset(p.dx + shift, p.dy));
    }
  }
  return joined;
}

final _worldPaths = Expando<ui.Path>();

/// Country outlines as one path, or null when no countries are loaded.
ui.Path? worldPathOf(BuildContext context) {
  final List<dynamic> countries;
  try {
    countries = context.read<CountryProvider>().allCountries;
  } on ProviderNotFoundException {
    return null;
  }
  if (countries.isEmpty) return null;
  return _worldPaths[countries] ??= () {
    final path = ui.Path();
    for (final country in context.read<CountryProvider>().allCountries) {
      for (final polygon in country.polygonsData) {
        final ring = polygon.first;
        if (ring.length < 3) continue;
        Offset? last;
        for (var i = 0; i < ring.length; i++) {
          final p = mercator(ring[i].latitude, ring[i].longitude);
          if (last == null) {
            path.moveTo(p.dx, p.dy);
          } else if ((p - last).distanceSquared < .6) {
            continue;
          } else {
            path.lineTo(p.dx, p.dy);
          }
          last = p;
        }
        path.close();
      }
    }
    return path;
  }();
}

/// A still map: land, great-circle routes and airport dots, framed on them.
class RouteMapPainter extends CustomPainter {
  RouteMapPainter({
    required this.world,
    required this.routes,
    required this.colors,
    this.land = Colors.white,
    this.border = const Color(0xFFC5D3E2),
    this.sea = const Color(0xFFDCEAF7),
    this.dashed = false,
    this.wholeWorld = false,
  });

  final ui.Path? world;
  final List<(Airport, Airport)> routes;
  final List<Color> colors;
  final Color land, border, sea;
  final bool dashed;
  final bool wholeWorld;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = sea);
    // A single route over the date line is drawn unbroken, so the map is
    // framed on the Pacific instead of cutting the route in two.
    final unwrap = !wholeWorld && routes.length == 1;
    final lines = unwrap
        ? [_joinAcrossDateLine(greatCircle(routes.first.$1, routes.first.$2))]
        : [for (final r in routes) ...greatCircle(r.$1, r.$2)];
    Rect frame;
    if (wholeWorld || lines.isEmpty) {
      final c = mercator(25, 10);
      final width = worldSize;
      frame = Rect.fromCenter(
        center: c,
        width: width,
        height: width * size.height / size.width,
      );
    } else {
      final points = lines.expand((l) => l);
      var minX = double.infinity, minY = double.infinity;
      var maxX = -double.infinity, maxY = -double.infinity;
      for (final p in points) {
        minX = math.min(minX, p.dx);
        maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy);
        maxY = math.max(maxY, p.dy);
      }
      var w = math.max(maxX - minX, 70) * 1.35;
      var h = math.max(maxY - minY, 30) * 1.9;
      if (w / h < size.width / size.height) {
        w = h * size.width / size.height;
      } else {
        h = w * size.height / size.width;
      }
      frame = Rect.fromCenter(
        center: Offset((minX + maxX) / 2, (minY + maxY) / 2),
        width: w,
        height: h,
      );
    }
    final scale = size.width / frame.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(-frame.left, -frame.top);
    final outline = world;
    if (outline != null) {
      // The land is repeated to the east and west so a frame that runs past
      // the date line still has map under it.
      for (final shift in const [-worldSize, 0.0, worldSize]) {
        if (frame.right < shift || frame.left > shift + worldSize) continue;
        canvas.save();
        canvas.translate(shift, 0);
        canvas.drawPath(outline, Paint()..color = land);
        canvas.drawPath(
          outline,
          Paint()
            ..color = border
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7 / scale,
        );
        canvas.restore();
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 / scale
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].length < 2) continue;
      line.color = colors[i % colors.length];
      var path = ui.Path()..addPolygon(lines[i], false);
      if (dashed) {
        final dashes = ui.Path();
        for (final metric in path.computeMetrics()) {
          for (var d = 0.0; d < metric.length; d += 9 / scale) {
            dashes.addPath(metric.extractPath(d, d + 5 / scale), Offset.zero);
          }
        }
        path = dashes;
      }
      canvas.drawPath(path, line);
    }
    if (unwrap && lines.first.length >= 2) {
      for (final p in [lines.first.first, lines.first.last]) {
        canvas.drawCircle(p, 4 / scale, Paint()..color = colors.first);
        canvas.drawCircle(p, 1.8 / scale, Paint()..color = Colors.white);
      }
    } else {
      for (final r in routes) {
        for (final a in [r.$1, r.$2]) {
          final p = mercator(a.latitude, a.longitude);
          canvas.drawCircle(p, 4 / scale, Paint()..color = colors.first);
          canvas.drawCircle(p, 1.8 / scale, Paint()..color = Colors.white);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RouteMapPainter old) =>
      old.world != world ||
      !listEquals(_codes(old.routes), _codes(routes)) ||
      !listEquals(old.colors, colors) ||
      old.dashed != dashed ||
      old.sea != sea;

  static List<String> _codes(List<(Airport, Airport)> routes) => [
    for (final (from, to) in routes) '${from.iataCode}-${to.iataCode}',
  ];
}

/// Flights, distance and time in the air over a set of logs.
class FlightTotals {
  const FlightTotals(this.flights, this.kilometres, this.hours);

  final int flights, kilometres, hours;

  static FlightTotals of(
    Iterable<FlightLog> logs,
    Map<String, Airport> airports,
  ) {
    var flights = 0, minutes = 0;
    var kilometres = 0.0;
    for (final log in logs) {
      flights += log.times;
      minutes += minutesOf(log.duration) * log.times;
      final from = airports[log.departureIata];
      final to = airports[log.arrivalIata];
      if (from != null && to != null) {
        kilometres +=
            // Vincenty, the default, throws for nearly antipodal airports.
            const Distance(calculator: Haversine()).as(
              LengthUnit.Kilometer,
              LatLng(from.latitude, from.longitude),
              LatLng(to.latitude, to.longitude),
            ) *
            log.times;
      }
    }
    return FlightTotals(flights, kilometres.round(), (minutes / 60).round());
  }

  /// Reads "13h 55m", "135m", "01:30" or bare minutes "45".
  static int minutesOf(String? duration) {
    if (duration == null) return 0;
    final s = duration.trim();
    if (s.isEmpty || s.toLowerCase() == 'unknown') return 0;
    final hms = RegExp(r'^(\d{1,3}):(\d{2})(?::\d{2})?$').firstMatch(s);
    if (hms != null) {
      return int.parse(hms[1]!) * 60 + int.parse(hms[2]!);
    }
    final hours = RegExp(r'(\d+)\s*h', caseSensitive: false).firstMatch(s);
    final minutes = RegExp(r'(\d+)\s*m', caseSensitive: false).firstMatch(s);
    if (hours != null || minutes != null) {
      return (int.tryParse(hours?.group(1) ?? '') ?? 0) * 60 +
          (int.tryParse(minutes?.group(1) ?? '') ?? 0);
    }
    final bare = int.tryParse(s);
    return bare != null && bare > 0 ? bare : 0;
  }
}
