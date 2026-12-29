import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/landmark_details_modal.dart';
import 'package:jidoapp/widgets/my_hub_board.dart'
    show contactEmail, openContactEmail;
import 'package:provider/provider.dart';

const _teal = Color(0xFF12A5A2);
const _ink = Color(0xFF16213E);
const _muted = Color(0xFF6B7385);

/// Landmarks added in the latest update, grouped by country with its flag.
/// Countries the user has visited come first. Landmark names stay as they are;
/// everything else follows the app language.
class NewLandmarksScreen extends StatefulWidget {
  const NewLandmarksScreen({super.key});

  @override
  State<NewLandmarksScreen> createState() => _NewLandmarksScreenState();
}

class _NewLandmarksScreenState extends State<NewLandmarksScreen> {
  final _search = TextEditingController();
  Set<String>? _names;
  RegionFilter _region = const RegionFilter();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    // After the frame: the tags behind this screen listen to it.
    WidgetsBinding.instance.addPostFrameCallback((_) => NewLandmarks.markOpened());
    NewLandmarks.names().then((names) {
      if (mounted) setState(() => _names = names);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Opens the email app with a short form. Without one, copies our address.
  Future<void> _request() async {
    final opened = await openContactEmail(
      subject: 'Travelog landmark request',
      body:
          '${tr('Landmark name')}: \n${tr('Country')}: \n${tr('Reason')}: \n\n',
    );
    if (opened) return;
    await Clipboard.setData(const ClipboardData(text: contactEmail));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('No email app found. Address copied.'))));
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    final countryProvider = context.watch<CountryProvider>();
    final names = _names;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _ink,
        title: Text(
          tr('New landmarks'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        actions: [
          Tooltip(
            message: tr('Request a landmark'),
            child: TextButton.icon(
              onPressed: _request,
              style: TextButton.styleFrom(foregroundColor: _teal),
              icon: const Icon(Icons.mail_outline_rounded, size: 20),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  tr('Suggest'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(children: [
              Expanded(child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: tr('Search country or landmark'),
                hintStyle: const TextStyle(color: _muted, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: _muted),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('Clear'),
                        onPressed: _search.clear,
                        icon: const Icon(Icons.close_rounded, color: _muted),
                      ),
                filled: true,
                fillColor: const Color(0xFFF0F2F5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              )),
              const SizedBox(width: 8),
              RegionFilterButton(
                filter: _region,
                accent: _teal,
                showCity: false,
                places: () => provider.allLandmarks
                    .where((l) => _names?.contains(l.name) ?? false)
                    .map((l) => (
                          countries: [
                            for (final iso in l.countriesIsoA3)
                              ?countryProvider.countriesByIso[iso],
                          ],
                          city: '',
                        )),
                onChanged: (value) => setState(() => _region = value),
              ),
            ]),
          ),
        ),
      ),
      body: names == null || provider.isLoading
          ? const Center(child: CircularProgressIndicator(color: _teal))
          : _list(names, provider, countryProvider),
    );
  }

  Widget _list(
    Set<String> names,
    LandmarksProvider provider,
    CountryProvider countryProvider,
  ) {
    final countries = NewLandmarks.byIso(countryProvider.allCountries);
    final query = _search.text.trim().toLowerCase();
    final groups = <String, List<Landmark>>{};
    for (final landmark in provider.allLandmarks) {
      if (!names.contains(landmark.name)) continue;
      // A landmark shared by two countries is listed under both.
      for (final iso in landmark.countriesIsoA3) {
        if (!_region.matches((
          countries: [?countryProvider.countriesByIso[iso]],
          city: '',
        ))) {
          continue;
        }
        if (query.isNotEmpty &&
            !landmark.name.toLowerCase().contains(query) &&
            !AppLocale.instance.matchesCountry(
              countries[iso]?.name ?? iso,
              query,
            )) {
          continue;
        }
        groups.putIfAbsent(iso, () => []).add(landmark);
      }
    }
    String label(String iso) =>
        AppLocale.instance.countryName(countries[iso]?.name ?? iso);
    final ordered = groups.keys.sorted((a, b) => label(a).compareTo(label(b)));
    bool visited(String iso) =>
        countryProvider.visitedCountries.contains(countries[iso]?.name);
    final mine = ordered.where(visited).toList();
    final others = ordered.whereNot(visited).toList();

    if (groups.isEmpty) {
      return Center(
        child: Text(
          tr('No results found'),
          style: const TextStyle(color: _muted),
        ),
      );
    }
    final rows = <Widget Function()>[
      if (mine.isNotEmpty) ...[
        () => _section(tr('Countries you have visited')),
        for (final iso in mine)
          () => _group(
            label(iso),
            countries[iso],
            groups[iso]!,
            provider,
            countries,
          ),
        if (others.isNotEmpty) () => _section(tr('Other countries')),
      ],
      for (final iso in others)
        () => _group(
          label(iso),
          countries[iso],
          groups[iso]!,
          provider,
          countries,
        ),
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i](),
    );
  }

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: _muted,
      ),
    ),
  );

  Widget _group(
    String name,
    Country? country,
    List<Landmark> landmarks,
    LandmarksProvider provider,
    Map<String, Country> countries,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 29,
                  clipBehavior: Clip.antiAlias,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0x1F000000)),
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: const Color(0xFFE7EAEF),
                  ),
                  child: country == null
                      ? const Icon(
                          Icons.public_rounded,
                          size: 18,
                          color: _muted,
                        )
                      : CountryFlag.fromCountryCode(country.isoA2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '+${landmarks.length}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _teal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final landmark in landmarks.sortedBy((l) => l.name))
              _row(landmark, provider, countries),
          ],
        ),
      ),
    ),
  );

  Widget _row(
    Landmark landmark,
    LandmarksProvider provider,
    Map<String, Country> countries,
  ) {
    final visited = provider.visitedLandmarks.contains(landmark.name);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showLandmarkDetailsModal(
              context,
              landmark,
              countries: countries,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    landmark.name,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    landmark.attributes.map(landmarkTypeLabel).join(' · '),
                    style: const TextStyle(fontSize: 12.5, color: _muted),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('Visited'),
          isSelected: visited,
          onPressed: () => toggleLandmarkVisited(context, provider, landmark),
          icon: Icon(
            visited
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: visited ? _teal : const Color(0xFFC3C9D4),
          ),
        ),
      ],
    );
  }
}
