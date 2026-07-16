import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/route_mode.dart';

/// Persistence facade — plain flags in SharedPreferences, sensitive URLs
/// in encrypted secure storage. Key names are intentionally opaque so a
/// prefs dump does not disclose intent.
class NexusStash {
  NexusStash({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  static const String _kRouteMode = 'rt_route_v1';
  static const String _kSavedLink = 'rt_bucket_lnk';
  static const String _kLinkTtl = 'rt_bucket_ttl';
  static const String _kAlertUntil = 'rt_alert_wait';
  static const String _kAlertGranted = 'rt_alert_ok';
  static const String _kAlertOsBlocked = 'rt_alert_os';
  static const String _kPendingLink = 'rt_defer_lnk';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> heat() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Route mode ──
  RouteMode readRoute() => RouteMode.decode(_prefs.getString(_kRouteMode));

  Future<void> writeRoute(RouteMode mode) =>
      _prefs.setString(_kRouteMode, mode.encode());

  // ── Cached content link ──
  Future<String?> readSavedLink() => _secure.read(key: _kSavedLink);

  Future<void> writeSavedLink(String link) =>
      _secure.write(key: _kSavedLink, value: link);

  int? readLinkTtl() => _prefs.getInt(_kLinkTtl);

  Future<void> writeLinkTtl(int unixSeconds) =>
      _prefs.setInt(_kLinkTtl, unixSeconds);

  bool isLinkExpired() {
    final int? ttl = readLinkTtl();
    if (ttl == null) return true;
    return _seconds() >= ttl;
  }

  // ── Push permission ──
  bool isAlertGranted() => _prefs.getBool(_kAlertGranted) ?? false;

  Future<void> writeAlertGranted(bool value) =>
      _prefs.setBool(_kAlertGranted, value);

  bool isAlertOsBlocked() => _prefs.getBool(_kAlertOsBlocked) ?? false;

  Future<void> writeAlertOsBlocked() =>
      _prefs.setBool(_kAlertOsBlocked, true);

  int? readAlertCooldown() => _prefs.getInt(_kAlertUntil);

  Future<void> writeAlertCooldown(int unixSeconds) =>
      _prefs.setInt(_kAlertUntil, unixSeconds);

  bool shouldOfferAlertOptIn() {
    if (isAlertGranted()) return false;
    if (isAlertOsBlocked()) return false;
    final int? until = readAlertCooldown();
    if (until == null) return true;
    return _seconds() >= until;
  }

  // ── One-time push link ──
  Future<void> stashDeferredLink(String? link) async {
    if (link == null || link.isEmpty) {
      await _secure.delete(key: _kPendingLink);
    } else {
      await _secure.write(key: _kPendingLink, value: link);
    }
  }

  Future<String?> pluckDeferredLink() async {
    final String? link = await _secure.read(key: _kPendingLink);
    if (link != null) await _secure.delete(key: _kPendingLink);
    return link;
  }

  static int _seconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
