import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../config/secret_vault.dart';
import '../config/toss_config.dart';
import 'stealth_client.dart';

/// AppsFlyer wrapper. Collects install conversion + deep-link callbacks
/// and folds them into the gateway request body. Includes the
/// Organic-false-positive recheck via GCD.
class TrackerRelay {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installBits;
  Map<String, dynamic>? _deepBits;
  Map<String, dynamic>? _openBits;

  final Completer<Map<String, dynamic>> _installArrived =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepArrived = Completer<void>();

  bool _armed = false;

  Future<void> arm() async {
    if (_armed) return;
    _armed = true;

    final String secret = TossConfig.attributionSecret;
    if (secret.isEmpty) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeep();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: secret,
      appId: TossConfig.storeAppleId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _peel(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: TossConfig.organicRecheckSeconds),
        );
        final Map<String, dynamic>? retry = await _gcdReprobe();
        _installBits = retry ?? payload;
      } else {
        _installBits = payload;
      }
      _resolveInstall(_installBits ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _openBits = _peel(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepBits = Map<String, dynamic>.from(click);
      }
      _resolveDeep();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeep();
    }
  }

  Future<Map<String, dynamic>> awaitInstallBits({int seconds = 30}) {
    return _installArrived.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  Future<void> awaitDeepBits() {
    return _deepArrived.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> ownId() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Merged flat body used by the gateway. First-writer-wins across
  /// install/deep/open sources; device fields overwrite last.
  Future<Map<String, dynamic>> composeGatewayBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installBits != null) body.addAll(_installBits!);
    _deepBits?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _openBits?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await ownId() ?? '';
    body['bundle_id'] = TossConfig.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = TossConfig.marketId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String receiver = TossConfig.messagingReceiver;
    if (receiver.isNotEmpty) {
      body['firebase_project_id'] = receiver;
    }

    if (kDebugMode) {
      debugPrint('[TrackerRelay] gateway body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdReprobe() async {
    try {
      final String? deviceId = await ownId();
      if (deviceId == null) return null;
      final String appId =
          Platform.isIOS ? TossConfig.storeAppleId : TossConfig.packageId;
      final String url = unlockGcdProbe(appId, deviceId);
      if (url.isEmpty) return null;
      final dynamic response = await nexusHttp
          .get(
            Uri.parse(url),
            headers: <String, String>{
              'authorization': 'Bearer ${TossConfig.attributionSecret}',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _resolveInstall(Map<String, dynamic> data) {
    if (!_installArrived.isCompleted) _installArrived.complete(data);
  }

  void _resolveDeep() {
    if (!_deepArrived.isCompleted) _deepArrived.complete();
  }

  static Map<String, dynamic> _peel(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) =>
            MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
