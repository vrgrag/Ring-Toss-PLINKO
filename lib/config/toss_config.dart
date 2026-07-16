import 'policy_links.dart';
import 'secret_vault.dart';

/// Ring Toss project identity + shared timing constants.
///
/// Identity fields must match:
///   - android/app/build.gradle.kts → applicationId + namespace
///   - android/app/src/main/AndroidManifest.xml → android:label
///   - android/app/src/main/kotlin/**/MainActivity.kt package
///   - android/app/google-services.json (once Firebase lands)
class TossConfig {
  TossConfig._();

  static const String packageId = 'com.ringtoss.ringtossplinko';
  static const String marketId = 'com.ringtoss.ringtossplinko';
  static const String displayName = 'Ring Toss';

  /// iOS numeric App Store id — unused on Android.
  static const String storeAppleId = '';

  static String get gatewayEndpoint => unlockGateway();
  static String get attributionSecret => unlockAttributionSecret();
  static String get messagingReceiver => unlockMessagingReceiver();

  static const String privacyUrl = kPrivacyPolicyUrl;
  static const String supportUrl = kSupportUrl;
  static const String homeUrl = kSiteHomeUrl;

  /// Push invite cooldown after a Skip — 3 days per TZ.
  static const int alertOptInCooldown = 3 * 24 * 60 * 60;

  /// Seconds to wait before retrying attribution via GCD after an
  /// unexpectedly Organic first callback.
  static const int organicRecheckSeconds = 5;
}
