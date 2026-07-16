import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'nexus_stash.dart';
import 'stealth_client.dart';

// Channel + icon identifiers. `kAlertChannelId` MUST equal the value of
// `com.google.firebase.messaging.default_notification_channel_id` in
// AndroidManifest.xml, otherwise the OS drops incoming pushes silently.
//
// The small icon points at res/drawable/ic_alert_bolt.xml — a project-
// specific flame silhouette that is NOT the launcher icon.
const String kAlertChannelId = 'plinko_ring_alerts';
const String kAlertChannelName = 'Ring Toss Updates';
const String _alertSmallIcon = '@drawable/ic_alert_bolt';

@pragma('vm:entry-point')
Future<void> _dormantBg(RemoteMessage message) async {
  // The OS renders background notifications itself; the tap is processed
  // on the resumed / cold isolate below.
}

class AlertCenter {
  AlertCenter(this._stash);

  final NexusStash _stash;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _fired = false;

  /// Live push link callback — active only while the WebView is on screen.
  void Function(String link)? onLink;

  /// Fires when FCM rotates the token — trigger a fresh gateway POST.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> spin() async {
    if (_fired) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_dormantBg);

      await _mountLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_handleForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleWarmTap);

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) _handleColdTap(initial);

      _fired = true;
    } catch (_) {
      // Firebase not configured yet — messaging stays dormant.
    }
  }

  Future<void> _mountLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_alertSmallIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onLink?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kAlertChannelId,
          kAlertChannelName,
          description: 'Ring Toss updates and offers',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests the OS notification permission. Persists an "OS blocked"
  /// flag if the user denied, so the invite screen does not reappear
  /// after the cooldown expires.
  Future<bool> requestOsPermission() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _stash.writeAlertGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _stash.writeAlertOsBlocked();
    }
    return granted;
  }

  Future<void> _handleForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _pullImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kAlertChannelId,
          kAlertChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _alertSmallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kAlertChannelId,
      kAlertChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _alertSmallIcon,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  // Cold tap (app was killed): save the URL — the router picks it up
  // on next boot and it wins over both saved and freshly-fetched links.
  void _handleColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _stash.stashDeferredLink(link);
    }
  }

  // Warm tap (background / foreground): deliver live — DO NOT persist.
  // The TZ says push URLs are one-time.
  void _handleWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onLink?.call(link);
    }
  }

  Future<Uint8List?> _pullImage(String url) async {
    try {
      final dynamic res = await nexusHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
