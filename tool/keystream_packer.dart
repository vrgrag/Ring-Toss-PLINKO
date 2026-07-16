// Keystream packer — run with `dart run tool/keystream_packer.dart`.
//
// Fill the plaintext table below with real credentials from the manager,
// then run the script. It prints six `const List<int>` arrays; paste
// each one into the matching slot in `lib/config/secret_vault.dart`.
//
// IMPORTANT — use `dart run …` on Windows, NOT a PowerShell foreach
// loop. PowerShell integer overflow at 32 bits produces wrong bytes;
// the resulting APK will send garbled headers to the config endpoint
// and every request will fail with `Invalid HTTP header field value`.

// ignore_for_file: avoid_relative_lib_imports, avoid_print

import '../lib/cipher/veil_codec.dart';

// ─── plaintext table ──────────────────────────────────────────────────
// Replace each of the six values before running. Leave others empty if
// they are not yet available; the resulting empty arrays cleanly disable
// the corresponding feature at runtime.

const String kGatewayEndpoint = 'https://rinngtoss.com/config.php';
const String kGcdOrigin = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
const String kChromeCore = '149.0.7742.83';
const String kWebKitCore = '537.36';
const String kAttributionSecret = 'D2eTWuv9CucXPWWHDghPyn';  // AppsFlyer Dev Key
const String kMessagingReceiverId = '117576264244';          // Firebase project number

void main() {
  _emit('_gatewayEndpoint', kGatewayEndpoint);
  _emit('_gcdOrigin', kGcdOrigin);
  _emit('_chromeCore', kChromeCore);
  _emit('_webKitCore', kWebKitCore);
  _emit('_attributionSecret', kAttributionSecret);
  _emit('_messagingReceiverId', kMessagingReceiverId);
}

void _emit(String name, String plain) {
  final List<int> packed = shroud(plain);
  print('const List<int> $name = <int>${_fmt(packed)};');
}

String _fmt(List<int> bytes) {
  if (bytes.isEmpty) return '[]';
  final StringBuffer sb = StringBuffer('[');
  for (int i = 0; i < bytes.length; i++) {
    if (i > 0) sb.write(', ');
    sb.write(bytes[i]);
  }
  sb.write(']');
  return sb.toString();
}
