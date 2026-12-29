// The flight passport: a book in a cover of the owner's choice, opening on
// seven pages to turn, restyle and share.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_covers.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_shelf.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/passport_style.dart';
import 'package:jidoapp/flight_plus/year_story.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jidoapp/trips/trip_style.dart' show TripHeading;

/// The figures for one period, with the year before when there is one.
CardData cardDataOf(
  BuildContext context, {
  required int? year,
  required DateTime now,
  String holder = '',
}) {
  final logs = context.read<AirlineProvider>().allFlightLogs;
  final provider = context.read<AirportProvider>();
  final airports = {for (final a in provider.allAirports) a.iataCode: a};
  PassportStats of(int? y) =>
      PassportStats.of(logs, airports, year: y, now: now);
  final stats = of(year);
  final before = year == null ? null : of(year - 1);
  final hub = airports[provider.currentHubIata];
  return passportData(
    context,
    stats,
    home: hub,
    homeCountry: hub?.country ?? _nationalityIso2(context),
    previous: before == null || before.isEmpty ? null : before,
    holder: holder,
  );
}

/// [stats] with the maps and names its pages are drawn from. Without a [home]
/// the maps are centred on the airport used most.
CardData passportData(
  BuildContext context,
  PassportStats stats, {
  Airport? home,
  String? homeCountry,
  PassportStats? previous,
  String holder = '',
}) {
  if (home == null) {
    final most = stats.airports.firstOrNull?.name;
    for (final f in stats.items) {
      if (f.from?.iataCode == most) home = f.from;
      if (f.to?.iataCode == most) home = f.to;
      if (home != null) break;
    }
  }
  return CardData(
    stats: stats,
    previous: previous,
    world: worldPathOf(context),
    holder: holder,
    home: home,
    homeCountry: homeCountry ?? home?.country,
    map: HomeMap.of(context, home),
    names: _countryNames(context),
  );
}

final _namesOf = Expando<Map<String, String>>();

const _extraCountryNames = <String, String>{
  'KS': 'Kosovo',
  'XK': 'Kosovo',
  'RE': 'Réunion',
  'GP': 'Guadeloupe',
  'MQ': 'Martinique',
  'GF': 'French Guiana',
  'YT': 'Mayotte',
  'BQ': 'Caribbean Netherlands',
  'CC': 'Cocos Islands',
  'CX': 'Christmas Island',
  'UM': 'U.S. Outlying Islands',
  'SJ': 'Svalbard and Jan Mayen',
};

List<Country> _rawCountries(BuildContext context) {
  try {
    final provider = context.read<CountryProvider>();
    try {
      return provider.rawCountries;
    } on NoSuchMethodError {
      return provider.allCountries;
    }
  } on ProviderNotFoundException {
    return const [];
  }
}

String? _nationalityIso2(BuildContext context) {
  final passport = context.read<PassportProvider?>();
  if (passport == null) return null;
  final iso3 = PassportProvider.issuerOf(passport.selectedPassportIso.toUpperCase());
  for (final c in _rawCountries(context)) {
    if (c.isoA3.toUpperCase() == iso3 && c.isoA2.length == 2) {
      return c.isoA2.toUpperCase();
    }
  }
  return null;
}

/// Names by two-letter code. Small territories share the code of their
/// country, so the one with the longest outline gives the name.
Map<String, String> _countryNames(BuildContext context) {
  final all = _rawCountries(context);
  if (all.isEmpty) return _extraCountryNames;
  return _namesOf[all] ??= () {
    final size = <String, int>{};
    final names = <String, String>{..._extraCountryNames};
    for (final c in all) {
      final n = c.polygonsData.fold(0, (sum, p) => sum + p.first.length);
      if (n <= (size[c.isoA2] ?? 0)) continue;
      size[c.isoA2] = n;
      names[c.isoA2] = c.name;
    }
    if (names['XK'] case final kosovo?) names['KS'] = kosovo;
    return names;
  }();
}

class PassportScreen extends StatefulWidget {
  const PassportScreen({super.key, this.now, this.showCover = true, this.year, this.embedded = false});
  final DateTime? now;
  final bool showCover;
  final int? year;

  /// Shown as a tab of another screen: nothing to close, and the book stays
  /// open while other tabs are read.
  final bool embedded;

  @override
  State<PassportScreen> createState() => _PassportScreenState();
}

class _PassportScreenState extends State<PassportScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.embedded;

  static const _nameKey = 'flight_passport_name';

  late final _cover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
    value: widget.showCover ? 0 : 1,
  );
  final _pages = PageController();
  final _keys = [for (final _ in PassportCardKind.values) GlobalKey()];
  late int? _year = widget.year;
  int _page = 0;
  String _name = '';
  bool _busy = false;

  /// Counting and projecting take a while, so each period is kept until the
  /// log changes.
  final _data = <int?, CardData>{};

  DateTime get _now => widget.now ?? DateTime.now();

  CardData _of(int? year) => _data[year] ??= cardDataOf(context, year: year, now: _now, holder: _name);

  void _reloadName() {
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      final saved = prefs.getString(_nameKey) ?? '';
      if (saved == _name) return;
      setState(() {
        _name = saved;
        _data.clear();
      });
    });
  }

  @override
  void initState() {
    super.initState();
    unawaited(PassportStyle.load());
    _reloadName();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Listened to here, so this runs again when a flight changes.
    context.watch<AirlineProvider>();
    context.watch<AirportProvider>();
    // The maps are empty until the countries are read.
    context.watch<CountryProvider?>();
    context.watch<PassportProvider?>();
    _reloadName();
    _data.clear();
  }

  @override
  void dispose() {
    _cover.dispose();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _editName() async {
    final field = TextEditingController(text: _name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Name on passport')),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 20,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, field.text),
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    if (name == null || !mounted) return;
    setState(() {
      _name = name.trim();
      _data.clear();
    });
    (await SharedPreferences.getInstance()).setString(_nameKey, _name);
  }

  Future<void> _share() async {
    const kinds = PassportCardKind.values;
    final choice = await askShare(context, pages: kinds.length + 1, one: tr('This page'), frames: true);
    if (choice == null || !mounted) return;
    // Buttons on the page are left out of the picture.
    setState(() => _busy = true);
    final name = 'travelog_passport_${_year ?? 'all'}';
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (choice == ShareAs.all || choice == ShareAs.pdf) {
        final style = PassportStyle.current.value, data = _of(_year);
        await sharePages(
          context,
          [
            PassportCover(cover: style.cover, data: _of(null)),
            for (final kind in kinds) PassportCard(kind: kind, data: data, style: style),
          ],
          name: name,
          pdf: choice == ShareAs.pdf,
        );
        return;
      }
      await shareSnapshot(
        context,
        _keys[_page],
        frame: switch (choice) {
          ShareAs.story => const Size(1080, 1920),
          ShareAs.square => const Size(1080, 1080),
          _ => null,
        },
        name: '${name}_${kinds[_page].name}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sheet(Widget child) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: const Color(0x5215102E),
    showDragHandle: true,
    builder: (_) => child,
  );

  void _pickCover() => Navigator.push(
    context,
    MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => CoverPicker(data: _of(null))),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Localizations.maybeLocaleOf(context);
    final years = _of(null).stats.years;
    if (_year != null && !years.contains(_year)) {
      _year = null;
    }
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: ValueListenableBuilder(
        valueListenable: PassportStyle.current,
        builder: (context, style, _) => AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          color: Pp.desk,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: AnimatedBuilder(
                animation: _cover,
                builder: (context, _) => Stack(
                  children: [
                    if (_cover.value > .72)
                      Opacity(
                        opacity: ((_cover.value - .72) / .28).clamp(0, 1).toDouble(),
                        child: IgnorePointer(
                          ignoring: _cover.value < 1,
                          child: _inside(context, style, years),
                        ),
                      ),
                    if (_cover.value < 1) _book(context, style),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _book(BuildContext context, PassportStyle style) {
    final t = Curves.easeInOutCubic.transform(math.min(1, _cover.value / .85));
    final closed = _cover.value == 0;
    return Opacity(
      opacity: (1 - (_cover.value - .8).clamp(0, .2) / .2).toDouble(),
      child: SafeArea(
        child: Column(
          children: [
            if (!widget.embedded)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Visibility.maintain(visible: closed, child: const CloseButton(color: Pp.ink)),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(36, 12, 36, 28),
                child: FittedBox(
                  child: GestureDetector(
                    key: const ValueKey('passport-cover'),
                    onTap: () {
                      if (!closed) return;
                      HapticFeedback.mediumImpact();
                      _cover.forward();
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // The first page waits under the cover.
                        if (!closed) PassportCard(kind: PassportCardKind.passport, data: _of(_year), style: style),
                        if (t < .5)
                          Transform(
                            alignment: Alignment.centerLeft,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, .0011)
                              ..rotateY(t * math.pi),
                            child: PassportCover(cover: style.cover, data: _of(null), shadow: true),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Visibility.maintain(
              visible: closed,
              child: Column(
                children: [
                  Text(tr('Tap to open'), style: ppText(15, color: Pp.muted)),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('passport-change-cover'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Pp.violet,
                      minimumSize: const Size(160, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    onPressed: _pickCover,
                    child: Text(tr('Change cover'), style: ppText(15.5, bold: true, color: Pp.violet)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
          ],
        ),
      ),
    );
  }

  Widget _inside(BuildContext context, PassportStyle style, List<int> years) {
    final data = _of(_year);
    final kind = PassportCardKind.values[_page];
    const ink = Pp.ink;
    return SafeArea(
      child: Column(
        children: [
          Row(
            children: [
              if (widget.embedded) const SizedBox(width: 24) else const BackButton(color: ink),
              Expanded(child: Fit(tr('Passport'), ppText(21, bold: true, color: ink))),
              IconButton(
                key: const ValueKey('passport-name'),
                tooltip: tr('Name on passport'),
                onPressed: _editName,
                icon: Icon(Icons.badge_outlined, color: ink),
              ),
              IconButton(
                key: const ValueKey('passport-share'),
                tooltip: tr('Share'),
                onPressed: _busy || data.stats.isEmpty ? null : _share,
                icon: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: ink),
                      )
                    : Icon(Icons.ios_share_rounded, color: ink.withValues(alpha: data.stats.isEmpty ? .3 : 1)),
              ),
              const SizedBox(width: 6),
            ],
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
              children: [
                for (final y in <int?>[null, ...years])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PpChip(
                      key: ValueKey('passport-year-${y ?? 'all'}'),
                      label: y == null ? tr('All-time') : '$y',
                      selected: y == _year,
                      onTap: () => setState(() => _year = y),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _openBook(data, style)),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
            child: Row(
              children: [
                _tool('passport-design', tr('Design'), Icons.palette_outlined, () => _sheet(DesignSheet(data: _of(null), pickCover: _pickCover))),
                const SizedBox(width: 8),
                if (kind.shelf case final shelf?) ...[
                  _tool('passport-shelf', tr(shelf.label), Icons.tune_rounded, () => _sheet(ShelfSheet(shelf: shelf, data: data))),
                  const SizedBox(width: 8),
                ],
                _tool(
                  'passport-add',
                  tr('Add flight'),
                  Icons.add_rounded,
                  () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AddFlightLogScreen())),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 14),
            child: _storyButton(years),
          ),
        ],
      ),
    );
  }

  Widget _tool(String key, String label, IconData icon, VoidCallback onTap) => Expanded(
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey(key),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, size: 19, color: Pp.ink),
                const SizedBox(width: 6),
                Text(label, style: ppText(15, bold: true, color: Pp.ink)),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// The page being read, the edges of the ones below it and the index tabs.
  Widget _openBook(CardData data, PassportStyle style) => LayoutBuilder(
    builder: (context, box) {
      const tab = 28.0;
      final width = math.max(40.0, math.min(box.maxWidth - 48 - tab, (box.maxHeight - 36) * pageSize.width / pageSize.height));
      final height = width * pageSize.height / pageSize.width;
      final left = (box.maxWidth - width - tab) / 2, top = (box.maxHeight - height) / 2;
      final k = width / pageSize.width;
      const kinds = PassportCardKind.values;
      final slot = (height - 24) / kinds.length;
      return Stack(
        children: [
          for (final (i, kind) in kinds.indexed)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              left: left + width - 12 + (i == _page ? 6 : 0),
              top: top + 12 + i * slot,
              width: tab + 12,
              height: slot,
              child: Semantics(
                button: true,
                selected: i == _page,
                label: tr(kind.label),
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('passport-tab-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => (i - _page).abs() == 1
                      ? _pages.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic)
                      : _pages.jumpToPage(i),
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: const EdgeInsets.only(left: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Pp.tabs[i],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: MediaQuery.withNoTextScaling(
                      child: Text(two(i + 1), style: ppText(14, bold: true, narrow: true, color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ),
          for (var i = 3; i > 0; i--)
            Positioned(
              left: left + i * 1.2,
              top: top + 2 + i * 2.2,
              width: width,
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: pageShape * k,
                  border: Border.all(color: Pp.line, width: .8),
                  boxShadow: i == 3 ? const [BoxShadow(color: Color(0x471B1440), blurRadius: 26, offset: Offset(0, 12))] : null,
                ),
              ),
            ),
          Positioned(
            left: 0,
            top: top,
            width: left + width + 2,
            height: height,
            child: PageView.builder(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              itemCount: kinds.length,
              itemBuilder: (context, i) => Padding(
                padding: EdgeInsets.only(left: left, right: 2),
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: RepaintBoundary(
                    key: _keys[i],
                    child: PassportCard(
                      kind: kinds[i],
                      data: data,
                      style: style,
                      onAll: _busy
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(builder: (_) => ShelfScreen(shelf: kinds[i].shelf!, data: data)),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _storyButton(List<int> years) {
    final year = _year ?? years.firstOrNull;
    if (year == null) {
      return Text(
        tr('Log a flight to fill your passport.'),
        textAlign: TextAlign.center,
        style: ppText(15, color: Pp.muted),
      );
    }
    return FilledButton(
      key: const ValueKey('passport-story'),
      style: ppButton,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => YearStoryScreen(year: year, now: widget.now, holder: _name),
        ),
      ),
      child: Fit(tr('Play my $year'), ppText(16.5, bold: true, color: Colors.white), align: Alignment.center),
    );
  }
}

/// Cover, page pattern and paper colour.
class DesignSheet extends StatefulWidget {
  const DesignSheet({super.key, required this.data, required this.pickCover});
  final CardData data;
  final VoidCallback pickCover;

  @override
  State<DesignSheet> createState() => _DesignSheetState();
}

class _DesignSheetState extends State<DesignSheet> {
  int _tab = 1;

  void _save(PassportStyle style) {
    HapticFeedback.selectionClick();
    PassportStyle.save(style);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: PassportStyle.current,
    builder: (context, style, _) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PpSegments(
              labels: [tr('Cover'), tr('Pattern'), tr('Paper')],
              at: _tab,
              onTap: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 18),
            if (_tab == 0) ..._covers(style),
            if (_tab == 1)
              _grid([
                for (final p in PaperPattern.values)
                  (
                    'pattern-${p.name}',
                    tr(p.label),
                    p == style.pattern,
                    PaperPainter(p, style.tint, widget.data.routes, DefaultTextStyle.of(context).style),
                    () => _save(style.copy(pattern: p)),
                  ),
              ]),
            if (_tab == 2)
              _grid([
                for (final t in PaperTint.values)
                  (
                    'paper-${t.name}',
                    tr(t.label),
                    t == style.tint,
                    PaperPainter(style.pattern, t, widget.data.routes, DefaultTextStyle.of(context).style),
                    () => _save(style.copy(tint: t)),
                  ),
              ]),
          ],
        ),
      ),
    ),
  );

  List<Widget> _covers(PassportStyle style) => [
    Center(child: PassportCover(cover: style.cover, data: widget.data, width: 170, shadow: true)),
    const SizedBox(height: 22),
    FilledButton(
      key: const ValueKey('design-covers'),
      style: ppButton,
      onPressed: () {
        Navigator.pop(context);
        widget.pickCover();
      },
      child: Text(tr('See all covers'), style: ppText(16, bold: true, color: Colors.white)),
    ),
  ];

  Widget _grid(List<(String, String, bool, CustomPainter, VoidCallback)> items) => LayoutBuilder(
    builder: (context, box) {
      const gap = 10.0;
      final w = (box.maxWidth - gap * 3) / 4;
      return Wrap(
        spacing: gap,
        runSpacing: 14,
        children: [
          for (final (id, label, on, painter, tap) in items)
            Semantics(
              button: true,
              selected: on,
              label: label,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey(id),
                behavior: HitTestBehavior.opaque,
                onTap: tap,
                child: SizedBox(
                  width: w,
                  child: Column(
                    children: [
                      Container(
                        height: w * 1.36,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: on ? Pp.violet : Pp.line, width: on ? 3 : 1),
                        ),
                        // Part of a page, so the lines stay readable this small.
                        child: FittedBox(
                          fit: BoxFit.none,
                          child: Transform.scale(
                            scale: w / 240,
                            child: RepaintBoundary(child: CustomPaint(size: pageSize, painter: painter)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TripHeading(
                        label,
                        width: w,
                        lines: 2,
                        align: TextAlign.center,
                        style: ppText(12.5, bold: on, color: on ? Pp.violet : Pp.ink, height: 1.15),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
