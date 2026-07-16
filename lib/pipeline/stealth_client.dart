import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../config/secret_vault.dart';

/// HTTP client that wears a real device Chrome User-Agent on every
/// outgoing request. Same UA is later mirrored onto the WebView
/// controller so the config endpoint and the WebView agree.
///
/// Never emits `Dart/…`, `Flutter/…` or `WebView` tokens.
class StealthClient extends http.BaseClient {
  StealthClient();

  final http.Client _inner = http.Client();
  String _ua = 'Mozilla/5.0';

  String get userAgent => _ua;

  /// Populates the UA using device_info_plus. Call once from main() before
  /// building any bridge that hits the network.
  Future<void> assemble() async {
    final String chrome = _fallback(unlockChromeCore(), '149.0.7742.83');
    final String webkit = _fallback(unlockWebKitCore(), '537.36');

    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo info = await plugin.androidInfo;
        final String build =
            info.display.isNotEmpty ? info.display : info.id;
        _ua = 'Mozilla/5.0 (Linux; Android ${info.version.release}; '
            '${info.brand} ${info.model} Build/$build) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo info = await plugin.iosInfo;
        final String os = info.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${info.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      _ua = 'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit';
    }
  }

  static String _fallback(String v, String d) => v.isNotEmpty ? v : d;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

final StealthClient nexusHttp = StealthClient();
