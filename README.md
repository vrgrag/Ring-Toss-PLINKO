# Ring Toss

A Flutter app with two personalities:

- **Arcade mode** — a native ring-toss / plinko-style colour puzzle.
- **Portal mode** — a full-screen WebView hosting content pulled from a
  remote gateway. Which one the user sees is decided by attribution
  data on the first launch and is locked in from that point on.

The gray-flow contract, invariants, and known Android pitfalls all live
in `d:\flutter_proj\gray_part_flow\.cursor\rules\` — that folder is the
single source of truth. This app is a Ring Toss-flavoured implementation
of it, with every class, folder and codec seed diversified so the
compiled binary does not share fingerprints with sibling projects.

## Wiring at a glance

```
main.dart
  └─ Firebase / AppCheck (optional — try/catch)
  └─ orientation whitelist (all four)
  └─ nexusHttp.assemble()          → forge device UA
  └─ NexusStash.heat()             → warm shared preferences
  └─ RingTossShellApp
       └─ BootStage (loading + routing)
            ├─ NetPulse.probeAlive()  → OfflineFrame (retry restarts)
            ├─ TrackerRelay.arm()     → AppsFlyer install + deep link
            ├─ HubPortal.query()      → POST → PortalReply
            └─ RouteMode
                 ├─ arcade → MainMenuScreen (existing game)
                 ├─ portal + first-time → NotifyOptIn → WebPortal
                 └─ portal + returning → WebPortal (with cached fallback)
```

## Fingerprint slots

Everything below MUST differ between projects.

| Slot | Location | Ring Toss value |
|---|---|---|
| Codec seed | `lib/cipher/veil_codec.dart` | `rt9K!q2vN_toss_zeta` |
| Keystream length | `lib/cipher/veil_codec.dart` | `33` |
| Position mask | `lib/cipher/veil_codec.dart` | `[0xA5, 0x5A, 0x7F, 0xF0]` |
| Facade class | `lib/config/toss_config.dart` | `TossConfig` |
| HTTP client global | `lib/pipeline/stealth_client.dart` | `nexusHttp` |
| Push channel id | `lib/pipeline/alert_center.dart` + AndroidManifest.xml | `plinko_ring_alerts` |
| Method channel | `lib/hidden/web_portal.dart` + MainActivity.kt | `nexus/pick` |
| JS bridge name | `lib/hidden/web_portal.dart` | `NexusInsight` |
| Notification drawable | `res/drawable/ic_alert_bolt.xml` | flame flare vector |
| Asset addon folder | `assets/ring_neon_backdrop_pack/` | — |
| Kotlin package | `android/app/src/main/kotlin/com/ringtoss/ringtossplinko/` | — |

## Setup checklist

1. `flutter pub get`
2. All credentials are wired:
   - Gateway config: `https://rinngtoss.com/config.php`
   - AppsFlyer Dev Key + OneLink host `ringtoss.onelink.me`
   - Firebase project number `117576264244`, `google-services.json`
     already in `android/app/`
   - Clarity project id `xn9ofuzg3b`
3. If any credential rotates, edit the plaintext in
   `tool/keystream_packer.dart`, run `dart run tool/keystream_packer.dart`
   and paste the six printed arrays into `lib/config/secret_vault.dart`.
4. `android/key.properties` is already provided for release signing;
   swap the keystore before shipping to Play.
5. `flutter build apk --release --obfuscate --split-debug-info=build/debug_info`

## Public URLs

- Home: <https://rinngtoss.com>
- Privacy: <https://rinngtoss.com/privacy-policy.html>
- Support: <https://rinngtoss.com/support.html>

## Verifying the final release

Walk the checklist in `d:\flutter_proj\gray_part_flow\FINAL_CHECKLIST.md`
on a real device before submitting to the Play Store.
