// Everything a passport page has no room for, and the sheet that decides what
// the page shows.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/passport_style.dart';
import 'package:jidoapp/flight_plus/stamps_card.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

/// A rounded choice above a list or a page.
class PpChip extends StatelessWidget {
  const PpChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? Pp.ink : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            widthFactor: 1,
            child: Text(label, maxLines: 1, style: ppText(14, bold: true, color: selected ? Colors.white : Pp.ink)),
          ),
        ),
      ),
    ),
  );
}

class ShelfScreen extends StatefulWidget {
  const ShelfScreen({super.key, required this.shelf, required this.data, this.picked});
  final Shelf shelf;
  final CardData data;

  /// Not null while picking: the names ticked so far. Pops the new list.
  final List<String>? picked;

  @override
  State<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends State<ShelfScreen> {
  int _sort = 0;
  late final List<String> _picked = [...?widget.picked];
  CardData get _data => widget.data;

  List<String> get _sorts => switch (widget.shelf) {
    Shelf.stamps => const ['Latest', 'Country', 'Most visited'],
    Shelf.airports => const ['Most visited', 'A to Z', 'Country'],
    Shelf.aircraft => const ['Most flown', 'Largest', 'Maker'],
  };

  /// Names under their headings, in the chosen order.
  List<(String?, List<String>)> _groups() {
    final all = _data.shelf(widget.shelf, widget.shelf == Shelf.stamps ? PickOrder.latest : PickOrder.most);
    List<(String?, List<String>)> by(String Function(String) of) {
      final groups = <String, List<String>>{};
      for (final n in all) {
        (groups[of(n)] ??= []).add(n);
      }
      return [for (final e in groups.entries) (e.key, e.value)];
    }

    switch ((widget.shelf, _sort)) {
      case (Shelf.stamps, 0):
        final day = {for (final s in _data.stamps) s.airport.country: s.day};
        return by((n) => day[n]?.year.toString() ?? tr('No date'));
      case (Shelf.stamps, 1):
        return [
          (
            null,
            all
              ..sort((a, b) => AppLocale.instance
                  .countryName(_data.country(a))
                  .compareTo(AppLocale.instance.countryName(_data.country(b)))),
          ),
        ];
      case (Shelf.stamps, _):
        return [(null, _data.shelf(Shelf.stamps, PickOrder.most))];
      case (Shelf.airports, 1):
        return [(null, all..sort())];
      case (Shelf.airports, 2):
        return by((n) => AppLocale.instance.countryName(_data.country(_data.ports[n]?.country ?? '')))
          ..sort((a, b) => a.$1!.compareTo(b.$1!));
      case (Shelf.aircraft, 1):
        return [(null, all..sort((a, b) => frameOf(b).span.compareTo(frameOf(a).span)))];
      case (Shelf.aircraft, 2):
        return by((n) => makerOf(n) ?? '')..sort((a, b) => a.$1!.compareTo(b.$1!));
      case _:
        return [(null, all)];
    }
  }

  void _tick(String name) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.remove(name)) return;
      if (_picked.length < widget.shelf.most) {
        _picked.add(name);
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(tr('The page holds up to ${widget.shelf.most}.'))));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final picking = widget.picked != null;
    final base = Theme.of(context).textTheme.bodyMedium!;
    final style = PassportStyle.current.value;
    final groups = _groups();
    final total = groups.fold(0, (n, g) => n + g.$2.length);
    return Scaffold(
      backgroundColor: Pp.desk,
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: .6,
              child: RepaintBoundary(
                child: CustomPaint(painter: PaperPainter(style.pattern, style.tint, _data.routes, base)),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Row(
                      children: [
                        const BackButton(color: Pp.ink),
                        Expanded(
                          child: Fit(
                            tr(picking ? 'Pick your own' : (widget.shelf == Shelf.stamps ? 'Entry stamps' : widget.shelf.label)),
                            ppText(20, bold: true),
                          ),
                        ),
                        if (picking)
                          FilledButton(
                            key: const ValueKey('shelf-done'),
                            style: FilledButton.styleFrom(backgroundColor: Pp.violet, foregroundColor: Colors.white),
                            onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, _picked),
                            child: Text(tr('Done ${_picked.length}/${math.min(total, widget.shelf.most)}')),
                          )
                        else
                          Text('$total', style: ppText(16, color: Pp.muted)),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
                      children: [
                        for (final (i, label) in _sorts.indexed)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: PpChip(
                              key: ValueKey('shelf-sort-$i'),
                              label: tr(label),
                              selected: _sort == i,
                              onTap: () => setState(() => _sort = i),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => CustomScrollView(
                        slivers: [
                          for (final (title, names) in groups) ...[
                            if (title != null)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 6),
                                  child: Fit(title, ppText(17, bold: true)),
                                ),
                              ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                              sliver: _grid(names, box.maxWidth - 40, base),
                            ),
                          ],
                          SliverToBoxAdapter(child: SizedBox(height: 20 + MediaQuery.paddingOf(context).bottom)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<String> names, double width, TextStyle base) {
    final columns = (width / (widget.shelf == Shelf.aircraft ? 165 : 112)).floor().clamp(2, 8);
    final cell = (width - 8 * (columns - 1)) / columns;
    final counts = {
      for (final t in widget.shelf == Shelf.airports ? _data.stats.airports : _data.stats.aircraft) t.name: t.count,
    };
    final order = _data.shelf(widget.shelf, PickOrder.most);
    final stamps = {for (final s in _data.stamps) s.airport.country: s};
    // One scale for every aircraft: the widest fills its cell.
    final widest = _data.stats.aircraft.fold(30.0, (m, t) => math.max(m, frameOf(t.name).span));
    final tallest = names.fold(20.0, (m, n) => math.max(m, widget.shelf == Shelf.aircraft ? frameOf(n).length : 0));
    final k = cell / widest;
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: switch (widget.shelf) {
          Shelf.stamps => cell * .78 + 6,
          Shelf.airports => 106,
          Shelf.aircraft => tallest * k + 50,
        },
      ),
      itemCount: names.length,
      itemBuilder: (context, i) {
        final name = names[i], rank = order.indexOf(name);
        final (label, child) = switch (widget.shelf) {
          Shelf.stamps => (
            _data.country(name),
            CustomPaint(size: Size.infinite, painter: StampPainter(stamps[name]!, _data.country(name), base)) as Widget,
          ),
          Shelf.airports => (
            '$name ${_data.ports[name]?.city ?? ''}',
            CustomPaint(size: Size.infinite, painter: TagPainter(_data.ports[name], name, counts[name] ?? 0, tagColor(rank), base)),
          ),
          Shelf.aircraft => (
            name,
            Column(
              children: [
                Expanded(
                  child: CustomPaint(size: Size.infinite, painter: _ScaledCraft(name, k, tagColor(rank + 5))),
                ),
                const SizedBox(height: 6),
                Fit(shortAircraft(name), ppText(14.5, bold: true), align: Alignment.center),
                Fit(
                  tr(counts[name] == 1 ? '1 flight' : '${counts[name]} flights'),
                  ppText(12.5, color: Pp.muted),
                  align: Alignment.center,
                ),
              ],
            ),
          ),
        };
        final body = MediaQuery.withNoTextScaling(child: RepaintBoundary(child: child));
        if (widget.picked == null) return Semantics(label: label, child: body);
        final on = _picked.contains(name);
        return Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            key: ValueKey('shelf-$name'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _tick(name),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedOpacity(opacity: on ? 1 : .5, duration: const Duration(milliseconds: 150), child: body),
                Align(
                  alignment: Alignment.topRight,
                  child: Icon(
                    on ? Icons.check_circle_rounded : Icons.circle_outlined,
                    size: 24,
                    color: on ? Pp.violet : Pp.muted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ScaledCraft extends CustomPainter {
  _ScaledCraft(this.name, this.k, this.color);
  final String name;
  final double k;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final a = frameOf(name);
    drawCraft(canvas, a, Offset(size.width / 2, size.height - a.length * k / 2), k, color);
  }

  @override
  bool shouldRepaint(_ScaledCraft old) => old.name != name || old.k != k || old.color != color;
}

/// The three choices side by side at the top of a sheet.
class PpSegments extends StatelessWidget {
  const PpSegments({super.key, required this.labels, required this.at, required this.onTap});
  final List<String> labels;
  final int at;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: Pp.desk, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == at,
              child: GestureDetector(
                key: ValueKey('segment-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: i == at ? Pp.ink : Pp.ink.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Fit(label, ppText(14.5, bold: true, color: i == at ? Colors.white : Pp.ink), align: Alignment.center),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

ButtonStyle get ppButton => FilledButton.styleFrom(
  backgroundColor: Pp.violet,
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(50),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);

/// How many of a page's things show, and which.
class ShelfSheet extends StatelessWidget {
  const ShelfSheet({super.key, required this.shelf, required this.data});
  final Shelf shelf;
  final CardData data;

  void _save(PickRule rule) {
    HapticFeedback.selectionClick();
    final style = PassportStyle.current.value;
    PassportStyle.save(style.copy(rules: {...style.rules, shelf: rule}));
  }

  Future<void> _pick(BuildContext context, PickRule rule) async {
    final shown = data.picked(shelf, rule).shown;
    final mine = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (_) => ShelfScreen(shelf: shelf, data: data, picked: shown)),
    );
    if (mine != null) _save(rule.copy(all: false, order: PickOrder.mine, mine: mine));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: PassportStyle.current,
    builder: (context, style, _) {
      final rule = style.rule(shelf);
      final total = data.shelf(shelf, PickOrder.most).length;
      final most = math.max(1, math.min(shelf.most, total));
      final count = math.min(rule.count, most);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr(shelf == Shelf.stamps ? 'Entry stamps' : shelf.label), style: ppText(20, bold: true)),
              const SizedBox(height: 14),
              PpSegments(
                labels: [trAs('Highlights', 'a selection'), tr('All')],
                at: rule.all ? 1 : 0,
                onTap: (i) => _save(rule.copy(all: i == 1)),
              ),
              if (rule.all)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Text(
                    tr(
                      total > shelf.most
                          ? 'The page shows the first ${shelf.most}, and a button opens all $total.'
                          : 'All $total are on the page.',
                    ),
                    style: ppText(15.5, height: 1.35),
                  ),
                )
              else ...[
                if (rule.order != PickOrder.mine)
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(tr('Shown on this page'), style: ppText(15.5))),
                        for (final (step, icon, label) in const [
                          (-1, Icons.remove_rounded, 'Fewer'),
                          (1, Icons.add_rounded, 'More'),
                        ]) ...[
                          if (step == 1)
                            SizedBox(
                              width: 40,
                              child: Text('$count', textAlign: TextAlign.center, style: ppText(18, bold: true)),
                            ),
                          IconButton.filledTonal(
                            key: ValueKey('shelf-step$step'),
                            tooltip: tr(label),
                            style: IconButton.styleFrom(backgroundColor: Pp.desk, foregroundColor: Pp.ink),
                            onPressed: count + step < 1 || count + step > most ? null : () => _save(rule.copy(count: count + step)),
                            icon: Icon(icon),
                          ),
                        ],
                      ],
                    ),
                  ),
                for (final (order, label) in [
                  (PickOrder.latest, 'Latest'),
                  (PickOrder.most, shelf == Shelf.aircraft ? 'Most flown' : 'Most visited'),
                  (PickOrder.mine, 'Pick my own'),
                ])
                  InkWell(
                    key: ValueKey('shelf-order-${order.name}'),
                    onTap: () => order == PickOrder.mine ? _pick(context, rule) : _save(rule.copy(order: order)),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE9E6F2)))),
                      child: Row(
                        children: [
                          Expanded(child: Text(tr(label), style: ppText(15.5))),
                          if (order == PickOrder.mine)
                            Text(rule.mine.isEmpty ? '' : '${rule.mine.length}', style: ppText(15, color: Pp.muted)),
                          const SizedBox(width: 10),
                          Icon(
                            rule.order == order ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                            color: rule.order == order ? Pp.violet : const Color(0xFFA8A2C0),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                style: ppButton,
                onPressed: () => Navigator.pop(context),
                child: Text(tr('Done'), style: ppText(16, bold: true, color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    },
  );
}
