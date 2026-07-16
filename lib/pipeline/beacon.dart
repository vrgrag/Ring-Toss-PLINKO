import 'package:clarity_flutter/clarity_flutter.dart';

import '../config/beacon_env.dart';

/// Crash-safe facade over Microsoft Clarity. Every call is guarded so a
/// Clarity failure can never bubble into the gray flow. If the project
/// id is empty the calls silently no-op — analytics is optional until a
/// dedicated Clarity workspace is provisioned.
class Beacon {
  const Beacon._();

  static ClarityConfig get config => ClarityConfig(
        projectId: kBeaconProjectId,
        logLevel: LogLevel.None,
      );

  static bool get isEnabled => kBeaconProjectId.isNotEmpty;

  static void identify(String? aid, {Map<String, String> tags = const {}}) {
    if (!isEnabled) return;
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  static void screen(String name) {
    if (!isEnabled) return;
    screenLabel(name);
    event('screen_$name');
  }

  static void screenLabel(String name) => _guard(() {
        Clarity.setCurrentScreenName(_clip(name, 255));
        Clarity.setCustomTag('last_screen', _clip(name, 255));
      });

  static void event(String name) {
    if (!isEnabled) return;
    _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));
  }

  static void tag(String key, String value) {
    if (!isEnabled || value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
