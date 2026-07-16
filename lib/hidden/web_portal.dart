import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../pipeline/alert_center.dart';
import '../pipeline/beacon.dart';
import '../pipeline/net_pulse.dart';
import '../pipeline/nexus_stash.dart';
import '../pipeline/stealth_client.dart';
import 'offline_frame.dart';

/// Immersive full-screen WebView for the gray flow. Forged UA, both
/// orientations, external-scheme handoff, redirect-loop recovery, live
/// connectivity guard, warm push link routing, safe-area/keyboard JS
/// injection, native file-upload chooser via MethodChannel.
///
/// Safe-area contract:
///   - Portrait: top notch respected via `SafeArea(bottom: false)`.
///   - Landscape: side cutout respected on BOTH long edges (see
///     gray_part_pitfalls §14). The WebView must not slide under the
///     camera cutout.
class WebPortal extends StatefulWidget {
  const WebPortal({
    super.key,
    required this.link,
    required this.stash,
    required this.alerts,
    required this.pulse,
  });

  final String link;
  final NexusStash stash;
  final AlertCenter alerts;
  final NetPulse pulse;

  @override
  State<WebPortal> createState() => _WebPortalState();
}

class _WebPortalState extends State<WebPortal> with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _offlineShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  bool _offerReached = false;
  bool _pageHadError = false;
  StreamSubscription<List<ConnectivityResult>>? _pulseSub;
  Timer? _pulseDebounce;

  static const MethodChannel _uploadChannel = MethodChannel('nexus/pick');

  static final RegExp _depositRx = RegExp(
    r'(deposit|cashier|top.?up|replenish|payment|checkout|wallet|пополн|депозит|касс|оплат|внести|платеж)',
    caseSensitive: false,
  );
  static final RegExp _registerRx = RegExp(
    r'(sign.?up|regist|create.?account|onboarding|регистрац|зарегистр)',
    caseSensitive: false,
  );
  static final RegExp _loginRx = RegExp(
    r'(sign.?in|log.?in|log.?on|/auth\b|authoriz|войти|вход|авториз)',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();

    Beacon.screen('web');
    Beacon.event('web_open');

    _forgeController();

    widget.alerts.onLink = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    _pulseSub = widget.pulse.pulses.listen((List<ConnectivityResult> r) {
      final bool allNone = r.isNotEmpty &&
          r.every((ConnectivityResult e) => e == ConnectivityResult.none);
      if (!allNone) {
        _pulseDebounce?.cancel();
        return;
      }
      _pulseDebounce?.cancel();
      _pulseDebounce =
          Timer(const Duration(milliseconds: 700), _showOfflineNow);
    });
  }

  void _enterImmersive() {
    // Hide only the STATUS BAR; keep the nav-bar rendered (transparent).
    //
    // Why NOT immersiveSticky for the WebView:
    //   immersiveSticky hides the nav-bar entirely. Android forces it back
    //   the moment a text field gains focus, which changes the window
    //   height and causes the WebView to instantly re-layout — a visible
    //   jump/jitter. With button navigation the bar is tall (~48 dp) so
    //   the jump is very noticeable in landscape.
    //
    // Fix: SystemUiMode.manual + [SystemUiOverlay.bottom] keeps the nav-bar
    //   *always drawn* (transparent, below the WebView). Its geometry never
    //   changes when the keyboard opens, so there is no layout thrash.
    //   viewPadding.bottom in build() reserves exactly that space, same
    //   as the camera-notch inset is reserved at the top.
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: <SystemUiOverlay>[SystemUiOverlay.bottom],
    );
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.light,
    ));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enterImmersive();
      Beacon.event('web_foreground');
    } else if (state == AppLifecycleState.paused) {
      Beacon.event('web_background');
    }
  }

  void _forgeController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(nexusHttp.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..addJavaScriptChannel(
        'NexusInsight',
        onMessageReceived: (JavaScriptMessage m) => _onWebSignal(m.message),
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          _pageHadError = false;
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _neutraliseSafeArea();
          _wireKeyboardScroll();
          _installInsightProbe();
          _trackWebPage(url);
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          _pageHadError = true;
          final String desc = err.description.toLowerCase();
          final bool loop = desc.contains('too_many_redirects') ||
              desc.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;

          final String reason = _classifyError(err);
          final String failed = _lastMainFrame ?? widget.link;
          final String host = Uri.tryParse(failed)?.host ?? '';
          Beacon.event('web_error');
          Beacon.tag('web_error_reason', reason);
          Beacon.tag(
              'web_last_error', '${err.errorCode}:${err.description}');
          if (host.isNotEmpty) Beacon.tag('web_error_host', host);
          if (!_offerReached) {
            Beacon.event('web_offer_unreachable');
            Beacon.tag('offer_reached', 'false');
            Beacon.tag('offer_unreachable_reason', reason);
          } else {
            Beacon.event('web_error_after_load');
          }

          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          // Immediately cover the WebView's native error page.
          if (mounted) setState(() => _spinner = true);

          final bool isDnsOrDisc = desc.contains('name_not_resolved') ||
              desc.contains('err_name_not_resolved') ||
              desc.contains('internet_disconnected') ||
              desc.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21;
          if (isDnsOrDisc) {
            _showOfflineNow();
          } else {
            _showOfflineAfterProbe();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inApp = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inApp.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          Beacon.event('web_external');
          Beacon.tag('web_external_scheme', uri.scheme);
          _handOffExternal(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.link));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController controller =
        _web.platform as AndroidWebViewController;

    controller.setMediaPlaybackRequiresUserGesture(false);
    controller.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );
    controller.setOnShowFileSelector(_pickFiles);

    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(controller, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _uploadChannel
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _handOffExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _showOfflineAfterProbe() async {
    if (_offlineShown) return;
    final bool alive = await widget.pulse.probeAlive();
    if (alive) return;
    _showOfflineNow();
  }

  void _showOfflineNow() {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    final String resume = _lastMainFrame ?? widget.link;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineFrame(
          onRetryBuild: (_) => WebPortal(
            link: resume,
            stash: widget.stash,
            alerts: widget.alerts,
            pulse: widget.pulse,
          ),
        ),
      ),
    );
  }

  void _wireKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if (window.__rtKbFix) return; window.__rtKbFix = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  // Neutralises the SITE'S OWN safe-area CSS variables (--sat / --sab /
  // --safe-*-inset-*), plus the small top-spacer classes used by common
  // Nuxt/Vue templates. Explicitly does NOT touch html/body/#app/#root
  // horizontal padding — see webview_safe_area_injection.mdc.
  void _neutraliseSafeArea() {
    _web.runJavaScript(r'''
(function(){
  if(window.__rtSa) return; window.__rtSa=true;
  var ID='__rt_sa';
  var CSS=':root{--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){ if(!window.visualViewport) return false; return window.visualViewport.height<window.innerHeight*0.75; }
  function apply(){
    if(kbOpen()) return;
    var head=document.head||document.documentElement; if(!head) return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn]; history[fn]=function(){var r=o.apply(this,arguments); setTimeout(apply,80); setTimeout(apply,400); return r;};
  });
  window.addEventListener('popstate',function(){setTimeout(apply,80);});
  setInterval(apply,2500);
})();
''');
  }

  void _trackWebPage(String url) {
    final Uri? uri = Uri.tryParse(url);
    final String label = uri == null ? url : '${uri.host}${uri.path}';
    Beacon.screenLabel('web:$label');
    Beacon.event('web_page');
    Beacon.tag('web_last_url', url);
    if (!_offerReached && !_pageHadError) {
      _offerReached = true;
      Beacon.event('web_offer_reached');
      Beacon.tag('offer_reached', 'true');
      if (uri?.host != null) Beacon.tag('offer_host', uri!.host);
    }
    if (_depositRx.hasMatch(url)) {
      Beacon.event('web_cashier_page');
      Beacon.tag('reached_cashier', 'true');
    }
    _trackAuthPage(url);
  }

  void _trackAuthPage(String url) {
    if (_registerRx.hasMatch(url)) {
      Beacon.event('web_register_page');
      Beacon.tag('reached_register', 'true');
    } else if (_loginRx.hasMatch(url)) {
      Beacon.event('web_login_page');
      Beacon.tag('reached_login', 'true');
    }
  }

  static String _classifyError(WebResourceError err) {
    final String d = err.description.toLowerCase();
    final int c = err.errorCode;
    if (d.contains('connection_refused') ||
        d.contains('connection refused')) {
      return 'connection_refused';
    }
    if (d.contains('too_many_redirects') ||
        d.contains('too many redirects')) {
      return 'redirect_loop';
    }
    if (d.contains('name_not_resolved') ||
        d.contains('address_unreachable') ||
        d.contains('unknownhost') ||
        c == -2) {
      return 'dns_unresolved';
    }
    if (d.contains('timed out') || d.contains('timeout') || c == -8) {
      return 'timeout';
    }
    if (d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        c == -6) {
      return 'no_network';
    }
    if (d.contains('connection_reset')) return 'connection_reset';
    if (d.contains('connection_closed') || d.contains('empty_response')) {
      return 'connection_closed';
    }
    if (d.contains('ssl') || d.contains('cert') || c == -11) {
      return 'ssl_error';
    }
    if (d.contains('blocked')) return 'blocked';
    return 'other';
  }

  void _installInsightProbe() {
    _web.runJavaScript(r'''
(function(){
  if (window.__nexusProbe) return; window.__nexusProbe = true;
  function send(t){ try { NexusInsight.postMessage(t); } catch(e){} }
  var DEP=/(deposit|cashier|top.?up|add funds|replenish|payment|pay now|checkout|withdraw|пополн|депозит|касс|оплат|внести|вывод|платеж)/i;
  var REG=/(sign.?up|regist|create.?account|регистрац|зарегистр)/i;
  var LOG=/(sign.?in|log.?in|log.?on|войти|вход|авториз)/i;
  var lastPath='';
  function reportPath(){ var p=location.pathname+location.search; if(p!==lastPath){ lastPath=p; send('path:'+p);} }
  reportPath();
  ['pushState','replaceState'].forEach(function(fn){ var o=history[fn]; history[fn]=function(){ var r=o.apply(this,arguments); setTimeout(reportPath,60); return r; }; });
  window.addEventListener('popstate',function(){ setTimeout(reportPath,60); });
  document.addEventListener('click',function(e){
    try{ var el=e.target;
      for(var i=0;i<4&&el;i++){
        var t=((el.innerText||el.value||(el.getAttribute&&el.getAttribute('aria-label'))||'')+'').trim();
        if(t){ if(DEP.test(t)){send('deposit_click:'+t.slice(0,60));return;}
               if(REG.test(t)){send('register_click:'+t.slice(0,60));return;}
               if(LOG.test(t)){send('login_click:'+t.slice(0,60));return;} }
        el=el.parentElement;
      }
    }catch(x){}
  },true);
  document.addEventListener('submit',function(e){
    try{ var f=e.target;
      var pw=f.querySelectorAll?f.querySelectorAll('input[type="password"]'):[];
      var blob=((f.innerText||'')+' '+(f.getAttribute('action')||'')+' '+(f.className||''));
      var confirm=f.querySelector&&(f.querySelector('input[name*="confirm" i]')||f.querySelector('input[name*="repeat" i]'));
      if(pw&&pw.length>=2){send('auth_submit:register');return;}
      if(pw&&pw.length===1){ send('auth_submit:'+((confirm||REG.test(blob))?'register':'login')); return; }
      if(REG.test(blob)){send('auth_submit:register');return;}
      if(LOG.test(blob)){send('auth_submit:login');return;}
      send('form_submit');
    }catch(x){ send('form_submit'); }
  },true);
})();
''');
  }

  void _onWebSignal(String raw) {
    final int i = raw.indexOf(':');
    final String type = i < 0 ? raw : raw.substring(0, i);
    final String data = i < 0 ? '' : raw.substring(i + 1);
    switch (type) {
      case 'path':
        Beacon.event('web_spa_route');
        Beacon.tag('web_last_path', data);
        if (_depositRx.hasMatch(data)) {
          Beacon.event('web_cashier_page');
          Beacon.tag('reached_cashier', 'true');
        }
        _trackAuthPage(data);
        break;
      case 'deposit_click':
        Beacon.event('web_deposit_click');
        Beacon.tag('deposit_intent', 'true');
        if (data.isNotEmpty) Beacon.tag('deposit_label', data);
        break;
      case 'register_click':
        Beacon.event('web_register_click');
        Beacon.tag('register_intent', 'true');
        break;
      case 'login_click':
        Beacon.event('web_login_click');
        Beacon.tag('login_intent', 'true');
        break;
      case 'auth_submit':
        if (data == 'register') {
          Beacon.event('web_register_submit');
          Beacon.tag('attempted_register', 'true');
        } else {
          Beacon.event('web_login_submit');
          Beacon.tag('attempted_login', 'true');
        }
        break;
      case 'form_submit':
        Beacon.event('web_form_submit');
        break;
    }
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseSub?.cancel();
    _pulseDebounce?.cancel();
    widget.alerts.onLink = null;
    // Restore full system UI when leaving the WebView.
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // viewPadding — raw system-panel insets, IGNORING the keyboard.
    //
    // This is intentional:
    //   • top    = camera notch / status-bar height → keeps WebView below notch
    //   • bottom = nav-bar height (button or gesture strip)
    //   • left/right = cutout insets in landscape
    //
    // Because viewPadding does NOT shrink when the OSK opens, this padding
    // is geometrically stable: the WebView never resizes when the keyboard
    // appears, so there is no layout jump.
    //
    // (We hide the status bar via setEnabledSystemUIMode, so viewPadding.top
    //  is normally 0 or just the cutout depth once immersive kicks in.
    //  The nav-bar is kept visible/transparent, so viewPadding.bottom equals
    //  the bar height and the WebView never slides under it.)
    final EdgeInsets vp = MediaQuery.viewPaddingOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Padding(
          padding: vp,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              WebViewWidget(controller: _web),
              if (_spinner)
                const ColoredBox(
                  color: Color(0x80000000),
                  child: Center(
                    child: CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Color(0xFFFFC94D)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
