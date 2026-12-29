// lib/screens/city_map_gallery_screen.dart
//
// 도시 메뉴의 디자인 단추: 간 도시를 여러 지도에 얹어 구경하고 그림으로 공유만 한다.
// 도시 지도 화면 안에서 고르는 디자인(CityLook, cityLookPrefKey)과는 목록도 저장도 따로다.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/city_looks.dart';
import 'package:jidoapp/widgets/drawn_globes.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:jidoapp/widgets/themed_map_view.dart';
import 'package:jidoapp/widgets/visited_globe.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// 도시 메뉴에서: 고르는 창을 열고, 고르면 구경하는 화면으로.
Future<void> openCityMapGallery(BuildContext context) => showMapThemePicker(
  context,
  shelf: MapThemeShelf.cities,
  selected: null,
  onSelected: (theme) {
    if (!context.mounted || theme == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => CityMapGalleryScreen(theme: theme)));
  },
);

/// 지도마다 도시를 찍는 색. 불빛과 스티커 지구본은 도시를 스스로 그린다.
Color? cityPinColor(DrawnLook look) => switch (look) {
  DrawnLook.lights || DrawnLook.stickers => null,
  DrawnLook.neon => const Color(0xFF3DE8FF),
  DrawnLook.slate || DrawnLook.night || DrawnLook.sunrise => const Color(0xFFFF6B4A),
  DrawnLook.earth => const Color(0xFFFFC94D),
  DrawnLook.mono => const Color(0xFF181405),
  DrawnLook.dots => const Color(0xFF16202E),
  DrawnLook.blueprint => const Color(0xFFFFB703),
  DrawnLook.paper || DrawnLook.antique => const Color(0xFF3B2A17),
  DrawnLook.foil || DrawnLook.raised => const Color(0xFFD1495B),
  _ => const Color(0xFFE0432F),
};

class CityMapGalleryScreen extends StatefulWidget {
  const CityMapGalleryScreen({super.key, required this.theme});

  final MapTheme theme;

  @override
  State<CityMapGalleryScreen> createState() => _CityMapGalleryScreenState();
}

class _CityMapGalleryScreenState extends State<CityMapGalleryScreen> {
  late MapTheme _theme = widget.theme;
  final _flat = GlobalKey<DrawnWorldMapState>();
  final _globe = GlobalKey<VisitedGlobeState>();
  bool _sharing = false, _backOpenedPicker = false;

  Future<void> _share(int cities, int countries) async {
    if (_sharing) return;
    final box = context.findRenderObject() as RenderBox?;
    setState(() => _sharing = true);
    try {
      final card = ShareCard(
        kicker: tr('My travel map'),
        title: tr(_theme.name),
        done: cities,
        total: 0,
        note: tr('cities in {0} countries').replaceAll('{0}', '$countries'),
        style: ShareStyle.of(_theme.id, old: false),
      );
      final png = _theme.isGlobe ? await _globe.currentState?.exportPng(card) : await _flat.currentState?.exportPng(card);
      if (png == null) return;
      final dir = await getTemporaryDirectory();
      final file = await File('${dir.path}/travelog_cities_${_theme.id}.png').writeAsBytes(png);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '${tr(_theme.name)} · Travelog',
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (e) {
      debugPrint('City map share failed: $e');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<CityProvider>(), countries = context.watch<CountryProvider>();
    final look = _theme.look!, color = cityPinColor(look), pad = MediaQuery.paddingOf(context);
    // 큰 도시가 위에 오도록.
    final been = <City>[for (final c in provider.allCities) if (provider.isVisited(c.name)) c]
      ..sort((a, b) => b.population.compareTo(a.population));
    final visited = {for (final c in been) ?countries.countriesByIso[c.countryIsoA2]?.isoA3};
    final pins = [if (color != null) for (final c in been) CityPin(c, color: color, size: 2.6)];

    return PopScope(
      // 뒤로: 고르는 창으로. 거기서 닫고 한 번 더 뒤로면 메뉴로 나간다.
      canPop: _backOpenedPicker,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _backOpenedPicker = true;
        showMapThemePicker(context, shelf: MapThemeShelf.cities, selected: _theme, onSelected: (theme) {
          _backOpenedPicker = false;
          if (theme != null) setState(() => _theme = theme);
        }).whenComplete(() {
          if (mounted) setState(() {});
        });
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: look.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: look.sea,
          body: Stack(children: [
            Positioned.fill(
              child: look.globe
                  ? VisitedGlobe(
                      key: _globe,
                      countries: countries.allCountries,
                      visited: visited,
                      look: look,
                      cities: [for (final c in been) GlobeCity(c.name, c.latitude, c.longitude)],
                      centre: been.isEmpty ? null : (been.first.latitude, been.first.longitude),
                      pins: pins,
                      city: CityLook.clean,
                      dress: PinDress.dots,
                      overlayPadding: EdgeInsets.only(top: pad.top + 64, bottom: pad.bottom + 90),
                    )
                  : DrawnWorldMap(key: _flat, look: look, countries: countries.allCountries, visited: visited, pins: pins),
            ),
            Positioned(
              top: pad.top + 8,
              left: 12,
              right: 12,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _button(Icons.arrow_back_rounded, tr('Back'), () => Navigator.maybePop(context)),
                _button(Icons.ios_share_rounded, tr('Share'), () => _share(been.length, visited.length)),
              ]),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: pad.bottom + 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(18)),
                  child: Text(
                    '${been.length} ${tr('cities in {0} countries').replaceAll('{0}', '${visited.length}')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF16202E)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _button(IconData icon, String label, VoidCallback onTap) => Material(
    color: const Color(0xF2FFFFFF),
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: IconButton(
      tooltip: label,
      onPressed: onTap,
      icon: _sharing && icon == Icons.ios_share_rounded
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal))
          : Icon(icon, color: const Color(0xFF16202E)),
    ),
  );
}
