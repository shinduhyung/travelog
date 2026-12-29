// lib/screens/state_art_screen.dart
//
// StateDex 나라별 그림 화면. 앱에 든 HTML 한 장(assets/statedex/art/<iso>.html)을 열고
// 방문 기록을 양쪽으로 맞춘다: 그림에서 누르면 SubregionProvider에, 앱에서 바뀌면 그림에.
// 원본과 묶는 법: tool/statedex/art/build.py

import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/country_region_access.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/country_region_access_gate.dart';
import 'package:jidoapp/widgets/native_back_scope.dart';
import 'package:jidoapp/widgets/state_dex/confirm_region_removal.dart';
import 'package:jidoapp/widgets/state_dex/state_detail_sheet.dart';
import 'package:provider/provider.dart';

const _dir = 'assets/statedex/art';

/// 그림 화면 하나를 여는 데 필요한 것.
class StateArt {
  StateArt._(this.html, this.regions, this.info);

  final String html;

  /// 그림 안의 지역 코드 → 앱의 지역.
  final Map<String, AdminRegion> regions;
  final Map<String, StateInfo> info;

  /// 그림이 있는 나라(iso_a2). 앱에 든 그림 목록(index.json)을 그대로 따르므로, 그림을 더하면 단추도 저절로 뜬다.
  static Future<Set<String>> countries() => _countries ??= rootBundle
      .loadString('$_dir/index.json')
      .then((s) => (json.decode(s) as Map).keys.cast<String>().toSet())
      .then((v) {
        count = v.length;
        return v;
      })
      .catchError((Object _) => <String>{});
  static Future<Set<String>>? _countries;

  /// 그림이 있는 나라 수. [countries]를 한 번 읽고 나면 그림 목록과 같다(새해 알림창 문구가 쓴다).
  static int count = 63;

  static Future<StateArt?> load(String iso2) async {
    try {
      final index = json.decode(await rootBundle.loadString('$_dir/index.json')) as Map;
      final codes = Map<String, String>.from(index[iso2] as Map);
      final byKey = {for (final r in await AdminRegionRepository.regionsFor(iso2)) r.stableKey: r};
      final info = await StateDexRepository.infoFor(iso2);
      var html = await rootBundle.loadString('$_dir/${iso2.toLowerCase()}.html', cache: false);
      // WebView initialData has no asset base URL. Preserve CSS and script order.
      for (final name in const ['kit', 'core']) {
        final link = '<link rel="stylesheet" href="$name.css">';
        if (!html.contains(link)) continue;
        final parts = await Future.wait([
          rootBundle.loadString('$_dir/$name.css'),
          rootBundle.loadString('$_dir/$name.js'),
        ]);
        html = html
            .replaceFirst(link, '<style>${parts[0]}</style>')
            .replaceFirst('<script src="$name.js"></script>', '<script>${parts[1]}</script>');
      }
      final font = await rootBundle.loadString('$_dir/figtree.css');
      return StateArt._(
        html.replaceFirst('<!--APP-->', '<!--APP--><style>$font</style>'),
        {for (final e in codes.entries) if (byKey[e.value] != null) e.key: byKey[e.value]!},
        info,
      );
    } catch (e) {
      debugPrint('[StateArt] $iso2: $e');
      return null;
    }
  }

  /// 그림이 읽는 window.SLapp. 뼈대(kit.js·core.js)보다 먼저 있어야 한다.
  String page(Country country, bool Function(AdminRegion) visited) {
    final words = <String, String>{
      for (final w in const ['Close', 'Remove', 'Details', 'Capital', 'Population', 'Area', 'Landmarks']) w: tr(w),
      country.name: tr(country.name),
      for (final r in regions.values)
        if (info[r.stableKey] case final i?) i.displayName: tr(i.displayName),
    };
    // "</script>"가 글자 안에 있어도 끊기지 않게 "<"를 바꿔 쓴다.
    String js(Object o) => json.encode(o).replaceAll('<', r'\u003c');
    return html.replaceFirst('<!--APP-->', '''
<script>(function(){var w=${js(words)};function call(){var a=arguments;
if(window.flutter_inappwebview&&window.flutter_inappwebview.callHandler)window.flutter_inappwebview.callHandler.apply(window.flutter_inappwebview,a)}
window.SLapp={visited:${js([for (final e in regions.entries) if (visited(e.value)) e.key])},
t:function(s){return w[s]||s},visit:function(c,on){call('visit',c,on)},remove:function(c){call('remove',c)},details:function(c){call('details',c)},back:function(){call('back')}}})();</script>''');
  }
}

class StateArtScreen extends StatefulWidget {
  const StateArtScreen({super.key, required this.country, this.focus});
  final Country country;

  /// 처음에 보여 줄 지역 (지역 창에서 열었을 때).
  final AdminRegion? focus;

  static Future<void> open(BuildContext context, Country country, {AdminRegion? focus}) async {
    if (!CountryRegionAccess.isUnlocked(country.isoA2)) return showCountryRegionsPremiumDialog(context, country: country);
    HapticFeedback.selectionClick();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StateArtScreen(country: country, focus: focus)),
    );
  }

  @override
  State<StateArtScreen> createState() => _StateArtScreenState();
}

class _StateArtScreenState extends State<StateArtScreen> {
  late final Future<(StateArt, String)?> _page = StateArt.load(widget.country.isoA2).then((art) {
    if (art == null || !mounted) return null;
    _art = art;
    return (art, art.page(widget.country, _visited));
  });
  late final SubregionProvider _visits = context.read<SubregionProvider>()..addListener(_sync);
  StateArt? _art;
  InAppWebViewController? _web;
  bool _ready = false;
  Color _background = Colors.white;

  bool _visited(AdminRegion r) => _visits.isRegionVisited(widget.country.isoA3, r);

  @override
  void initState() {
    super.initState();
    _visits;
  }

  @override
  void dispose() {
    _visits.removeListener(_sync);
    super.dispose();
  }

  /// 앱의 기록을 그림에 맞춘다. 이미 같은 지역은 그림 쪽에서 그냥 지나간다.
  void _sync() {
    final art = _art;
    if (art == null || !_ready || !mounted) return;
    final now = json.encode({for (final e in art.regions.entries) e.key: _visited(e.value)});
    _web?.evaluateJavascript(source: '(function(v){for(var k in v)SLapi[v[k]?"add":"del"](k)})($now)');
  }

  void _onVisit(String code, bool visited) {
    final region = _art?.regions[code];
    if (region == null || !mounted || _visited(region) == visited) return;
    HapticFeedback.selectionClick();
    _visits.setRegionVisited(widget.country.isoA3, region, visited);
  }

  /// 그림의 Remove. 먼저 묻고, 지우면 그림은 [_sync]가 따라 바꾼다.
  Future<void> _onRemove(String code) async {
    final art = _art;
    final region = art?.regions[code];
    if (region == null || !mounted || !_visited(region)) return;
    final label = tr(art!.info[region.stableKey]?.displayName ?? region.name);
    if (!await confirmRegionRemoval(context, region, label) || !mounted) return;
    HapticFeedback.selectionClick();
    _visits.setRegionVisited(widget.country.isoA3, region, false);
  }

  Future<void> _onDetails(String code) async {
    final art = _art;
    final region = art?.regions[code];
    if (region == null || !mounted) return;
    await showStateDetailSheet(
      context,
      country: widget.country,
      region: region,
      info: art!.info[region.stableKey],
      regionTotal: art.regions.length,
    );
  }

  Future<void> _onLoaded(InAppWebViewController web) async {
    final color = await web.evaluateJavascript(
      source: '(function(){var e=document.querySelector(".bar"),c="";'
          'while(e&&(!c||c==="transparent"||/, 0\\)\$/.test(c))){c=getComputedStyle(e).backgroundColor;e=e.parentElement}return c})()',
    );
    if (!mounted) return;
    final n = RegExp(r'\d+').allMatches('$color').map((m) => int.parse(m[0]!)).toList();
    setState(() {
      if (n.length == 3) _background = Color.fromARGB(255, n[0], n[1], n[2]);
      _ready = true;
    });
    _sync();
    final focus = widget.focus?.stableKey;
    if (focus == null) return;
    for (final e in _art!.regions.entries) {
      if (e.value.stableKey == focus) await web.evaluateJavascript(source: 'SLapi.go(${json.encode(e.key)})');
    }
  }

  /// 열어 둔 채 구독이 끝나면 그림을 치우고 안내를 보여 준다.
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: SubscriptionService.instance,
        builder: (context, _) {
          if (CountryRegionAccess.isUnlocked(widget.country.isoA2)) return _buildArt(context);
          _web = null;
          _ready = false;
          return Scaffold(
            appBar: AppBar(title: Text(tr(widget.country.name), maxLines: 1, overflow: TextOverflow.ellipsis)),
            body: CountryRegionAccessGate(
              countryIsoA2: widget.country.isoA2,
              countryName: widget.country.name,
              builder: (_) => const SizedBox.shrink(),
            ),
          );
        },
      );

  Widget _buildArt(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final accent = widget.country.themeColor ?? Theme.of(context).primaryColor;
    return NativeBackScope(
      child: Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: FutureBuilder<(StateArt, String)?>(
          future: _page,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return Center(child: CircularProgressIndicator(color: accent));
            }
            final page = snap.data;
            if (page == null) {
              return Column(children: [
                const Align(alignment: Alignment.centerLeft, child: BackButton()),
                Expanded(child: Center(child: Text(tr('No regions found')))),
              ]);
            }
            return Stack(children: [
              _webView(page.$2),
              if (!_ready)
                Positioned.fill(
                  child: ColoredBox(
                    color: _background,
                    child: Stack(children: [
                      const BackButton(),
                      Center(child: CircularProgressIndicator(color: accent)),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ),
      ),
    );
  }

  Widget _webView(String html) => InAppWebView(
        initialData: InAppWebViewInitialData(data: html, mimeType: 'text/html', encoding: 'utf-8'),
        gestureRecognizers: const {},
        initialUserScripts: UnmodifiableListView(const []),
        initialSettings: InAppWebViewSettings(
          transparentBackground: true,
          supportZoom: false,
          verticalScrollBarEnabled: false,
          horizontalScrollBarEnabled: false,
          disallowOverScroll: true,
          useShouldOverrideUrlLoading: true,
          // 글자 크기 설정을 크게 한 휴대폰에서도 그림 배치가 어긋나지 않게.
          textZoom: 100,
          useWideViewPort: true,
          loadWithOverviewMode: true,
        ),
        // 앱 안의 그림만 보여 준다. 바깥 주소로는 가지 않는다.
        shouldOverrideUrlLoading: (_, action) async => switch (action.request.url?.scheme) {
          null || 'about' || 'data' => NavigationActionPolicy.ALLOW,
          _ => NavigationActionPolicy.CANCEL,
        },
        onWebViewCreated: (web) {
          _web = web;
          web.addJavaScriptHandler(
            handlerName: 'visit',
            callback: (a) => a.length == 2 && a[1] is bool ? _onVisit('${a[0]}', a[1] as bool) : null,
          );
          web.addJavaScriptHandler(
            handlerName: 'remove',
            callback: (a) {
              if (a.isNotEmpty) unawaited(_onRemove('${a[0]}'));
            },
          );
          web.addJavaScriptHandler(
            handlerName: 'details',
            callback: (a) {
              if (a.isNotEmpty) unawaited(_onDetails('${a[0]}'));
            },
          );
          web.addJavaScriptHandler(handlerName: 'back', callback: (_) => Navigator.of(context).maybePop());
        },
        onLoadStop: (web, _) => _onLoaded(web),
        onRenderProcessGone: (_, __) => mounted ? Navigator.of(context).maybePop() : null,
        onConsoleMessage: (_, m) {
          if (kDebugMode && m.messageLevel == ConsoleMessageLevel.ERROR) debugPrint('[StateArt] ${m.message}');
        },
      );
}
