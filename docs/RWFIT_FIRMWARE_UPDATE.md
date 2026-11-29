# RWFit ring firmware update

Settings → device management → firmware update uses the *existing* RWFit BLE
session. Legacy iOS QRing remains a separate, read-only version screen.

## Supported contract

- [Pinned RWFit Flutter SDK, integration guide §3.2.3](https://github.com/RWFitSDK/RW_flutter_plugin/blob/be17a8f306e19aa3de2e306c044d94e5d76c691f/doc/integration_guide_en.md):
  read the current ring's `deviceClazz` and `deviceNo`; offer only an exact
  model match and strictly newer comparable X.Y.Z from the official model
  catalog. The lookup sends the model, not the BLE identifier or health data.
  No release history is assumed for SY-17-A or any other device.
- App policy: HTTPS on ruiwo168.com:443 only, no redirects or credentials, max
  256 KiB catalog, max 32 MiB package, positive exact byte count; verify SHA-256
  and/or MD5 if those fields are supplied. MD5 is an integrity check, not a
  signature. The documented catalog does not promise a signed manifest/digest.
  We do not claim firmware authenticity beyond the manufacturer's TLS origin
  and whatever bootloader checks the hardware implements. Another CDN requires
  independent vendor confirmation and an allowlist change, not a user-entered URL.
- App-private `.bin` or `.zip` staging, without unpacking or transforming bytes
  ([RWFit iOS §3.2.3.2](https://github.com/RWFitSDK/RW_iOS_SDK/blob/main/doc/blesdkios_zh.md)).
  The native integration/capability gate decides whether OTA dependencies are
  present. A linked SDK is necessary, not proof that a given device can update.
- After explicit confirmation, re-fetch the release, check the same current
  link/model/version again, and read battery ≥50% immediately before launch.
  The battery threshold is a conservative app policy, not a vendor warranty.
- Firmware update takes exclusive access to the BLE connection. No app-initiated
  measurement, history refresh, touch counting, discovery, unbind, normal
  reconnect or settings writes during a transfer. Navigation does not dispose
  the job. Confirm/cancel **before** launch; no unsupported native cancellation
  and no automatic retransmission.

## What is considered success

`ringOta(path)` only acknowledges admission. Subscribe to both SDK streams
before launch. 100% progress is not completion. The positive finish event moves
the UI to *verifying*; the original BLE identity must return on a fresh
connection, the matched capability menu must be ready, and a fresh read must
show the same model and the exact target firmware. During this window the
native SDK can reconnect itself, or the app can issue one bound reconnect to
the original ring after a known native terminal event (never a blind scan or
reflash). After an ambiguous timeout or cold launch, verification only watches
for a restored link: it does not interrupt an unknown native transfer.

The SDK's global progress/finish events do not include a transfer ID. Cache no
global success; persist the identity and target **before** dispatch. Missing
acceptance/finish, a different ring, failed readback or unknown state means
**unverified**, not success. Retain the app-private package and block conflicting
BLE operations. The explicit verification button can resume after app restart;
it never starts another transfer. A known failure event and a fresh read of
the prior version can clear a rejected job in the same app session. If a
pending device never returns with a verifiable outcome, seek vendor support;
do not keep retrying or delete the recovery marker.

## Verification boundaries

Unit tests use synthetic bytes. Widget/SDK-channel tests inject measurement,
connect and OTA callbacks and check route behavior; no real ring is flashed by
the tests. Before a hardware release, check the exact board, official artifact,
native build variant and backend. Test on **authorized test units**, not customer
rings: initial battery/version, transfer/finish sequencing, reboot reconnect,
matching target readback, and vendor-supported failure recovery. Do not simulate
a power loss on a production ring. No signed package, supported feature change,
or recovery guarantee is inferred from this UI.
