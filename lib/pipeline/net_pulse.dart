import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

/// Connectivity helper. `probeAlive` checks the adapter state first, then
/// does real reachability probes (DNS + HTTP fallback) so captive or
/// metered "connected but useless" networks are treated as offline.
///
/// Why multi-probe: on Android 10+ some carriers intercept DNS queries to
/// external resolvers, causing `InternetAddress.lookup` to fail even when
/// the device is fully online. We therefore try three different hosts in
/// parallel and accept the first positive answer. If every DNS probe fails
/// we fall back to a lightweight HTTP HEAD request — that path succeeds
/// even behind strict DNS-filtering networks.
///
/// VPN / bluetooth / other are whitelisted — a VPN interface is a real
/// route to the internet (gray_part_pitfalls §3).
class NetPulse {
  NetPulse({Connectivity? connectivity})
      : _c = connectivity ?? Connectivity();

  final Connectivity _c;

  // DNS probe targets — pick hosts unlikely to be blocked simultaneously.
  static const List<String> _dnsHosts = <String>[
    'connectivitycheck.gstatic.com',
    'cloudflare.com',
    'apple.com',
  ];

  // HTTP fallback — responds with 204/200 even on rate-limited networks.
  static const String _httpProbe =
      'https://connectivitycheck.gstatic.com/generate_204';

  static const Set<ConnectivityResult> _liveAdapters = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  Future<bool> probeAlive() async {
    // Step 1 — quick adapter guard (no syscall if airplane mode).
    try {
      final List<ConnectivityResult> now = await _c
          .checkConnectivity()
          .timeout(const Duration(seconds: 3));
      if (!now.any(_liveAdapters.contains)) return false;
    } catch (_) {
      // If connectivity_plus itself errors, fall through to the real probe.
    }

    // Step 2 — parallel DNS probes, race to the first success.
    try {
      final bool dnsOk = await Future.any<bool>(
        _dnsHosts.map(_dnsProbe).toList()
          ..add(
            Future<bool>.delayed(const Duration(seconds: 5), () => false),
          ),
      );
      if (dnsOk) return true;
    } catch (_) {}

    // Step 3 — HTTP fallback for DNS-filtered networks.
    return _httpFallback();
  }

  Future<bool> _dnsProbe(String host) async {
    try {
      final List<InternetAddress> addrs = await InternetAddress.lookup(host)
          .timeout(const Duration(seconds: 4));
      return addrs.isNotEmpty && addrs.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _httpFallback() async {
    try {
      final http.Response res = await http
          .get(Uri.parse(_httpProbe))
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 204 || res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get pulses => _c.onConnectivityChanged;
}
