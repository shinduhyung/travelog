// lib/widgets/flight_design/menu_designs.dart
//
// The looks of the Flights tab. Every design offers the same things: the route
// map with share, design and "add" buttons, Flight Hub with Flight Logs and
// Add Flight under it, Airports and Airlines.

import 'package:jidoapp/widgets/new_tag.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

import 'flight_design_prefs.dart';

/// The base colours of the map. Route colours stay the user's own.
class MapLook {
  const MapLook({required this.sea, required this.land, required this.border});

  final Color sea, land, border;
}

class FlightsMenuData {
  const FlightsMenuData({
    required this.flights,
    required this.kilometres,
    required this.hours,
    required this.airports,
    required this.airlines,
    required this.hubCode,
    required this.hubName,
    required this.topAirline,
    required this.topAirlineCode,
    required this.sharing,
    required this.onHub,
    required this.onLogs,
    required this.onAdd,
    required this.onAirports,
    required this.onAirlines,
    required this.onShare,
    required this.onOpenMap,
    required this.onDesign,
  });

  final int flights, kilometres, hours, airports, airlines;

  /// Null until the user registers a hub; Airports then asks for one.
  final String? hubCode;
  final String hubName, topAirline, topAirlineCode;
  final bool sharing;
  final VoidCallback onHub, onLogs, onAdd, onAirports, onAirlines;
  final VoidCallback onShare, onOpenMap, onDesign;

  bool get needsHub => hubCode == null;
}

const _ink = Color(0xFF1F2430);
const _purple = Color(0xFF673AB7);
const _deep = Color(0xFF5B2BC9);
const _airportBlue = Color(0xFF448AFF);
const _airlineGreen = Color(0xFF3DA35D);
const _hubGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF6A11CB), Color(0xFF2575FC)],
);

class FlightsMenuView extends StatelessWidget {
  const FlightsMenuView({
    super.key,
    required this.style,
    required this.data,
    required this.map,
    required this.globe,
    this.designKey,
    this.next,
  });

  /// The next flight, while there is one.
  final Widget? next;

  /// Marks the live design button for [DesignCoach]; previews leave it null.
  final GlobalKey? designKey;

  final FlightMenuStyle style;
  final FlightsMenuData data;
  final Widget Function(MapLook look, double height) map;
  final Widget Function(Color background, double size) globe;

  /// What fills the screen around and below the design.
  static Color backgroundOf(FlightMenuStyle style) => switch (style) {
    FlightMenuStyle.nightSheet || FlightMenuStyle.bigNumbers => Colors.white,
    FlightMenuStyle.globe => const Color(0xFF24357A),
    FlightMenuStyle.boarding => const Color(0xFF1F4FD1),
    FlightMenuStyle.terminal => const Color(0xFF07090F),
    FlightMenuStyle.atlas => const Color(0xFFEFE6CF),
    FlightMenuStyle.roundHub => const Color(0xFFF5F5F5),
    FlightMenuStyle.sky => const Color(0xFFE08A8E),
  };

  /// Light status bar icons over the dark tops.
  static bool isDark(FlightMenuStyle style) => switch (style) {
    FlightMenuStyle.nightSheet ||
    FlightMenuStyle.globe ||
    FlightMenuStyle.boarding ||
    FlightMenuStyle.terminal ||
    FlightMenuStyle.sky => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final top = MediaQuery.paddingOf(context).top;
    return switch (style) {
      FlightMenuStyle.nightSheet => _nightSheet(top),
      FlightMenuStyle.globe => _globePage(top),
      FlightMenuStyle.bigNumbers => _bigNumbers(top),
      FlightMenuStyle.boarding => _boarding(top),
      FlightMenuStyle.terminal => _terminal(top),
      FlightMenuStyle.atlas => _atlas(top),
      FlightMenuStyle.roundHub => _roundHub(top),
      FlightMenuStyle.sky => _sky(top),
    };
  }

  // ------------------------------------------------------------ shared parts

  void _openHub() {
    NewTags.open('flight_hub');
    data.onHub();
  }

  Widget _newHub(Widget child) =>
      NewTagged(id: 'flight_hub', top: -6, right: -4, child: child);

  void _openLogs() {
    NewTags.open('flight_logs_2027');
    data.onLogs();
  }

  Widget _tagIf(bool isNew, Widget child) => isNew
      ? NewTagged(id: 'flight_logs_2027', top: -6, right: -10, child: child)
      : child;

  Widget _circle({
    required Key key,
    required Widget child,
    required Color color,
    required VoidCallback onTap,
    required String label,
  }) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: child,
      ),
    ),
  );

  Widget _shareIcon(Color color) => data.sharing
      ? SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        )
      : Icon(Icons.share, color: color, size: 21);

  /// Share, design and add, in that order, as on the Countries tab.
  Widget _buttons({bool dark = false}) {
    final back = dark ? const Color(0x33FFFFFF) : Colors.white;
    final front = dark ? Colors.white : _purple;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _circle(
          key: const ValueKey('menu-share'),
          label: tr('Share'),
          color: back,
          onTap: data.onShare,
          child: _shareIcon(front),
        ),
        const SizedBox(width: 10),
        KeyedSubtree(
          key: designKey,
          child: NewTagged(
            id: 'flights_menu_design',
            child: _circle(
              key: const ValueKey('flights-menu-design'),
              label: tr('Design'),
              color: back,
              onTap: () {
                NewTags.open('flights_menu_design');
                data.onDesign();
              },
              child: Icon(Icons.palette_outlined, color: front, size: 22),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _circle(
          key: const ValueKey('menu-map'),
          label: tr('Add Flight Log'),
          color: _purple,
          onTap: data.onOpenMap,
          child: const Icon(Icons.add, color: Colors.white, size: 22),
        ),
      ],
    );
  }

  Widget _tools(double top, {bool dark = false}) => Positioned(
    right: 16,
    top: top + 10,
    child: _buttons(dark: dark),
  );

  Widget _mapHeader(
    double top,
    MapLook look,
    double height, {
    bool dark = false,
  }) => SizedBox(
    height: height + top,
    child: Stack(
      children: [
        Positioned.fill(child: map(look, height + top)),
        _tools(top, dark: dark),
      ],
    ),
  );

  Widget _text(
    String text,
    double size, {
    Color color = _ink,
    FontWeight weight = FontWeight.w800,
    String? font,
    double? spacing,
  }) => FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(
    text,
    maxLines: 1,
    style: TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      letterSpacing: spacing,
      fontFamily: font,
      fontFamilyFallback: font == null ? null : const ['serif'],
    ),
  ));

  /// A number that shrinks rather than overflows.
  Widget _number(String text, double size, Color color, {String? font}) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        child: _text(
          text,
          size,
          color: color,
          weight: FontWeight.w900,
          font: font,
        ),
      );

  Widget _badge({Color? color, Color icon = Colors.white}) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      gradient: color == null ? _hubGradient : null,
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(Icons.flight_takeoff, color: icon, size: 22),
  );

  /// Flight Hub itself: the whole line opens it.
  Widget _hubLine({
    Widget? leading,
    Color color = _ink,
    String? title,
    Color? countColor,
    String? font,
  }) => GestureDetector(
    key: const ValueKey('menu-hub'),
    behavior: HitTestBehavior.opaque,
    onTap: _openHub,
    child: Row(
      children: [
        if (leading != null) ...[leading, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: _text(title ?? tr('Flight Hub'), 17, color: color, font: font)),
                  const SizedBox(width: 6),
                  const NewTag('flight_hub'),
                ],
              ),
              _text(
                tr('Logs, Maps & Stats'),
                12,
                color: color.withValues(alpha: .65),
                weight: FontWeight.w500,
                font: font,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 90),
          child: _number(
            '${data.flights}',
            28,
            countColor ?? color,
            font: font,
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: color.withValues(alpha: .5)),
      ],
    ),
  );

  Widget _action({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color background,
    required Color foreground,
    Color? border,
    double radius = 14,
    String? font,
  }) => Material(
    color: background,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border == null
          ? BorderSide.none
          : BorderSide(color: border, width: 1.5),
    ),
    child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(radius),
      onTap: onTap,
      child: SizedBox(
        height: 46,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: foreground, size: 19),
              const SizedBox(width: 7),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _text(label, 13.5, color: foreground, font: font),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// Flight Logs and Add Flight, side by side under Flight Hub.
  Widget _subMenu({
    required Color background,
    required Color foreground,
    Color? border,
    Color? addBackground,
    Color? addForeground,
    Color? addBorder,
    double radius = 14,
    String? font,
  }) => Row(
    children: [
      Expanded(
        child: NewTagged(
          id: 'flight_logs_2027',
          top: -7,
          right: -4,
          child: _action(
            key: const ValueKey('hub-flight-logs'),
            icon: Icons.airplane_ticket_outlined,
            label: tr('Flight Logs'),
            onTap: _openLogs,
            background: background,
            foreground: foreground,
            border: border,
            radius: radius,
            font: font,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _action(
          key: const ValueKey('hub-add-flight'),
          icon: Icons.add_circle_outline,
          label: tr('Add Flight'),
          onTap: data.onAdd,
          background: addBackground ?? background,
          foreground: addForeground ?? foreground,
          border: addBorder ?? border,
          radius: radius,
          font: font,
        ),
      ),
    ],
  );

  String get _airportsTitle =>
      data.needsHub ? tr('SET UP HUB') : tr('Airports');
  String get _airportsSub => data.needsHub
      ? tr('Tap to set your Hub')
      : '${tr('My Hub')} · ${data.hubName}';
  String get _airlinesSub => '${tr('Top Flown')} · ${data.topAirline}';

  IconData _listIcon(bool airport) => !airport
      ? Icons.airlines
      : data.needsHub
      ? Icons.add_location_alt
      : Icons.flight_land;

  /// One line of a list: Airports or Airlines.
  Widget _listRow(
    bool airport, {
    Color color = _ink,
    Color? iconColor,
    Color? countColor,
    String? font,
    Color? divider,
    bool upper = false,
  }) {
    final prompt = airport && data.needsHub;
    final tint = prompt
        ? Colors.deepOrange
        : iconColor ?? (airport ? _airportBlue : _airlineGreen);
    final title = airport ? _airportsTitle : tr('Airlines');
    return GestureDetector(
      key: ValueKey(airport ? 'menu-airports' : 'menu-airlines'),
      behavior: HitTestBehavior.opaque,
      onTap: airport ? data.onAirports : data.onAirlines,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        decoration: divider == null
            ? null
            : BoxDecoration(
                border: Border(bottom: BorderSide(color: divider)),
              ),
        child: Row(
          children: [
            Icon(_listIcon(airport), color: tint, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _text(
                    upper ? title.toUpperCase() : title,
                    15.5,
                    color: prompt ? tint : color,
                    font: font,
                    spacing: upper ? 1.5 : null,
                  ),
                  _text(
                    airport ? _airportsSub : _airlinesSub,
                    12,
                    color: color.withValues(alpha: .62),
                    weight: FontWeight.w500,
                    font: font,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _text(
              '${airport ? data.airports : data.airlines}',
              22,
              color: countColor ?? color,
              font: font,
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: color.withValues(alpha: .35),
            ),
          ],
        ),
      ),
    );
  }

  /// Half-width card for Airports or Airlines.
  Widget _tile(bool airport) {
    final tint = !airport
        ? _airlineGreen
        : data.needsHub
        ? Colors.deepOrange
        : _airportBlue;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: const Color(0x33000000),
      child: InkWell(
        key: ValueKey(airport ? 'menu-airports' : 'menu-airlines'),
        borderRadius: BorderRadius.circular(20),
        onTap: airport ? data.onAirports : data.onAirlines,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_listIcon(airport), color: tint, size: 24),
                  const Spacer(),
                  _text(
                    '${airport ? data.airports : data.airlines}',
                    26,
                    color: tint,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _text(airport ? _airportsTitle : tr('Airlines'), 15),
              _text(
                !airport
                    ? data.topAirline
                    : data.needsHub
                    ? tr('Tap to set your Hub')
                    : data.hubName,
                12,
                color: const Color(0xFF80848F),
                weight: FontWeight.w500,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tiles() => Row(
    children: [
      Expanded(child: _tile(true)),
      const SizedBox(width: 12),
      Expanded(child: _tile(false)),
    ],
  );

  Widget _card({
    required Widget child,
    Color color = Colors.white,
    Color? border,
    double radius = 22,
    EdgeInsets padding = const EdgeInsets.all(14),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: border == null ? null : Border.all(color: border),
    ),
    child: child,
  );

  /// [body] below [header], with the ticket of the next flight reaching [by]
  /// up over the header. [back] paints behind the body, from the header down.
  Widget _under({
    required Widget header,
    required double height,
    required double by,
    required Widget body,
    Widget? back,
    double side = 18,
  }) {
    final ticket = next;
    if (ticket == null) by = 0;
    return Stack(
      children: [
        SizedBox(width: double.infinity, child: header),
        Padding(
          padding: EdgeInsets.only(top: height - by),
          child: Stack(
            children: [
              if (back != null) Positioned.fill(top: by, child: back),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ticket != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(side, 0, side, 12),
                      child: ticket,
                    ),
                  body,
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ night sheet

  Widget _nightSheet(double top) {
    const night = Color(0xFF0E1326);
    return _under(
      header: _mapHeader(
        top,
        const MapLook(
          sea: night,
          land: Color(0xFF222B45),
          border: Color(0xFF36426A),
        ),
        330,
        dark: true,
      ),
      height: top + 330,
      by: 80,
      back: const ColoredBox(
        color: night,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
        ),
      ),
      body: Padding(
        padding: EdgeInsets.fromLTRB(20, next == null ? 10 : 2, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (next == null) ...[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDDDDD),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _hubLine(leading: _badge()),
            const SizedBox(height: 12),
            _subMenu(
              background: _purple,
              foreground: Colors.white,
              addBackground: Colors.white,
              addForeground: _deep,
              addBorder: _purple,
            ),
            const SizedBox(height: 6),
            _listRow(true, divider: const Color(0xFFEEEEEE)),
            _listRow(false, divider: const Color(0xFFEEEEEE)),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ globe

  Widget _globePage(double top) {
    const space = Color(0xFF0B1640);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [space, Color(0xFF24357A)],
          stops: [.55, 1],
        ),
      ),
      child: _under(
        header: SizedBox(
          height: top + 390,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: top + 56,
                child: globe(space, 326),
              ),
              _tools(top, dark: true),
            ],
          ),
        ),
        height: top + 390,
        by: 80,
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              _card(
                child: Column(
                  children: [
                    _hubLine(leading: _badge()),
                    const SizedBox(height: 12),
                    _subMenu(
                      background: Colors.white,
                      foreground: _deep,
                      border: _purple,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _tiles(),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ big numbers

  Widget _bigNumbers(double top) {
    Widget round(
      Key key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool main = false,
      bool isNew = false,
      String? newId,
    }) => Expanded(
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            (newId == null ? (Widget w) => _tagIf(isNew, w) : _newHub)(
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: main ? _hubGradient : null,
                  color: main ? null : const Color(0xFFF0ECFD),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(icon, color: main ? Colors.white : _deep, size: 26),
              ),
            ),
            const SizedBox(height: 7),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(fit: BoxFit.scaleDown, child: _text(label, 12)),
            ),
          ],
        ),
      ),
    );
    final detail = [
      '${data.kilometres} km',
      if (data.hours > 0) '${data.hours} h',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: top + 10),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _text(
                      tr('Flights').toUpperCase(),
                      11,
                      color: const Color(0xFF8B86A8),
                      spacing: 2,
                    ),
                  ),
                  _buttons(),
                ],
              ),
              Text(
                '${data.flights}',
                style: const TextStyle(
                  fontSize: 68,
                  height: 1.05,
                  letterSpacing: -3,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
              _text(
                detail,
                13,
                color: const Color(0xFF666A75),
                weight: FontWeight.w500,
              ),
            ],
          ),
        ),
        if (next case final ticket?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: ticket,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              round(
                const ValueKey('menu-hub'),
                Icons.flight_takeoff,
                tr('Flight Hub'),
                _openHub,
                main: true,
                newId: 'flight_hub',
              ),
              round(
                const ValueKey('hub-flight-logs'),
                Icons.airplane_ticket_outlined,
                tr('Flight Logs'),
                _openLogs,
                isNew: true,
              ),
              round(
                const ValueKey('hub-add-flight'),
                Icons.add_circle_outline,
                tr('Add Flight'),
                data.onAdd,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 200,
          child: map(
            const MapLook(
              sea: Color(0xFFEDEBFA),
              land: Colors.white,
              border: Color(0xFFD6D1F0),
            ),
            200,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
          child: Column(
            children: [
              _listRow(true, divider: const Color(0xFFEEEEEE)),
              _listRow(false, divider: const Color(0xFFEEEEEE)),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ boarding

  Widget _boarding(double top) {
    const blue = Color(0xFF1F4FD1);
    Widget figure(String label, String value, {bool end = false}) => Expanded(
      child: Column(
        crossAxisAlignment: end
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          _text(
            label.toUpperCase(),
            10,
            color: const Color(0xFF888888),
            spacing: 1.5,
          ),
          _number(value, 36, _ink),
        ],
      ),
    );
    Widget stub(
      Key key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool isNew = false,
    }) => Expanded(
      child: InkWell(
        key: key,
        onTap: onTap,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: _deep, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _text(label, 14, color: _deep),
                ),
              ),
              if (isNew) ...const [SizedBox(width: 6), NewTag('flight_logs_2027')],
            ],
          ),
        ),
      ),
    );
    Widget tag(bool airport) {
      final tint = !airport
          ? _airlineGreen
          : data.needsHub
          ? Colors.deepOrange
          : _airportBlue;
      return Expanded(
        child: GestureDetector(
          key: ValueKey(airport ? 'menu-airports' : 'menu-airlines'),
          behavior: HitTestBehavior.opaque,
          onTap: airport ? data.onAirports : data.onAirlines,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(left: BorderSide(color: tint, width: 8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _text(
                    (airport ? _airportsTitle : tr('Airlines')).toUpperCase(),
                    10,
                    color: tint,
                    spacing: 1.2,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _number(
                            airport
                                ? flagIata(data.hubCode, '+')
                                : data.topAirlineCode,
                            28,
                            _ink,
                          ),
                        ),
                      ),
                      _text('${airport ? data.airports : data.airlines} ›', 17),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget notch() => Container(
      width: 20,
      height: 20,
      decoration: const BoxDecoration(color: blue, shape: BoxShape.circle),
    );
    return _under(
      header: _mapHeader(
        top,
        const MapLook(
          sea: blue,
          land: Color(0xFF3E6BE0),
          border: Color(0xFF6F92EE),
        ),
        300,
      ),
      height: top + 300,
      by: 84,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(
          children: [
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(22),
              child: Column(
                children: [
                  InkWell(
                    key: const ValueKey('menu-hub'),
                    onTap: _openHub,
                    child: Column(
                      children: [
                        Container(
                          color: _deep,
                          padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: _text(
                                  tr('Flight Hub').toUpperCase(),
                                  13,
                                  color: Colors.white,
                                  spacing: 2,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
                          child: Row(
                            children: [
                              figure(tr('Flights'), '${data.flights}'),
                              const RotatedBox(
                                quarterTurns: 1,
                                child: Icon(
                                  Icons.flight_rounded,
                                  color: _deep,
                                  size: 38,
                                ),
                              ),
                              figure('km', '${data.kilometres}', end: true),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: _Dashes(),
                      ),
                      Positioned(left: -10, child: notch()),
                      Positioned(right: -10, child: notch()),
                    ],
                  ),
                  Row(
                    children: [
                      stub(
                        const ValueKey('hub-flight-logs'),
                        Icons.airplane_ticket_outlined,
                        tr('Flight Logs'),
                        _openLogs,
                        isNew: true,
                      ),
                      stub(
                        const ValueKey('hub-add-flight'),
                        Icons.add_circle_outline,
                        tr('Add Flight'),
                        data.onAdd,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [tag(true), const SizedBox(width: 12), tag(false)]),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ terminal

  Widget _terminal(double top) {
    const cyan = Color(0xFF00E5FF);
    const pink = Color(0xFFFF4D9D);
    const amber = Color(0xFFFFC857);
    return _under(
      header: _mapHeader(
        top,
        const MapLook(
          sea: Color(0xFF07090F),
          land: Color(0xFF121826),
          border: Color(0xFF22304A),
        ),
        300,
        dark: true,
      ),
      height: top + 300,
      by: 78,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(
          children: [
            _card(
              color: const Color(0xFF121826),
              border: const Color(0xFF2A3A5C),
              radius: 20,
              child: Column(
                children: [
                  _hubLine(
                    leading: _badge(color: amber, icon: Colors.black),
                    color: Colors.white,
                    title: tr('Flight Hub').toUpperCase(),
                    countColor: amber,
                  ),
                  const SizedBox(height: 12),
                  _subMenu(
                    background: Colors.transparent,
                    foreground: cyan,
                    border: cyan,
                    addForeground: pink,
                    addBorder: pink,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            for (final airport in [true, false])
              _listRow(
                airport,
                color: Colors.white,
                iconColor: cyan,
                countColor: amber,
                divider: const Color(0xFF1E2940),
                upper: true,
              ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ atlas

  Widget _atlas(double top) {
    const brass = Color(0xFF8A7548);
    const navy = Color(0xFF1F3A5F);
    const gold = Color(0xFFE8C879);
    const serif = 'Georgia';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: top),
        Container(
          height: 280,
          margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(border: Border.all(color: brass, width: 2)),
          child: Container(
            decoration: BoxDecoration(border: Border.all(color: brass)),
            child: Stack(
              children: [
                Positioned.fill(
                  child: map(
                    const MapLook(
                      sea: Color(0xFFD9CDAE),
                      land: Color(0xFFF3EAD3),
                      border: Color(0xFFA8956B),
                    ),
                    270,
                  ),
                ),
                _tools(0),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (next case final ticket?)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: ticket,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: navy,
                  border: Border.all(color: gold, width: 2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    border: Border.all(color: gold),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    children: [
                      _hubLine(color: const Color(0xFFF5E9C9), font: serif),
                      const SizedBox(height: 10),
                      _subMenu(
                        background: gold,
                        foreground: navy,
                        radius: 4,
                        font: serif,
                      ),
                    ],
                  ),
                ),
              ),
              for (final airport in [true, false])
                _listRow(
                  airport,
                  color: const Color(0xFF2F281C),
                  iconColor: const Color(0xFF2F281C),
                  divider: const Color(0xFFBBA675),
                  font: serif,
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ round hub

  Widget _roundHub(double top) {
    Widget orb(Key key, IconData icon, String label, VoidCallback onTap) =>
        Material(
          color: Colors.white,
          shape: const CircleBorder(),
          elevation: 4,
          shadowColor: const Color(0x44000000),
          child: InkWell(
            key: key,
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 88,
              height: 88,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: _deep, size: 28),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _text(label, 12, color: _deep),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    final hub = GestureDetector(
      key: const ValueKey('menu-hub'),
      onTap: _openHub,
      child: Container(
        width: 136,
        height: 136,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          gradient: _hubGradient,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x554B32B8),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.flight_takeoff, color: Colors.white, size: 28),
            _number('${data.flights}', 30, Colors.white),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: _text(tr('Flight Hub'), 13, color: Colors.white),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: top + 450,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: top + 370,
                child: map(
                  const MapLook(
                    sea: Color(0xFFEAF2FF),
                    land: Colors.white,
                    border: Color(0xFFCBD8EE),
                  ),
                  top + 370,
                ),
              ),
              _tools(top),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 110,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFF5F5F5),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.elliptical(260, 60),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 6,
                // The three circles shrink together on narrow phones.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    width: 340,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        NewTagged(
                          id: 'flight_logs_2027',
                          top: -4,
                          right: 2,
                          child: orb(
                            const ValueKey('hub-flight-logs'),
                            Icons.airplane_ticket_outlined,
                            tr('Flight Logs'),
                            _openLogs,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 26),
                          child: _newHub(hub),
                        ),
                        orb(
                          const ValueKey('hub-add-flight'),
                          Icons.add_circle_outline,
                          tr('Add Flight'),
                          data.onAdd,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (next case final ticket?)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
            child: ticket,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: _tiles(),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ sky

  Widget _sky(double top) {
    const dusk = Color(0xFF2B2F77);
    Widget glass(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _card(
        color: const Color(0x26FFFFFF),
        border: const Color(0x55FFFFFF),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: child,
      ),
    );
    return _under(
      header: _mapHeader(
        top,
        const MapLook(
          sea: dusk,
          land: Color(0xFF555999),
          border: Color(0xFF8A8DBE),
        ),
        300,
        dark: true,
      ),
      height: top + 300,
      by: 76,
      back: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [dusk, Color(0xFF8B5FBF), Color(0xFFE08A8E)],
            stops: [0, .35, 1],
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        child: Column(
          children: [
            glass(
              Column(
                children: [
                  const SizedBox(height: 4),
                  _hubLine(color: Colors.white),
                  const SizedBox(height: 10),
                  _subMenu(background: Colors.white, foreground: _deep),
                  const SizedBox(height: 4),
                ],
              ),
            ),
            for (final airport in [true, false])
              glass(
                _listRow(airport, color: Colors.white, iconColor: Colors.white),
              ),
          ],
        ),
      ),
    );
  }
}

/// The tear line of the boarding pass.
class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < box.maxWidth ~/ 10; i++)
          const SizedBox(
            width: 5,
            height: 2,
            child: ColoredBox(color: Color(0xFFCCCCCC)),
          ),
      ],
    ),
  );
}
