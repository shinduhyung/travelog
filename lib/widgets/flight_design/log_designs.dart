// The ten flight log designs. Every one shows: airline, flight number, date,
// route, times, duration, delay or cancellation, cabin (First and Business
// framed and tinted), rating, aircraft where it fits, terminals and gates.

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';

import 'flight_design_prefs.dart';
import 'flight_parts.dart';

/// Colour behind the list.
Color logBackground(FlightLogStyle style) => switch (style) {
  FlightLogStyle.wallet => const Color(0xFF121317),
  FlightLogStyle.board => const Color(0xFF0B0D11),
  FlightLogStyle.vintage => const Color(0xFFEFE8DA),
  FlightLogStyle.logbook => const Color(0xFFF8F3E6),
  FlightLogStyle.boardingPass => const Color(0xFFE9EBF0),
  _ => const Color(0xFFF2F3F7),
};

bool isDarkLog(FlightLogStyle style) =>
    style == FlightLogStyle.wallet || style == FlightLogStyle.board;

const _mono = 'Courier';
const _monoFallback = ['monospace'];
const _serif = 'Georgia';
const _serifFallback = ['serif'];
const _ink = Color(0xFF1F2430);
const _muted = Color(0xFF80869A);

/// Two cards of one design, as the pickers show it (360 x 440).
class LogDesignPreview extends StatelessWidget {
  const LogDesignPreview({super.key, required this.style, required this.flight});

  final FlightLogStyle style;
  final FlightView flight;

  @override
  Widget build(BuildContext context) => Material(
    color: logBackground(style),
    child: OverflowBox(
      alignment: Alignment.topCenter,
      maxHeight: double.infinity,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            FlightCard(
              style: style,
              flight: flight,
              onOpen: () {},
              expanded: true,
            ),
            if (style != FlightLogStyle.itinerary) ...[
              const SizedBox(height: 10),
              FlightCard(
                style: style,
                flight: flight,
                onOpen: () {},
                last: true,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// One flight in the chosen design.
class FlightCard extends StatelessWidget {
  const FlightCard({
    super.key,
    required this.style,
    required this.flight,
    required this.onOpen,
    this.expanded = false,
    this.onExpand,
    this.last = false,
  });

  final FlightLogStyle style;
  final FlightView flight;
  final VoidCallback onOpen;

  /// Wallet only: whether this pass is pulled out of the stack.
  final bool expanded;
  final VoidCallback? onExpand;
  final bool last;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return switch (style) {
      FlightLogStyle.boardingPass => _boardingPass(),
      FlightLogStyle.wallet => _wallet(),
      FlightLogStyle.tracker => _tracker(),
      FlightLogStyle.board => _board(),
      FlightLogStyle.itinerary => ItineraryCard(
        flights: [flight],
        connections: const [],
        wrap: (_, child) => child,
        onOpen: (_) => onOpen(),
      ),
      FlightLogStyle.routeMap => _routeMap(context),
      FlightLogStyle.vintage => _vintage(),
      FlightLogStyle.livery => _livery(),
      FlightLogStyle.sky => _sky(),
      FlightLogStyle.logbook => _logbook(),
    };
  }

  Widget _tap({required Widget child, VoidCallback? onTap}) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap ?? onOpen,
    child: child,
  );

  /// White card that carries the First / Business frame.
  Widget _surface({
    required Widget child,
    double radius = 16,
    Color? color,
    EdgeInsets padding = EdgeInsets.zero,
  }) => Container(
    decoration: BoxDecoration(
      color: color ?? (flight.isPremiumCabin ? flight.cabinTint : Colors.white),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A1C1F2A),
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: flight.cabinBorder,
    ),
    clipBehavior: Clip.antiAlias,
    padding: padding,
    child: child,
  );

  Widget _label(String text, {Color color = _muted, String? font}) => FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(
    text,
    maxLines: 1,
    style: TextStyle(
      fontSize: 9.5,
      fontWeight: FontWeight.w800,
      letterSpacing: .8,
      color: color,
      fontFamily: font,
      fontFamilyFallback: font == _mono ? _monoFallback : null,
    ),
  ));

  Widget _code(
    String code,
    String sub, {
    bool end = false,
    double size = 28,
    Color color = _ink,
    Color subColor = _muted,
  }) => Column(
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      FitText(
        code,
        alignment: end ? Alignment.centerRight : Alignment.centerLeft,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: color,
          height: 1.1,
          decoration: flight.cancelled ? TextDecoration.lineThrough : null,
        ),
      ),
      Text(
        sub,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11.5, color: subColor),
      ),
    ],
  );

  /// Duration above a little flight path.
  Widget _path(Color color, {Color text = _muted}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (flight.duration != null)
        FitText(
          tr(flight.duration!),
          alignment: Alignment.center,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: text,
          ),
        ),
      Row(
        children: [
          Expanded(child: Divider(color: color.withValues(alpha: .35))),
          Transform.rotate(
            angle: 1.5708,
            child: Icon(Icons.flight, size: 18, color: color),
          ),
          Expanded(child: Divider(color: color.withValues(alpha: .35))),
        ],
      ),
    ],
  );

  Widget _pair(
    String label,
    String value, {
    Color color = _ink,
    Color muted = _muted,
    String? font,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _label(label, color: muted, font: font),
      FitText(
        value,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: color,
          fontFamily: font,
          fontFamilyFallback: font == _mono ? _monoFallback : null,
        ),
      ),
    ],
  );

  // ------------------------------------------------------------ 1

  Widget _boardingPass() {
    final f = flight;
    return _tap(
      child: _surface(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 12, 7),
                      child: Row(
                        children: [
                          AirlineLogo(f, height: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: f.cabin == Cabin.economy
                                  ? _label(tr('BOARDING PASS'))
                                  : CabinBadge(f),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(height: 3, color: f.color),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                      child: Row(
                        children: [
                          Expanded(child: _code(f.dep, f.depCity)),
                          SizedBox(width: 90, child: _path(f.ink)),
                          Expanded(child: _code(f.arr, f.arrCity, end: true)),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
                      child: Row(
                        children: [
                          Expanded(child: _pair(tr('DATE'), f.date)),
                          Expanded(child: _pair(tr('DEPARTURE'), f.depTime)),
                          Expanded(child: _pair(tr('ARRIVAL'), f.arrTime)),
                        ],
                      ),
                    ),
                    TerminalStrip(f),
                    if (f.cancelled || f.delay != null || f.rating > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                        child: Row(
                          children: [
                            StatusTag(f),
                            const Spacer(),
                            PlaneStars(f.rating),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              CustomPaint(
                painter: _Perforation(),
                child: SizedBox(
                  width: 82,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _pair(tr('FLIGHT'), f.flightNo, color: f.ink),
                        const SizedBox(height: 8),
                        _pair(tr('Gate'), f.gate),
                        const SizedBox(height: 8),
                        _pair(
                          tr('CLASS'),
                          f.cabinName,
                          color: f.cabin == Cabin.economy ? _ink : f.cabinColor,
                        ),
                        const Spacer(),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 26,
                          child: CustomPaint(painter: _Barcode(f.log.id, _ink)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 2

  Widget _wallet() {
    final f = flight;
    final base = f.color.computeLuminance() > .4 ? f.ink : f.color;
    final rim = switch (f.cabin) {
      Cabin.first => const Color(0xFFFFD54F),
      Cabin.business => const Color(0xFFD6A8FF),
      _ => Colors.white24,
    };
    final header = Row(
      children: [
        AirlineLogo(f, height: 16, chip: true),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              FitText(
                expanded
                    ? '${f.flightNo}  ·  ${f.date}'
                    : '${f.dep} → ${f.arr}',
                alignment: Alignment.centerRight,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              if (!expanded)
                FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(
                  [
                    f.date,
                    f.flightNo,
                    if (f.cancelled) tr('CANCELED'),
                  ].join(' · '),
                  maxLines: 1,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                )),
            ],
          ),
        ),
        if (!expanded && f.cabin != Cabin.economy) ...[
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 100),
            child: CabinBadge(f),
          ),
        ],
      ],
    );
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [base, Color.lerp(base, Colors.black, .28)!],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: rim, width: f.isPremiumCabin ? 2.5 : 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (!expanded) const SizedBox(height: 22),
          if (expanded) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _code(
                    f.dep,
                    f.depCity,
                    size: 42,
                    color: Colors.white,
                    subColor: Colors.white70,
                  ),
                ),
                SizedBox(
                  width: 90,
                  child: _path(Colors.white, text: Colors.white70),
                ),
                Expanded(
                  child: _code(
                    f.arr,
                    f.arrCity,
                    end: true,
                    size: 42,
                    color: Colors.white,
                    subColor: Colors.white70,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (label, value) in [
                  (tr('DEPARTURE'), f.depTime),
                  (tr('ARRIVAL'), f.arrTime),
                  (tr('CLASS'), f.cabinName),
                ])
                  Expanded(
                    child: _pair(
                      label,
                      value,
                      color: Colors.white,
                      muted: Colors.white60,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            TerminalStrip(
              f,
              color: Colors.white,
              muted: Colors.white60,
              fill: Colors.white12,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                StatusTag(f, dark: true),
                const SizedBox(width: 8),
                PlaneStars(f.rating, empty: Colors.white24),
                const Spacer(),
                Flexible(child: CabinBadge(f)),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
              ),
              child: CustomPaint(painter: _Barcode(f.log.id, _ink)),
            ),
          ],
        ],
      ),
    );
    return _tap(
      onTap: expanded ? onOpen : onExpand,
      child: expanded || last
          ? card
          // The next pass in the stack covers the bottom of this one.
          : Align(
              alignment: Alignment.topCenter,
              heightFactor: .78,
              child: card,
            ),
    );
  }

  // ------------------------------------------------------------ 3

  Widget _tracker() {
    final f = flight;
    return _tap(
      child: _surface(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
        child: Column(
          children: [
            Row(
              children: [
                AirlineLogo(f, height: 17),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: CabinBadge(f),
                  ),
                ),
                if (f.cancelled || f.delay != null) ...[
                  const SizedBox(width: 6),
                  StatusTag(f),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _code(f.depTime, '${f.dep} · ${f.depCity}', size: 25),
                ),
                SizedBox(width: 100, child: _path(f.ink)),
                Expanded(
                  child: _code(
                    f.arrTime,
                    '${f.arr} · ${f.arrCity}',
                    end: true,
                    size: 25,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final text in [f.flightNo, f.date, ?f.aircraft])
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x0F1F2430),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF545A6B),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                PlaneStars(f.rating, size: 13),
              ],
            ),
            const SizedBox(height: 6),
            TerminalStrip(f, fill: const Color(0x0A1F2430)),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 4

  Widget _board() {
    final f = flight;
    const amber = Color(0xFFFFC93C);
    const faint = Color(0xFF8C93A6);
    final big = TextStyle(
      color: Colors.white,
      fontSize: 18,
      fontWeight: FontWeight.w800,
      letterSpacing: .6,
      decoration: f.cancelled ? TextDecoration.lineThrough : null,
      decorationColor: Colors.white,
    );
    return _tap(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 11, 10, 10),
        decoration: BoxDecoration(
          color: f.isPremiumCabin
              ? f.cabinColor.withValues(alpha: .24)
              : const Color(0xFF12151C),
          border: Border(
            left: BorderSide(
              color: f.isPremiumCabin ? f.cabinColor : Colors.transparent,
              width: 5,
            ),
            bottom: const BorderSide(color: Color(0x22FFFFFF)),
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 66,
                  child: FitText(
                    f.depTime,
                    style: const TextStyle(
                      color: amber,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      fontFamily: _mono,
                      fontFamilyFallback: _monoFallback,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FitText(
                    '${f.arrCity.toUpperCase()}  ${f.arr}',
                    style: big,
                  ),
                ),
                const SizedBox(width: 8),
                Text(f.gate, style: big),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                SizedBox(
                  width: 74,
                  child: FitText(
                    f.date.toUpperCase(),
                    style: const TextStyle(color: faint, fontSize: 11),
                  ),
                ),
                AirlineLogo(f, height: 12, chip: true),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '${f.flightNo} · ${f.dep} → ${f.arrTime}'
                    '${f.duration == null ? '' : ' · ${tr(f.duration!)}'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: faint, fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                CabinBadge(f),
                const SizedBox(width: 6),
                PlaneStars(f.rating, size: 12, empty: Colors.white24),
                const Spacer(),
                if (f.cancelled)
                  StatusTag(f, dark: true)
                else ...[
                  StatusTag(f, dark: true),
                  const SizedBox(width: 8),
                  Text(
                    tr(f.upcoming ? 'Planned' : 'FLOWN'),
                    style: const TextStyle(
                      color: Color(0xFF4ADE80),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            TerminalStrip(f, color: Colors.white, muted: faint),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 6

  Widget _routeMap(BuildContext context) {
    final f = flight;
    final from = f.from, to = f.to;
    return _tap(
      child: _surface(
        radius: 18,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
              child: Row(
                children: [
                  AirlineLogo(f, height: 14),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FitText(
                      '${f.date} · ${f.flightNo}',
                      alignment: Alignment.centerRight,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 108,
              width: double.infinity,
              child: CustomPaint(
                painter: RouteMapPainter(
                  world: worldPathOf(context),
                  routes: [if (from != null && to != null) (from, to)],
                  colors: [f.color],
                  dashed: f.cancelled,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: _code(
                      f.dep,
                      '${f.depTime} · ${f.depCity}',
                      size: 25,
                    ),
                  ),
                  SizedBox(width: 96, child: _path(f.ink)),
                  Expanded(
                    child: _code(
                      f.arr,
                      '${f.arrTime} · ${f.arrCity}',
                      end: true,
                      size: 25,
                    ),
                  ),
                ],
              ),
            ),
            TerminalStrip(f),
            const Divider(height: 1, color: Color(0x141F2430)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              child: Row(
                children: [
                  PlaneStars(f.rating, size: 12),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f.aircraft ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, color: _muted),
                    ),
                  ),
                  if (f.cancelled || f.delay != null) ...[
                    const SizedBox(width: 6),
                    StatusTag(f),
                  ],
                  const SizedBox(width: 6),
                  CabinBadge(f),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 7

  Widget _vintage() {
    final f = flight;
    const paper = Color(0xFFFBF6EA);
    const brown = Color(0xFF2F281C);
    const faded = Color(0xFF8A7A55);
    Widget stop(String label, String city, String code) => Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 40,
          child: _label(label, color: faded, font: _mono),
        ),
        Expanded(
          child: Text(
            city.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: _mono,
              fontFamilyFallback: _monoFallback,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: brown,
            ),
          ),
        ),
        Text(
          code,
          style: const TextStyle(
            fontFamily: _mono,
            fontFamilyFallback: _monoFallback,
            fontSize: 19,
            fontWeight: FontWeight.w900,
            color: brown,
          ),
        ),
      ],
    );
    Widget cell(String label, String value) => Expanded(
      child: _pair(label, value, color: brown, muted: faded, font: _mono),
    );
    final stampColor = f.cancelled
        ? const Color(0xFFD32F2F)
        : const Color(0xFFA8362A);
    return _tap(
      child: _surface(
        radius: 8,
        color: f.isPremiumCabin ? f.cabinTint : paper,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 9),
              child: Column(
                children: [
                  Row(
                    children: [
                      AirlineLogo(f, height: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: f.cabin == Cabin.economy
                              ? _label(
                                  tr('PASSENGER TICKET'),
                                  color: brown,
                                  font: _mono,
                                )
                              : CabinBadge(f),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    color: f.color,
                  ),
                  stop(tr('FROM'), f.depCity, f.dep),
                  stop(tr('TO'), f.arrCity, f.arr),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      cell(tr('FLIGHT'), f.flightNo),
                      cell(tr('DATE'), f.date),
                      cell(tr('DEPARTURE'), f.depTime),
                      cell(tr('ARRIVAL'), f.arrTime),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TerminalStrip(f, color: brown, muted: faded, font: _mono),
                  Row(
                    children: [
                      PlaneStars(f.rating, size: 13),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          [
                            f.cabinName,
                            if (f.duration != null) tr(f.duration!),
                            ?f.aircraft,
                          ].join(' · '),
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: _mono,
                            fontFamilyFallback: _monoFallback,
                            fontSize: 10.5,
                            color: faded,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              right: 74,
              top: 36,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: -.22,
                  child: Opacity(
                    opacity: f.cancelled ? .95 : .62,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: stampColor, width: 2.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tr(
                          f.cancelled
                              ? 'CANCELED'
                              : f.upcoming
                              ? 'Planned'
                              : 'FLOWN',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: _mono,
                          fontFamilyFallback: _monoFallback,
                          fontSize: f.cancelled ? 17 : 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                          color: stampColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 8

  Widget _livery() {
    final f = flight;
    return _tap(
      child: _surface(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 72,
                child: CustomPaint(painter: _Tail(f.color, f.airlineCode)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 11, 13, 9),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AirlineLogo(f, height: 15),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              f.date,
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: _code(f.dep, f.depTime, size: 25)),
                          SizedBox(width: 80, child: _path(f.ink)),
                          Expanded(
                            child: _code(f.arr, f.arrTime, end: true, size: 25),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${f.flightNo}'
                              '${f.aircraft == null ? '' : ' · ${f.aircraft}'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 120),
                            child: f.cabin == Cabin.economy
                                ? _label(f.cabinName)
                                : CabinBadge(f),
                          ),
                        ],
                      ),
                      if (f.cancelled || f.delay != null || f.rating > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(
                            children: [
                              StatusTag(f),
                              const Spacer(),
                              PlaneStars(f.rating, size: 13),
                            ],
                          ),
                        ),
                      const SizedBox(height: 3),
                      TerminalStrip(f),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 9

  Widget _sky() {
    final f = flight;
    final hour = int.tryParse(f.depTime.split(':').first) ?? 12;
    final colors = f.cancelled
        ? const [Color(0xFF7D828C), Color(0xFFAEB3BC)]
        : hour >= 8 && hour < 17
        ? const [Color(0xFF1F6FD0), Color(0xFF5BA7E8)]
        : (hour >= 5 && hour < 8) || (hour >= 17 && hour < 20)
        ? const [Color(0xFF3A2E6E), Color(0xFFC0587A)]
        : const [Color(0xFF070B22), Color(0xFF26346B)];
    final rim = switch (f.cabin) {
      Cabin.first => const Color(0xFFFFD54F),
      Cabin.business => const Color(0xFFE1BEE7),
      _ => null,
    };
    return _tap(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x331C1F2A),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        foregroundDecoration: rim == null
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: rim, width: f.cabinBorderWidth),
              ),
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 11),
        child: Column(
          children: [
            Row(
              children: [
                AirlineLogo(f, height: 14, chip: true),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    f.longDate,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _code(
                    f.dep,
                    '${f.depTime} · ${f.depCity}',
                    size: 34,
                    color: Colors.white,
                    subColor: Colors.white,
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: _path(Colors.white, text: Colors.white),
                ),
                Expanded(
                  child: _code(
                    f.arr,
                    '${f.arrTime} · ${f.arrCity}',
                    end: true,
                    size: 34,
                    color: Colors.white,
                    subColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Text(
                  f.flightNo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    f.aircraft ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
                CabinBadge(f),
              ],
            ),
            const SizedBox(height: 6),
            TerminalStrip(
              f,
              color: Colors.white,
              muted: Colors.white70,
              fill: Colors.white.withValues(alpha: .16),
            ),
            if (f.cancelled || f.delay != null || f.rating > 0)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(
                  children: [
                    if (f.cancelled)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: StatusTag(f),
                      )
                    else
                      StatusTag(f, dark: true),
                    const Spacer(),
                    PlaneStars(f.rating, empty: Colors.white30),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 10

  Widget _logbook() {
    final f = flight;
    const brown = Color(0xFF2F2A20);
    const faded = Color(0xFF7A7058);
    final stamp = f.cancelled
        ? const Color(0xFFC62828)
        : const [
            Color(0xFF2F5D8C),
            Color(0xFFB4532A),
            Color(0xFF2E7D55),
            Color(0xFF6A4C93),
          ][f.arr.hashCode.abs() % 4];
    return _tap(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        decoration: BoxDecoration(
          color: f.isPremiumCabin ? f.cabinTint : null,
          borderRadius: BorderRadius.circular(f.isPremiumCabin ? 14 : 0),
          border:
              f.cabinBorder ??
              const Border(bottom: BorderSide(color: Color(0xFFC9BB97))),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.rotate(
                  angle: (f.log.id.hashCode.abs() % 7 - 3) * .045,
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: stamp, width: 2.5),
                    ),
                    padding: const EdgeInsets.all(5),
                    child: FittedBox(
                      child: Column(
                        children: [
                          Text(
                            tr(
                              f.cancelled
                                  ? 'CANCELED'
                                  : f.upcoming
                                  ? 'Planned'
                                  : 'ARRIVED',
                            ),
                            style: TextStyle(
                              color: stamp,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            f.arr,
                            style: TextStyle(
                              color: stamp,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              fontFamily: _serif,
                              fontFamilyFallback: _serifFallback,
                            ),
                          ),
                          Text(
                            f.date.toUpperCase(),
                            style: TextStyle(
                              color: stamp,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FitText(
                              '${f.dep} → ${f.arr}',
                              style: TextStyle(
                                fontFamily: _serif,
                                fontFamilyFallback: _serifFallback,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: brown,
                                decoration: f.cancelled
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          AirlineLogo(f, height: 11),
                        ],
                      ),
                      for (final (text, color) in [
                        ('${f.depCity} – ${f.arrCity}', brown),
                        (
                          '${f.flightNo}'
                              '${f.aircraft == null ? '' : ' · ${f.aircraft}'}',
                          faded,
                        ),
                        (
                          '${f.depTime} → ${f.arrTime}'
                              '${f.duration == null ? '' : ' · ${tr(f.duration!)}'}',
                          faded,
                        ),
                      ])
                        Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: color),
                        ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          CabinBadge(f),
                          if (f.cabin == Cabin.economy)
                            _label(f.cabinName, color: faded),
                          StatusTag(f),
                          PlaneStars(f.rating, size: 12),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TerminalStrip(f, color: brown, muted: faded),
          ],
        ),
      ),
    );
  }
}

/// Design 5: a trip and its connections on one timeline.
class ItineraryCard extends StatelessWidget {
  const ItineraryCard({
    super.key,
    required this.flights,
    required this.connections,
    required this.wrap,
    required this.onOpen,
  });

  final List<FlightView> flights;
  final List<ConnectionInfo> connections;

  /// Lets the list add its highlight key and delete button to a leg.
  final Widget Function(FlightView flight, Widget leg) wrap;
  final void Function(FlightView flight) onOpen;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final first = flights.first, last = flights.last;
    final allCancelled = flights.every((f) => f.cancelled);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 13, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x121C1F2A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      first.longDate,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _muted,
                      ),
                    ),
                    FitText(
                      '${first.depCity} → ${last.arrCity}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                        decoration: allCancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF0FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  allCancelled
                      ? tr('CANCELED')
                      : flights.length == 1
                      ? tr('Nonstop')
                      : tr('Stops: ${flights.length - 1}'),
                  style: const TextStyle(
                    color: Color(0xFF4338CA),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          for (var i = 0; i < flights.length; i++) ...[
            const SizedBox(height: 9),
            wrap(flights[i], _leg(flights[i])),
            if (i < connections.length && i < flights.length - 1)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: TransferLine(connections[i]),
              ),
          ],
        ],
      ),
    );
  }

  Widget _leg(FlightView f) {
    Widget end(String code, String city) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: code,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          TextSpan(text: '  $city'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13.5,
        color: _ink,
        decoration: f.cancelled ? TextDecoration.lineThrough : null,
      ),
    );
    Widget time(String t) => SizedBox(
      width: 44,
      child: FitText(
        t,
        alignment: Alignment.center,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: _ink,
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onOpen(f),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 8, 6),
        decoration: BoxDecoration(
          color: f.isPremiumCabin ? f.cabinTint : null,
          borderRadius: BorderRadius.circular(14),
          border: f.cabinBorder,
        ),
        child: Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      time(f.depTime),
                      Expanded(
                        child: Container(
                          width: 3,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: f.color,
                        ),
                      ),
                      time(f.arrTime),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        end(f.dep, f.depCity),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            AirlineLogo(f, height: 12),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                [
                                  f.flightNo,
                                  if (f.duration != null) tr(f.duration!),
                                  ?f.aircraft,
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: _muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            CabinBadge(f, showEconomy: true),
                            StatusTag(f),
                            PlaneStars(f.rating, size: 12),
                          ],
                        ),
                        const SizedBox(height: 5),
                        end(f.arr, f.arrCity),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            TerminalStrip(f, fill: const Color(0x0A1F2430)),
          ],
        ),
      ),
    );
  }
}

/// The wait between two connected flights.
class TransferLine extends StatelessWidget {
  const TransferLine(this.info, {super.key, this.dark = false});

  final ConnectionInfo info;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final color = dark ? const Color(0xFFFFB86B) : const Color(0xFFC26A00);
    final duration = info.duration?.trim() ?? '';
    Widget dash() => Expanded(
      child: Container(height: 2, color: color.withValues(alpha: .28)),
    );
    return Row(
      children: [
        dash(),
        const SizedBox(width: 8),
        Icon(Icons.connecting_airports, size: 17, color: color),
        const SizedBox(width: 5),
        Flexible(
          flex: 4,
          child: Text(
            '${tr(info.type.toUpperCase())}'
            '${duration.isEmpty ? '' : ' · ${tr(duration)}'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .6,
            ),
          ),
        ),
        const SizedBox(width: 8),
        dash(),
      ],
    );
  }
}

/// Dashed tear line with half-round notches.
class _Perforation extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dash = Paint()
      ..color = const Color(0xFFC9CDD9)
      ..strokeWidth = 2;
    for (var y = 12.0; y < size.height - 12; y += 9) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 5), dash);
    }
    final notch = Paint()..color = logBackground(FlightLogStyle.boardingPass);
    canvas.drawCircle(Offset.zero, 9, notch);
    canvas.drawCircle(Offset(0, size.height), 9, notch);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Decorative bars, different for every flight.
class _Barcode extends CustomPainter {
  _Barcode(this.seed, this.color);

  final String seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    var n = seed.hashCode.abs() % 99991 + 7;
    final paint = Paint()..color = color;
    var x = 0.0;
    while (x < size.width) {
      n = (n * 31 + 17) % 99991;
      final w = 1.0 + n % 3;
      if (x + w > size.width) break;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      x += w + 1.5 + (n ~/ 3) % 2;
    }
  }

  @override
  bool shouldRepaint(_Barcode old) => old.seed != seed;
}

/// An airliner's tail fin in the airline colour.
class _Tail extends CustomPainter {
  _Tail(this.color, this.code);

  final Color color;
  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: .08),
    );
    final top = h - 100 < 8 ? 8.0 : h - 100;
    final fin = Path()
      ..moveTo(w * .1, h - 18)
      ..lineTo(w * .48, top)
      ..lineTo(w * .82, top)
      ..lineTo(w * .8, h - 18)
      ..close();
    canvas.drawPath(fin, Paint()..color = color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-12, h - 20, w + 24, 30),
        const Radius.circular(15),
      ),
      Paint()..color = const Color(0xFFDDE0E8),
    );
    final text = TextPainter(
      text: TextSpan(
        text: code,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(w * .57 - text.width / 2, h - 46));
  }

  @override
  bool shouldRepaint(_Tail old) => old.color != color || old.code != code;
}
