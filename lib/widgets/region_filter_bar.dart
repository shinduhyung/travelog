import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';

/// Where a list item is: its countries (several for shared sites) and city.
typedef RegionPlace = ({Iterable<Country> countries, String city});

/// The chosen continent, country (ISO A3) and city. Null means no restriction.
class RegionFilter {
  const RegionFilter({this.continent, this.country, this.city});

  final String? continent, country, city;

  bool get isEmpty => continent == null && country == null && city == null;

  bool matches(RegionPlace place) {
    if (city != null && place.city != city) return false;
    if (continent == null && country == null) return true;
    return place.countries.any(
      (c) =>
          (continent == null || c.continent == continent) &&
          (country == null || c.isoA3 == country),
    );
  }
}

/// The button beside a list's search field that opens the region filters.
class RegionFilterButton extends StatelessWidget {
  const RegionFilterButton({
    super.key,
    required this.filter,
    required this.onChanged,
    required this.places,
    this.showCountry = true,
    this.showCity = true,
    this.accent,
    this.idle,
    this.idleInk,
  });

  final RegionFilter filter;
  final ValueChanged<RegionFilter> onChanged;

  /// Every item of the list, read only when the filters open.
  final Iterable<RegionPlace> Function() places;
  final bool showCountry, showCity;
  final Color? accent;

  /// 고른 것이 없을 때의 바탕과 그림 색.
  final Color? idle, idleInk;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? Theme.of(context).primaryColor;
    final active = [
      filter.continent,
      filter.country,
      filter.city,
    ].nonNulls.length;
    final foreground = active == 0
        ? idleInk ?? Colors.grey.shade700
        : ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return Badge(
      isLabelVisible: active > 0,
      label: Text('$active'),
      child: Material(
        color: active == 0 ? idle ?? Colors.white : color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: idle != null && active == 0 ? BorderSide.none : BorderSide(color: active == 0 ? Colors.grey.shade300 : color),
        ),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          tooltip: tr('Filter'),
          icon: Icon(Icons.filter_list, color: foreground),
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (_) => _FilterSheet(
                initial: filter,
                onChanged: onChanged,
                places: places().toList(),
                showCountry: showCountry,
                showCity: showCity,
                accent: color,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Continent, country and city rows. A choice applies at once, narrows the
/// options of the rows below it and clears the ones it makes impossible.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initial,
    required this.onChanged,
    required this.places,
    required this.showCountry,
    required this.showCity,
    required this.accent,
  });

  final RegionFilter initial;
  final ValueChanged<RegionFilter> onChanged;
  final List<RegionPlace> places;
  final bool showCountry, showCity;
  final Color accent;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late RegionFilter filter = widget.initial;

  void onChanged(RegionFilter value) {
    if (!mounted) return;
    setState(() => filter = value);
    widget.onChanged(value);
  }

  Country? get _country {
    if (filter.country == null) return null;
    for (final place in widget.places) {
      for (final c in place.countries) {
        if (c.isoA3 == filter.country) return c;
      }
    }
    return null;
  }

  Future<void> _pick(
    BuildContext context,
    String title,
    List<_Option> options,
    String? selected,
    ValueChanged<String?> onPicked,
  ) async {
    final choice = await showModalBottomSheet<_Choice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          _RegionSheet(title: title, options: options, selected: selected),
    );
    if (choice == null) return;
    // The search keyboard squeezes the page behind. Let it close first, so a
    // map there fits the region to its full size.
    for (var i = 0; i < 20; i++) {
      if (!mounted) return;
      if (View.of(this.context).viewInsets.bottom == 0) break;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (mounted) onPicked(choice.value);
  }

  void _pickContinent(BuildContext context) {
    final counts = <String, int>{};
    for (final place in widget.places) {
      for (final name in {for (final c in place.countries) ?c.continent}) {
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    _pick(
      context,
      'Continent',
      [for (final e in counts.entries) _Option(e.key, e.key, e.value)],
      filter.continent,
      (value) => onChanged(RegionFilter(continent: value)),
    );
  }

  void _pickCountry(BuildContext context) {
    final counts = <String, int>{};
    final countries = <String, Country>{};
    for (final place in widget.places) {
      for (final c in place.countries) {
        if (filter.continent != null && c.continent != filter.continent) {
          continue;
        }
        countries[c.isoA3] = c;
        counts[c.isoA3] = (counts[c.isoA3] ?? 0) + 1;
      }
    }
    _pick(
      context,
      'Country',
      [
        for (final c in countries.values)
          _Option(c.isoA3, c.name, counts[c.isoA3]!, isoA2: c.isoA2),
      ],
      filter.country,
      (value) =>
          onChanged(RegionFilter(continent: filter.continent, country: value)),
    );
  }

  void _pickCity(BuildContext context) {
    // Cities are offered only within a chosen country, so they share its flag.
    final iso = _country?.isoA2;
    final region = RegionFilter(
      continent: filter.continent,
      country: filter.country,
    );
    final counts = <String, int>{};
    for (final place in widget.places) {
      // "Various" marks sites spread over a country, not a city.
      if (place.city.isEmpty || place.city.startsWith('Various')) continue;
      if (region.matches(place)) {
        counts[place.city] = (counts[place.city] ?? 0) + 1;
      }
    }
    _pick(
      context,
      'City',
      [
        for (final e in counts.entries)
          _Option(e.key, e.key, e.value, isoA2: iso),
      ],
      filter.city,
      (value) => onChanged(
        RegionFilter(
          continent: filter.continent,
          country: filter.country,
          city: value,
        ),
      ),
    );
  }

  Widget _row(
    String label,
    String? value,
    VoidCallback? onTap, {
    String? flag,
  }) => ListTile(
    enabled: onTap != null,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    title: Text(tr(label), style: const TextStyle(fontSize: 15)),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null && flag != null && flag.length == 2) ...[
          _flag(flag),
          const SizedBox(width: 8),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Text(
            tr(value ?? 'All'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              color: value == null ? Colors.grey.shade600 : Colors.black87,
              fontWeight: value == null ? FontWeight.w400 : FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Icon(Icons.chevron_right, size: 20, color: Colors.grey.shade500),
      ],
    ),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final dark =
        ThemeData.estimateBrightnessForColor(widget.accent) == Brightness.dark;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Filter'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: filter.isEmpty
                        ? null
                        : () => onChanged(const RegionFilter()),
                    child: Text(tr('Reset')),
                  ),
                ],
              ),
            ),
            _row('Continent', filter.continent, () => _pickContinent(context)),
            if (widget.showCountry)
              _row(
                'Country',
                _country?.name ?? filter.country,
                () => _pickCountry(context),
                flag: _country?.isoA2,
              ),
            // Thousands of cities are no use as one list: country first.
            if (widget.showCity)
              _row(
                'City',
                filter.city,
                filter.country == null ? null : () => _pickCity(context),
                flag: _country?.isoA2,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.accent,
                  foregroundColor: dark ? Colors.white : Colors.black87,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.pop(context),
                child: Text(tr('Done')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _flag(String isoA2) => CountryFlag.fromCountryCode(
  isoA2,
  theme: const ImageTheme(width: 28, height: 20),
);

/// Wraps the result so that "All" differs from dismissing the sheet.
class _Choice {
  const _Choice(this.value);
  final String? value;
}

class _Option {
  const _Option(this.value, this.name, this.count, {this.isoA2});
  final String value, name;
  final int count;
  final String? isoA2;
}

class _RegionSheet extends StatefulWidget {
  const _RegionSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  final String title;
  final List<_Option> options;
  final String? selected;

  @override
  State<_RegionSheet> createState() => _RegionSheetState();
}

class _RegionSheetState extends State<_RegionSheet> {
  late final List<_Option> _sorted = [...widget.options]
    ..sort((a, b) => tr(a.name).compareTo(tr(b.name)));
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final shown = _query.isEmpty
        ? _sorted
        : _sorted
              .where(
                (o) =>
                    o.name.toLowerCase().contains(_query) ||
                    tr(o.name).toLowerCase().contains(_query),
              )
              .toList();
    Widget row(String label, String? value, {Widget? leading, int? count}) =>
        ListTile(
          dense: true,
          leading: leading,
          title: Text(label, style: const TextStyle(fontSize: 15)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count != null)
                Text('$count', style: TextStyle(color: Colors.grey.shade600)),
              if (widget.selected == value) ...[
                const SizedBox(width: 8),
                const Icon(Icons.check, size: 18),
              ],
            ],
          ),
          onTap: () => Navigator.pop(context, _Choice(value)),
        );

    final searchable = _sorted.length > 10;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  tr(widget.title),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: tr('Search...'),
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: !searchable,
                itemCount: shown.length + (_query.isEmpty ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_query.isEmpty && index == 0) return row(tr('All'), null);
                  final o = shown[_query.isEmpty ? index - 1 : index];
                  final iso = o.isoA2;
                  return row(
                    tr(o.name),
                    o.value,
                    count: o.count,
                    leading: iso == null || iso.length != 2
                        ? null
                        : _flag(iso),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
