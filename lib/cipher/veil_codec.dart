import 'dart:typed_data';

// Veil codec for Ring Toss. Sensitive strings live as encoded byte lists in
// [config/secret_vault.dart] and are unlocked on demand via [unveil].
//
// Scheme summary:
//   * Seed → SplitMix64 -> derived starting state.
//   * Xorshift64* keystream sliced down to N bytes (`_streamSpan`).
//   * ciphertext[i] = plaintext[i] ^ stream[i % N] ^ pos_mask(i)
//     where pos_mask cycles through 0xA5, 0x5A, 0x7F, 0xF0 by (i mod 4).
//
// The pair `_seedToken` + `_streamSpan` MUST be unique per project.
// This project's fingerprint pair is set below and is NOT reused
// anywhere else in the ecosystem.

const String _seedToken = 'rt9K!q2vN_toss_zeta'; // Ring Toss project seed.
const int _streamSpan = 33;

Uint8List _forgeStream() {
  int state = 0xCBF29CE484222325 ^ 0x0;
  for (final int c in _seedToken.codeUnits) {
    state = (state ^ c) & 0xFFFFFFFFFFFFFFFF;
    state = (state * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF;
  }
  if (state == 0) state = 0xD1B54A32D192ED03;

  final Uint8List out = Uint8List(_streamSpan);
  for (int i = 0; i < _streamSpan; i++) {
    state ^= (state << 13) & 0xFFFFFFFFFFFFFFFF;
    state ^= state >> 7;
    state ^= (state << 17) & 0xFFFFFFFFFFFFFFFF;
    state &= 0xFFFFFFFFFFFFFFFF;
    out[i] = ((state >> 24) & 0xFF);
  }
  return out;
}

final Uint8List _keyStream = _forgeStream();
const List<int> _posMask = <int>[0xA5, 0x5A, 0x7F, 0xF0];

/// Decodes a keystream-XOR encoded byte list back to its original string.
/// Empty in → empty out. Called by [config/secret_vault.dart] getters.
String unveil(List<int> parcel) {
  if (parcel.isEmpty) return '';
  final Uint8List out = Uint8List(parcel.length);
  for (int i = 0; i < parcel.length; i++) {
    out[i] = (parcel[i] ^ _keyStream[i % _streamSpan] ^ _posMask[i & 3]) & 0xFF;
  }
  return String.fromCharCodes(out);
}

/// Symmetric encoder — used by `tool/keystream_packer.dart` to freeze
/// plaintext values into the encoded arrays. Not called at runtime.
List<int> shroud(String plain) {
  if (plain.isEmpty) return const <int>[];
  final List<int> raw = plain.codeUnits;
  final List<int> out = List<int>.filled(raw.length, 0);
  for (int i = 0; i < raw.length; i++) {
    out[i] = (raw[i] ^ _keyStream[i % _streamSpan] ^ _posMask[i & 3]) & 0xFF;
  }
  return out;
}
