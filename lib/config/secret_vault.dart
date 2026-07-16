import '../cipher/veil_codec.dart';

// Encoded byte lists produced by `dart run tool/keystream_packer.dart`.
// While all six arrays are empty the app degrades gracefully into the
// native game path (no config request fires, no attribution SDK spins up).
//
// After the manager delivers real credentials:
//   1. Paste them into `tool/keystream_packer.dart` plaintext table.
//   2. Confirm the seed in `cipher/veil_codec.dart` was NOT touched
//      after the last encode.
//   3. Run: dart run tool/keystream_packer.dart
//   4. Paste the six emitted arrays into the six slots below.

const List<int> _gatewayEndpoint = <int>[
  10, 222, 200, 247, 202, 86, 188, 154, 205, 11, 142, 100, 225, 130, 198, 188,
  109, 11, 235, 16, 111, 5, 90, 180, 74, 15, 253, 17, 209, 48, 166, 201,
];
const List<int> _gcdOrigin = <int>[
  10, 222, 200, 247, 202, 86, 188, 154, 216, 1, 132, 121, 226, 157, 135, 174,
  110, 85, 251, 25, 110, 83, 92, 169, 10, 10, 251, 27, 208, 41, 160, 202, 77,
  252, 227, 95, 141, 34, 40, 104, 129, 111, 49, 91, 113, 73, 252,
];
const List<int> _chromeCore = <int>[
  83, 158, 133, 169, 137, 66, 164, 130, 139, 80, 206, 50, 181,
];
const List<int> _webKitCore = <int>[87, 153, 139, 169, 138, 90];
const List<int> _attributionSecret = <int>[
  38, 152, 217, 211, 238, 25, 229, 140, 252, 23, 131, 82, 214, 161, 254, 135,
  90, 66, 224, 47, 123, 68,
];
const List<int> _messagingReceiverId = <int>[
  83, 155, 139, 178, 142, 90, 161, 131, 139, 80, 212, 62,
];

/// Config endpoint URL — POST target that decides gray vs native mode.
String unlockGateway() => unveil(_gatewayEndpoint);

/// AppsFlyer developer key.
String unlockAttributionSecret() => unveil(_attributionSecret);

/// Firebase sender id / project number (sent as `firebase_project_id`).
String unlockMessagingReceiver() => unveil(_messagingReceiverId);

/// Chrome version fragment for the forged User-Agent.
String unlockChromeCore() => unveil(_chromeCore);

/// WebKit version fragment for the forged User-Agent.
String unlockWebKitCore() => unveil(_webKitCore);

/// Composes the GCD retry URL. Returns empty when the base origin is
/// not yet packed — callers must skip the retry in that case.
String unlockGcdProbe(String appId, String deviceId) {
  final String base = unveil(_gcdOrigin);
  if (base.isEmpty) return '';
  return '$base$appId?devkey=${unlockAttributionSecret()}&device_id=$deviceId';
}
