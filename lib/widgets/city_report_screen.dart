import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:jidoapp/services/affiliate_click.dart';
import 'package:jidoapp/services/screen_tracking.dart';

/// 앱에 들어 있는 도시 여행 리포트 (tool/city_travel/export_app_reports.py 가 만든 assets/city_reports).
class CityReports {
  static Map<String, String>? _index;

  static Future<Map<String, String>> _load() async {
    if (_index != null) return _index!;
    try {
      final raw = json.decode(await rootBundle.loadString('assets/city_reports/index.json')) as Map;
      _index = {for (final e in raw.entries) '${e.key}': '${e.value}'};
    } catch (_) {
      _index = {};
    }
    return _index!;
  }

  /// 이 도시의 리포트가 있는지
  static Future<bool> has(String city) async => (await _load()).containsKey(city);

  /// 리포트 HTML (압축을 풀어서). 없으면 null.
  static Future<String?> html(String city) async {
    final slug = (await _load())[city];
    if (slug == null) return null;
    try {
      final data = await rootBundle.load('assets/city_reports/$slug.html.gz');
      return utf8.decode(GZipCodec().decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)));
    } catch (_) {
      return null;
    }
  }
}

/// 도시 리포트를 앱 화면으로 연다.
/// [fromInfo]: opened from that city's Info sheet, so "Info" just goes back to it.
void openCityReport(BuildContext context, String city, {bool fromInfo = false}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CityReportScreen(city: city, fromInfo: fromInfo)));
}

/// 목차(Getting in · Landmarks · Plans ...) 바를 스크롤에 맞춘다:
/// 지금 화면에 열려 있는 구역의 칩만 색이 칠해지고, 그 칩이 보이도록 바가 옆으로 따라간다.
const _tocSyncScript = r"""
(function () {
  var nav = document.querySelector('nav.toc');
  if (!nav) return;
  var style = document.createElement('style');
  style.textContent = '.toc a{transition:background .2s,color .2s,border-color .2s}' +
    '.toc a.hl{background:var(--accent);border-color:var(--accent);color:var(--accent-ink)}';
  document.head.appendChild(style);
  var items = [].slice.call(nav.querySelectorAll('a[href^="#"]')).map(function (a) {
    a.classList.remove('hl');
    return { a: a, el: document.getElementById(a.getAttribute('href').slice(1)) };
  }).filter(function (x) { return x.el; });
  var active = null;
  function pick() {
    var line = nav.offsetHeight + 28;
    var cur = null;
    for (var i = 0; i < items.length; i++) {
      if (items[i].el.getBoundingClientRect().top <= line) cur = items[i];
    }
    var atEnd = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 4;
    if (atEnd && items.length) cur = items[items.length - 1];
    return cur;
  }
  function update() {
    var cur = pick();
    if (cur === active) return;
    if (active) active.a.classList.remove('hl');
    active = cur;
    if (!active) return;
    active.a.classList.add('hl');
    var left = active.a.offsetLeft - (nav.clientWidth - active.a.offsetWidth) / 2;
    nav.scrollTo({ left: Math.max(0, left), behavior: 'smooth' });
  }
  var ticking = false;
  window.addEventListener('scroll', function () {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(function () { ticking = false; update(); });
  }, { passive: true });
  update();
})();
""";

/// Tells the app which links were on screen: at least half visible for one second.
/// The eSIM plan list lives in an iframe, and the hotel and plan lists are redrawn when a
/// filter changes, so new links are picked up as they appear.
const _linksSeenScript = r"""
(function () {
  if (!window.IntersectionObserver) return;
  var timers = new Map(), done = {}, watched = new WeakSet();
  function report(url) {
    if (done[url]) return;
    done[url] = true;
    window.flutter_inappwebview.callHandler('linkSeen', url);
  }
  var io = new IntersectionObserver(function (entries) {
    entries.forEach(function (e) {
      var a = e.target;
      clearTimeout(timers.get(a));
      timers.delete(a);
      if (!e.isIntersecting || e.intersectionRatio < 0.5) return;
      timers.set(a, setTimeout(function () {
        timers.delete(a);
        if (a.isConnected && document.visibilityState === 'visible') report(a.href);
      }, 1000));
    });
  }, { threshold: [0, 0.5] });
  function scan(doc) {
    [].forEach.call(doc.querySelectorAll('a[href^="http"]'), function (a) {
      if (watched.has(a)) return;
      watched.add(a);
      io.observe(a);
    });
  }
  function watch(doc) {
    if (!doc || !doc.body || watched.has(doc)) return;
    watched.add(doc);
    var queued = false;
    new MutationObserver(function () {
      if (queued) return;
      queued = true;
      setTimeout(function () { queued = false; scan(doc); }, 200);
    }).observe(doc.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['href'] });
    scan(doc);
  }
  watch(document);
  [].forEach.call(document.querySelectorAll('iframe'), function (f) {
    function go() { try { watch(f.contentDocument); } catch (e) {} }
    f.addEventListener('load', go);
    go();
  });
})();
""";

class CityReportScreen extends StatefulWidget {
  const CityReportScreen({super.key, required this.city, this.fromInfo = false});

  final String city;
  final bool fromInfo;

  @override
  State<CityReportScreen> createState() => _CityReportScreenState();
}

class _CityReportScreenState extends State<CityReportScreen> {
  late final Future<String?> _html = CityReports.html(widget.city);
  late final AffiliateViews _views;

  @override
  void initState() {
    super.initState();
    _views = AffiliateViews(city: widget.city, source: 'city_report');
    unawaited(_logCityView());
  }

  @override
  void dispose() {
    _views.dispose();
    super.dispose();
  }

  /// Counts which city guide was opened. GA4 shows these values as its built-in
  /// "Content type" / "Content ID" dimensions, so nothing needs registering there.
  Future<void> _logCityView() async {
    if (!ScreenTracking.enabled) return;
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: 'select_content',
        parameters: {'content_type': 'city_report', 'content_id': widget.city},
      );
    } catch (_) {} // Analytics must never break the guide.
  }

  Future<void> _external(WebUri? uri) async {
    if (uri == null) return;
    final u = Uri.parse(uri.toString());
    if (u.scheme == 'http' || u.scheme == 'https' || u.scheme == 'mailto') {
      final opened = await launchUrl(u, mode: LaunchMode.externalApplication);
      if (opened) AffiliateClick.log(u, city: widget.city, source: 'city_report');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          Expanded(child: _body()),
        ]),
      ),
    );
  }

  Widget _body() {
    return FutureBuilder<String?>(
        future: _html,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final html = snap.data;
          if (html == null) {
            return Center(child: Text(tr('Could not load this guide.')));
          }
          return InAppWebView(
            initialData: InAppWebViewInitialData(data: html, baseUrl: WebUri('https://travelogapp.uk/'), mimeType: 'text/html', encoding: 'utf-8'),
            initialUserScripts: UnmodifiableListView([
              UserScript(source: _tocSyncScript, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END, forMainFrameOnly: true),
              UserScript(source: _linksSeenScript, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END, forMainFrameOnly: true),
            ]),
            onWebViewCreated: (controller) => controller.addJavaScriptHandler(
              handlerName: 'linkSeen',
              callback: (args) {
                if (args.isNotEmpty && args.first is String) _views.seen(args.first as String);
              },
            ),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              useShouldOverrideUrlLoading: true,
              supportMultipleWindows: true,
              javaScriptCanOpenWindowsAutomatically: true,
              mediaPlaybackRequiresUserGesture: true,
            ),
            // 예약/제휴 링크는 앱 밖(브라우저)에서 연다. 같은 페이지 안의 목차 이동은 그대로 둔다.
            shouldOverrideUrlLoading: (controller, action) async {
              final uri = action.request.url;
              if (uri == null || uri.host == 'travelogapp.uk' || uri.scheme == 'about' || uri.scheme == 'data') {
                return NavigationActionPolicy.ALLOW;
              }
              await _external(uri);
              return NavigationActionPolicy.CANCEL;
            },
            onCreateWindow: (controller, action) async {
              await _external(action.request.url);
              return false;
            },
          );
        },
    );
  }
}
