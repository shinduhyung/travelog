// 비구독자에게 보이는 주·도(StateDex) 잠금 안내: 나라를 눌렀을 때의 창과 화면 안의 작은 카드.
// 나라 수·그림 지도 수는 앱에 든 자료에서 센다. 자료를 더하면 숫자도 따라 바뀐다.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/screens/state_art_screen.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/country_region_access.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/state_dex/state_dex_theme.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';

const kRegionLockColor = Color(0xFF17877F);
const _ink = Color(0xFF1F2933);
const _grey = Color(0xFF5B6B75);

/// "26 regions", "47 counties", "1 region"
String regionCountLabel(List<AdminRegion> regions) {
  if (regions.length == 1) return '1 region';
  return '${regions.length} ${regionsWord(regions).toLowerCase()}';
}

/// What the regions of a country are called: "Prefectures", "Counties". Other
/// languages say "Regions": one word cannot fit the counties of every country.
String regionsWord(List<AdminRegion> regions) => AppLocale.instance.isEnglish
    ? StateDexRepository.pluralType(StateDexRepository.dominantType(regions))
    : 'Regions';

Future<void> _subscribe(BuildContext context) => SubscriptionSheet.show(context, triggerContext: 'country_regions');

/// [country]를 주면 그 나라의 그림과 지역 수를, 없으면 전체 안내를 보여 준다.
Future<void> showCountryRegionsPremiumDialog(BuildContext context, {Country? country}) async {
  final upgrade = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _RegionsLockedSheet(country: country),
  );
  if (upgrade == true && context.mounted) await _subscribe(context);
}

class _RegionsLockedSheet extends StatefulWidget {
  const _RegionsLockedSheet({this.country});
  final Country? country;

  @override
  State<_RegionsLockedSheet> createState() => _RegionsLockedSheetState();
}

class _RegionsLockedSheetState extends State<_RegionsLockedSheet> {
  Set<String> _art = const {};
  List<AdminRegion> _regions = const [];

  @override
  void initState() {
    super.initState();
    StateArt.countries().then((v) {
      if (mounted) setState(() => _art = v);
    });
    final country = widget.country;
    if (country == null) return;
    AdminRegionRepository.regionsFor(country.isoA2).then((v) {
      if (mounted) setState(() => _regions = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final country = widget.country;
    final hasArt = country != null && _art.contains(country.isoA2.toUpperCase());
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 8 + MediaQuery.paddingOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(
          child: Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
          ),
        ),
        if (country != null) ...[
          _picture(country, hasArt),
          const SizedBox(height: 16),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (country != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: CachedNetworkImage(
                imageUrl: 'https://flagcdn.com/w160/${country.isoA2.toLowerCase()}.png',
                width: 36,
                height: 24,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const Icon(Icons.flag_outlined, color: _grey),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(country == null ? tr('Unlock every country') : tr(country.name),
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: _ink, height: 1.2)),
          ),
          if (_regions.isNotEmpty) ...[
            const SizedBox(width: 12),
            Text(tr(regionCountLabel(_regions)),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _grey)),
          ],
        ]),
        const SizedBox(height: 8),
        Text(
          hasArt
              ? tr('Mark the regions you have been to and watch the ${country.name} Art Map fill with color.')
              : tr('Mark the regions you have been to, with their cities, landmarks and visit records.'),
          style: const TextStyle(fontSize: 15.5, height: 1.4, color: _grey),
        ),
        const SizedBox(height: 14),
        _point(tr('All ${StateDexRepository.supportedCountries.length} countries and territories')),
        if (_art.isNotEmpty) _point(tr('All ${_art.length} Art Maps')),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kRegionLockColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Go Premium'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Not now'), style: const TextStyle(color: _grey, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }

  Widget _point(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_circle_rounded, size: 20, color: kRegionLockColor),
          const SizedBox(width: 9),
          Expanded(
              child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _ink))),
        ]),
      );

  /// 그림 지도가 있으면 미리 흐려 둔 작은 그림(tool/statedex/lock/thumbs.py), 없으면 색 없는 지도.
  Widget _picture(Country country, bool hasArt) {
    final outline = Padding(
      padding: const EdgeInsets.all(12),
      child: LockedRegionsOutline(countryIsoA2: country.isoA2, regions: _regions),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 230,
        width: double.infinity,
        child: ColoredBox(
          color: const Color(0xFFF0F4F6),
          child: Stack(fit: StackFit.expand, children: [
            if (hasArt)
              Image.asset(
                'assets/statedex/lock/${country.isoA2.toLowerCase()}.jpg',
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => outline,
              )
            else
              outline,
            Center(
              child: Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(color: Color(0xD914252C), shape: BoxShape.circle),
                child: const Icon(Icons.lock_rounded, color: Colors.white, size: 27),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 색도 이름도 없는 지역 경계.
class LockedRegionsOutline extends StatelessWidget {
  const LockedRegionsOutline({super.key, required this.countryIsoA2, required this.regions});
  final String countryIsoA2;
  final List<AdminRegion> regions;

  @override
  Widget build(BuildContext context) {
    final bounds = regions.isEmpty ? null : AdminRegionRepository.fitBoundsFor(countryIsoA2, regions);
    return RegionSilhouette(
      // 멀리 떨어진 섬 때문에 본토가 점처럼 작아지지 않게, 지도 화면과 같은 범위만 그린다.
      outlines: [
        for (final r in regions)
          for (final ring in regionOutlines(r))
            if (ring.isNotEmpty && (bounds == null || bounds.contains(ring.first))) ring,
      ],
      fill: const Color(0xFFCDD6DE),
    );
  }
}

/// 화면 안에 들어가는 작은 안내 카드.
class _RegionsLockedCard extends StatefulWidget {
  const _RegionsLockedCard({required this.countryIsoA2, this.countryName});
  final String countryIsoA2;
  final String? countryName;

  @override
  State<_RegionsLockedCard> createState() => _RegionsLockedCardState();
}

class _RegionsLockedCardState extends State<_RegionsLockedCard> {
  bool _hasArt = false;
  List<AdminRegion> _regions = const [];

  @override
  void initState() {
    super.initState();
    StateArt.countries().then((v) {
      if (mounted) setState(() => _hasArt = v.contains(widget.countryIsoA2.toUpperCase()));
    });
    AdminRegionRepository.regionsFor(widget.countryIsoA2).then((v) {
      if (mounted) setState(() => _regions = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.countryName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFFEEF6F5), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        SizedBox(
          width: 92,
          height: 112,
          child: Stack(fit: StackFit.expand, children: [
            LockedRegionsOutline(countryIsoA2: widget.countryIsoA2, regions: _regions),
            const Center(child: Icon(Icons.lock_rounded, color: _ink, size: 24)),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name == null ? tr('Unlock these regions') : tr('Unlock the regions of $name'),
                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: _ink, height: 1.25)),
            const SizedBox(height: 4),
            Text(_hasArt ? tr('Included in Premium, together with the Art Map.') : tr('Included in Premium.'),
                style: const TextStyle(fontSize: 14, height: 1.4, color: _grey)),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kRegionLockColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              onPressed: () => _subscribe(context),
              child: Text(tr('Go Premium'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Rechecks entitlement while mounted, including after purchase or expiry.
/// Locked content is built lazily so region maps and controls never leak.
class CountryRegionAccessGate extends StatelessWidget {
  final String countryIsoA2;
  final String? countryName;

  /// 잠겼을 때 안내 카드 위에 놓는 제목.
  final Widget? lockedHeader;
  final WidgetBuilder builder;

  const CountryRegionAccessGate({
    super.key,
    required this.countryIsoA2,
    this.countryName,
    this.lockedHeader,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: SubscriptionService.instance,
    builder: (context, _) {
      if (CountryRegionAccess.isUnlocked(countryIsoA2)) return builder(context);
      final card = _RegionsLockedCard(countryIsoA2: countryIsoA2, countryName: countryName);
      if (lockedHeader != null) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          lockedHeader!,
          card,
          const SizedBox(height: 16),
        ]);
      }
      return SingleChildScrollView(padding: const EdgeInsets.all(16), child: card);
    },
  );
}
