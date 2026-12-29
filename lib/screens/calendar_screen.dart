import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_day.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/calendar/calendar_month.dart';
import 'package:jidoapp/calendar/calendar_sheets.dart';
import 'package:jidoapp/calendar/calendar_year.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/itinerary_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/models/trip_log_entry.dart' show TripStopNote;
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_search.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';
import 'package:provider/provider.dart';

/// Every dated record of the app on one calendar.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final countries = context.watch<CountryProvider>();
    final cities = context.watch<CityProvider>();
    final airports = context.watch<AirportProvider>();
    final calendar = context.watch<CalendarProvider>();
    final places = PlaceIndex.of(cities.allCities, countries.allCountries);
    final home = places.country(countries.homeCountryIsoA3)?.isoA2.toUpperCase();
    final book = CalendarBook.build(
      places: places,
      logs: context.watch<TripLogProvider>().entries,
      visits: collectVisits(
        countries: countries.visitDetails,
        cities: cities.visitDetails,
        isoOf: (name) => places.countryNamed(name)?.isoA2,
        cityIso: (name) {
          final city = cities.getCityDetail(name);
          return city == null ? null : (places.country(city.countryIsoA2) ?? places.countryNamed(city.country))?.isoA2;
        },
        homeIso: home,
      ),
      plans: context.watch<ItineraryProvider>().entries,
      flights: context.watch<AirlineProvider>().allFlightLogs,
      airports: {
        for (final a in airports.allAirports)
          if (airports.getVisitEntries(a.iataCode) case final all when all.isNotEmpty) a.iataCode: all,
      },
      landmarks: context.watch<LandmarksProvider>().allLandmarks,
      sites: context.watch<UnescoProvider>().allSites,
      memos: calendar.memos,
      hidden: calendar.look.hidden,
      trusted: {
        for (final m in calendar.marks.entries)
          if (m.value.trusted) dayId(DateTime.parse(m.key)),
      },
      home: home,
    );
    return _Calendar(book: book, look: calendar.look, marks: calendar.marks);
  }
}

class _Calendar extends StatefulWidget {
  const _Calendar({required this.book, required this.look, required this.marks});

  final CalendarBook book;
  final CalendarLook look;
  final Map<String, CalMark> marks;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  static const _side = 14.0, _coverHeight = 226.0;

  late CalView _view = widget.look.view;
  DateTime _day = dayOnly(DateTime.now());
  late DateTime _month = DateTime(_day.year, _day.month);
  late final PageController _pages = PageController(initialPage: _page(_month));
  final _scroll = ScrollController();

  CalendarBook get _book => widget.book;
  CalendarLook get _look => widget.look;
  DateTime get _today => dayOnly(DateTime.now());

  /// The pager counts months from here, whatever years have records.
  static int _page(DateTime m) => (m.year - 1900) * 12 + m.month - 1;
  static DateTime _monthAt(int page) => DateTime(1900 + page ~/ 12, page % 12 + 1);
  static const _pageCount = 201 * 12;

  @override
  void didUpdateWidget(_Calendar old) {
    super.didUpdateWidget(old);
    // "Open with" shows its choice at once; the settings also load late.
    if (old.look.view != _look.view) _view = _look.view;
  }

  @override
  void dispose() {
    _pages.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _show(DateTime month, {DateTime? day}) {
    if (month.year < 1900 || month.year > 2100) return;
    final target = DateTime(month.year, month.month);
    final page = _page(target);
    setState(() {
      _month = target;
      if (day != null) _day = dayOnly(day);
    });
    if (!_pages.hasClients || _pages.page?.round() == page) return;
    if ((_pages.page! - page).abs() <= 1.5) {
      _pages.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
    } else {
      _pages.jumpToPage(page);
    }
  }

  void _setView(CalView view) {
    if (view == _view) return;
    setState(() => _view = view);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (view == CalView.month) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pages.hasClients) _pages.jumpToPage(_page(_month));
      });
    }
  }

  void _openDay(DateTime day) {
    _setView(CalView.month);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _show(day, day: day);
    });
  }

  void _tap(DateTime day) {
    HapticFeedback.selectionClick();
    setState(() => _day = day);
    // The day's page lies under the grid: bring it up when there is something.
    if (!_scroll.hasClients || _book.day(day) == null && widget.marks[dayText(day)] == null) return;
    final to = math.min(_coverHeight - kToolbarHeight, _scroll.position.maxScrollExtent);
    if (_look.cover && _scroll.offset < to) {
      _scroll.animateTo(to, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  Future<void> _pickMonth() async {
    final (first, last) = _book.years(_today);
    final picked = await showCalSheet<DateTime>(context, _MonthPicker(_month, first, last, yearOnly: _view == CalView.year));
    if (picked != null && mounted) _show(picked);
  }

  Future<void> _search() async {
    final found = await showTripSearch<DateTime>(
      context,
      hint: tr('Search trips, places and notes'),
      find: (q) {
        final words = q.trim().toLowerCase();
        if (words.isEmpty) return const [];
        final hits = <(DateTime, String, IconData)>[];
        for (final t in _book.trips) {
          final name = calTripName(context, t);
          if ([name, for (final s in t.stops) ...[s.name, placeName(s.name)]].any((s) => s.toLowerCase().contains(words))) {
            hits.add((t.start, name, calIcon(t.kind)));
          }
        }
        for (final d in _book.days.values) {
          for (final i in d.items) {
            if (i.kind == CalKind.memo && (i.source as CalendarMemoModel).endDate != null) continue;
            final f = i.source is FlightLog ? i.source as FlightLog : null;
            final name = i.kind == CalKind.flight
                ? [f!.flightNumber, [?f.departureIata, ?f.arrivalIata].join(' → ')].join(' · ')
                : i.title;
            if ([name, i.title, i.subtitle, i.note].any((s) => s.toLowerCase().contains(words))) {
              hits.add((d.date, name.isEmpty ? i.note.split('\n').first : name, calIcon(i.kind)));
            }
          }
        }
        hits.sort((a, b) => b.$1.compareTo(a.$1));
        return [
          for (final h in hits.take(60))
            TripChoice(h.$1, h.$2,
                subtitle: tripDates(h.$1, null),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: tripPaper, borderRadius: BorderRadius.circular(13)),
                  child: Icon(h.$3, size: 21, color: tripInk),
                )),
        ];
      },
    );
    if (found != null && mounted) _openDay(found);
  }

  @override
  Widget build(BuildContext context) {
    final skin = _look.colors;
    final next = _view == CalView.year ? null : _book.next(_today);
    return Scaffold(
      backgroundColor: skin.paper,
      floatingActionButton: FloatingActionButton(
        onPressed: () => addToDay(context, _day),
        backgroundColor: skin.accent,
        foregroundColor: skin.onAccent,
        tooltip: tr('Add'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          _header(skin),
          SliverToBoxAdapter(child: _views(skin)),
          if (_view != CalView.timeline && next != null)
            SliverToBoxAdapter(child: _next(next, skin)),
          if (_view == CalView.month) ...[
            SliverToBoxAdapter(child: _grid(skin)),
            SliverToBoxAdapter(
              child: DayPanel(
                book: _book,
                date: _day,
                look: _look,
                marks: widget.marks,
                today: _today,
                onAdd: () => addToDay(context, _day),
                onDecorate: () => decorateDay(context, _day),
                onDay: _openDay,
              ),
            ),
          ] else if (_view == CalView.year)
            SliverToBoxAdapter(
              child: YearView(
                book: _book,
                year: _month.year,
                look: _look,
                marks: widget.marks,
                today: _today,
                onMonth: (m) {
                  _setView(CalView.month);
                  _show(m, day: dayId(m) ~/ 100 == dayId(_today) ~/ 100 ? _today : m);
                },
              ),
            )
          else
            CalTimeline(book: _book, look: _look, marks: widget.marks, today: _today, onDay: _openDay),
          if (_book.matches.isNotEmpty) SliverToBoxAdapter(child: _matches(skin)),
          SliverToBoxAdapter(child: SizedBox(height: 110 + MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }

  // ─── Header ─────────────────────────────────────────────────────────────

  /// The picture of a month: the user's choice, the painting of the city where
  /// most of it was spent, or a photo from it. A year starts with the photos.
  List<ImageProvider> _cover() {
    final key = dayText(_month).substring(0, 7);
    final chosen = widget.marks[key]?.cover;
    final byMonth = _view == CalView.month;
    bool within(DateTime d) => d.year == _month.year && (!byMonth || d.month == _month.month);
    final stays = <TripStop, int>{};
    final notes = <TripStop, TripStopNote?>{};
    final photos = <String>[];
    for (final d in _book.days.values) {
      if (_view == CalView.timeline ? d.date.isAfter(_today) : !within(d.date)) continue;
      photos.addAll(d.photos.take(1));
      if (d.stay case final s?) {
        notes[s.stop] = s.note;
        stays[s.stop] = (stays[s.stop] ?? 0) + (_view == CalView.timeline ? dayId(d.date) : 1);
      }
    }
    final best = stays.entries.fold<MapEntry<TripStop, int>?>(null, (a, b) => a == null || b.value > a.value ? b : a);
    return [
      if (byMonth && chosen != null) ?TripArt.photo(chosen),
      if (byMonth && best != null) ?TripArt.chosen(notes[best.key]),
      if (byMonth && best != null) ?TripArt.painting(best.key.name, iso: best.key.iso),
      for (final p in photos.take(4)) ?TripArt.photo(p),
      if (best != null) ...TripArt.stop(best.key, note: notes[best.key]),
    ];
  }

  /// Colours of the season when there is no picture.
  static const _seasons = [
    [Color(0xFF9CC3E6), Color(0xFF33557F)], // Winter
    [Color(0xFFF3B7C5), Color(0xFF8C5B8E)], // Spring
    [Color(0xFF59C2C9), Color(0xFF1F6FA3)], // Summer
    [Color(0xFFF0A860), Color(0xFF9A4A33)], // Autumn
  ];

  Widget _header(CalSkin skin) {
    final cover = _look.cover;
    final figures = _view == CalView.month
        ? _book.figures(_month.year, month: _month.month)
        : _book.figures(_month.year, today: _today);
    final title = switch (_view) {
      CalView.month => calMonthName(_month),
      CalView.year => '${_month.year}',
      CalView.timeline => tr('Timeline'),
    };
    final stats = [
      if (figures.days > 0) (Icons.luggage_rounded, tripCount(figures.days, '1 day away', '{0} days away')),
      if (figures.countries.isNotEmpty) (Icons.public_rounded, tripCount(figures.countries.length, '1 country', '{0} countries')),
      if (figures.flights > 0) (Icons.flight_rounded, tripCount(figures.flights, '1 flight', '{0} flights')),
      if (figures.places > 0) (Icons.photo_camera_rounded, tripCount(figures.places, '1 place', '{0} places')),
    ];
    final on = cover ? Colors.white : skin.ink;
    final art = cover ? _cover() : const <ImageProvider>[];
    final isNow = _view == CalView.timeline || _month.year == _today.year && (_view == CalView.year || _month.month == _today.month);
    final season = _seasons[_view == CalView.month ? _month.month % 12 ~/ 3 : 2];

    Widget step(IconData icon, String tip, int by) => IconButton(
      onPressed: () => _show(DateTime(_month.year + (_view == CalView.year ? by : 0), _month.month + (_view == CalView.year ? 0 : by))),
      tooltip: tip,
      color: on,
      icon: Icon(icon, size: 30),
    );
    final heading = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Semantics(
            button: _view != CalView.timeline,
            child: InkWell(
              onTap: _view == CalView.timeline ? null : _pickMonth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_view == CalView.month) Text('${_month.year}', style: TripText.meta.copyWith(color: on, fontWeight: FontWeight.w600)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        Text(title, maxLines: 1, style: TripText.display.copyWith(color: on, fontSize: 38)),
                        if (_view != CalView.timeline) Icon(Icons.expand_more_rounded, color: on, size: 28),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!isNow)
          TextButton(
            onPressed: () => _show(_today, day: _today),
            style: TextButton.styleFrom(
              foregroundColor: cover ? tripInk : skin.onAccent,
              backgroundColor: cover ? Colors.white : skin.accent,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Text(tr('Today'), style: TripText.button.copyWith(fontSize: 14)),
          ),
        if (_view != CalView.timeline) ...[
          step(Icons.chevron_left_rounded, _view == CalView.year ? tr('Previous year') : tr('Previous month'), -1),
          step(Icons.chevron_right_rounded, _view == CalView.year ? tr('Next year') : tr('Next month'), 1),
        ],
      ],
    );
    final chips = SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: stats.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (_, i) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cover ? const Color(0x59000000) : skin.card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(stats[i].$1, size: 15, color: on),
              const SizedBox(width: 6),
              Text(stats[i].$2, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2), style: TripText.label.copyWith(color: on)),
            ],
          ),
        ),
      ),
    );
    final top = MediaQuery.paddingOf(context).top;
    final buttons = [
      IconButton(onPressed: _search, tooltip: tr('Search'), icon: const Icon(Icons.search_rounded)),
      IconButton(onPressed: () => customizeCalendar(context, _month), tooltip: tr('Customize'), icon: const Icon(Icons.palette_outlined)),
      const SizedBox(width: 6),
    ];
    return SliverAppBar(
      pinned: true,
      backgroundColor: skin.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: skin.ink,
      systemOverlayStyle: cover || skin.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      expandedHeight: cover ? _coverHeight : kToolbarHeight + (stats.isEmpty || _view == CalView.timeline ? 78 : 118),
      actions: buttons,
      iconTheme: IconThemeData(color: on),
      actionsIconTheme: IconThemeData(color: on),
      flexibleSpace: LayoutBuilder(
        builder: (context, box) {
          final min = kToolbarHeight + top, max = (cover ? _coverHeight : kToolbarHeight + 118) + top;
          // 1 while open, 0 when only the bar is left.
          final open = ((box.maxHeight - min) / (max - min)).clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              if (cover) ...[
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  layoutBuilder: (child, old) => Stack(fit: StackFit.expand, children: [...old, ?child]),
                  child: ArtImage(
                    key: ValueKey('$_view ${_view == CalView.month ? _month : _month.year}'),
                    art,
                    decode: 1080,
                    fallback: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: season),
                      ),
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, .4, 1],
                      colors: [Color(0x80000000), Color(0x1A000000), Color(0xB3000000)],
                    ),
                  ),
                ),
              ],
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: cover ? 14 : 4,
                child: Opacity(
                  opacity: (open * 2 - 1).clamp(0, 1),
                  child: IgnorePointer(
                    ignoring: open < .6,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(padding: const EdgeInsetsDirectional.only(start: 20, end: 4), child: heading),
                          if (stats.isNotEmpty && _view != CalView.timeline) ...[const SizedBox(height: 8), chips],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: top,
                start: 60,
                end: 108,
                height: kToolbarHeight,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: (1 - open * 2.5).clamp(0, 1),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _view == CalView.month ? '$title ${_month.year}' : title,
                          maxLines: 1,
                          style: TripText.title.copyWith(color: on, fontSize: 19),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _views(CalSkin skin) {
    final names = [
      (CalView.month, tr('Month')),
      (CalView.year, tr('Year')),
      (CalView.timeline, tr('Timeline')),
    ];
    return Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: skin.card, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          for (final (view, name) in names)
            Expanded(
              // One long name takes room from the short ones.
              flex: names.any((n) => n.$2.length > 9) ? name.length.clamp(5, 12) : 1,
              child: Semantics(
                button: true,
                selected: _view == view,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setView(view),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _view == view ? skin.ink : skin.ink.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(12.5),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(name, maxLines: 1, style: TripText.button.copyWith(color: _view == view ? skin.paper : skin.muted)),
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

  // ─── Month ──────────────────────────────────────────────────────────────

  Widget _grid(CalSkin skin) => Padding(
    padding: const EdgeInsets.fromLTRB(_side, 6, _side, 0),
    child: LayoutBuilder(
      builder: (context, box) {
        MonthSize size(DateTime m) => MonthSize(box.maxWidth, m, _book, _look);
        return Column(
          children: [
            WeekdayRow(_look),
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              height: size(_month).height,
              child: PageView.builder(
                controller: _pages,
                itemCount: _pageCount,
                onPageChanged: (page) {
                  final month = _monthAt(page);
                  if (month == _month) return;
                  setState(() {
                    _month = month;
                    // The page below belongs to the month that is shown.
                    if (_day.year != month.year || _day.month != month.month) {
                      _day = month.year == _today.year && month.month == _today.month ? _today : month;
                    }
                  });
                },
                itemBuilder: (_, page) => OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: MonthGrid(
                    size: size(_monthAt(page)),
                    marks: widget.marks,
                    selected: _day,
                    today: _today,
                    onTap: _tap,
                    onHold: (d) {
                      setState(() => _day = d);
                      decorateDay(context, d);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _next(CalNext next, CalSkin skin) {
    final t = next.trip;
    final on = t != null && t.covers(_today);
    final name = t != null ? calTripName(context, t) : next.item!.title.isEmpty ? next.item!.note.split('\n').first : next.item!.title;
    final color = t != null ? calTripColor(t, _look, widget.marks) : memoColor(next.item!.source as CalendarMemoModel, _look);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Material(
        color: color.withValues(alpha: skin.dark ? .26 : .12),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _show(next.day, day: on ? _today : next.day),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(on ? Icons.near_me_rounded : Icons.hourglass_bottom_rounded, size: 19, color: skin.dark ? skin.ink : color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.button.copyWith(color: skin.ink)),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .42),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      on
                          ? tr('Day {0} of {1}')
                              .replaceAll('{0}', tripNumber(daysBetween(t.start, _today) + 1))
                              .replaceAll('{1}', tripNumber(t.days))
                          : calWhen(next.day, _today),
                      style: TripText.button.copyWith(color: skin.dark ? skin.ink : color, fontSize: 14.5),
                      maxLines: 1,
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _matches(CalSkin skin) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
    child: Material(
      color: skin.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => matchPlaces(context, _book.matches),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.auto_fix_high_rounded, color: skin.accent, size: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tripCount(_book.matches.length, '1 place fits your trips', '{0} places fit your trips'),
                        style: TripText.button.copyWith(color: skin.ink)),
                    Text(tr('Put them on the right days'), style: TripText.meta.copyWith(color: skin.muted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: skin.muted),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Jumps to a year and month.
class _MonthPicker extends StatefulWidget {
  const _MonthPicker(this.month, this.first, this.last, {this.yearOnly = false});
  final DateTime month;
  final int first, last;
  final bool yearOnly;

  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int _year = widget.month.year;
  late final _years = ScrollController(
    initialScrollOffset: math.max(0, (_year.clamp(widget.first, widget.last) - widget.first) * 84.0 - 120),
  );

  @override
  void dispose() {
    _years.dispose();
    super.dispose();
  }

  Widget _tile(String text, bool on, VoidCallback onTap) => Semantics(
    selected: on,
    button: true,
    child: Material(
      color: on ? tripInk : tripPaper,
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(text, maxLines: 1, style: TripText.button.copyWith(color: on ? Colors.white : tripInk)),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TripHandle(),
          SizedBox(
            height: 48,
            child: ListView.builder(
              controller: _years,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemExtent: 84,
              itemCount: widget.last - widget.first + 1,
              itemBuilder: (_, i) {
                final y = widget.first + i;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: _tile('$y', y == _year, () {
                    if (widget.yearOnly) return Navigator.of(context).pop(DateTime(y, widget.month.month));
                    setState(() => _year = y);
                  }),
                );
              },
            ),
          ),
          if (!widget.yearOnly) ...[
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              childAspectRatio: 2.1,
              children: [
                for (var m = 1; m <= 12; m++)
                  _tile(calMonthName(DateTime(_year, m)), _year == widget.month.year && m == widget.month.month,
                      () => Navigator.of(context).pop(DateTime(_year, m))),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
