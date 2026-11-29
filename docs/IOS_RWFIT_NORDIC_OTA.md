# RWFit ring firmware backend · iOS

Picnique's active RWFit plugin stays at **0.0.10** (upstream commit
`be17a8f306e19aa3de2e306c044d94e5d76c691f`). The plugin bridge and its
one static native SDK are built by CocoaPods. Only Runner links Nordic's
`iOSMcuManagerLibrary` via Swift Package Manager. No new Bluetooth central
or transfer stack is created by the app.

## Reproduce the dependencies

* Source: [RWFit iOS SDK at e7b78e8](https://github.com/RWFitSDK/RW_iOS_SDK/tree/e7b78e8bc229dd9d2e62bb8b25306c941e45e918/Frameworks/nordic/DHBleSDK.xcframework)
  (native release **V2_261116**). Copy the single upstream
  `Frameworks/nordic/DHBleSDK.xcframework` directory to
  `third_party/rwfit_ble/ios/Frameworks/nordic/` together with the adjacent
  copy of the upstream MIT license. Upstream framework Git tree:
  `4e57bc07654a0dce519ed982057534a6166fff55`.
* SHA-256 of the framework executable: iOS arm64
  `3950af2f25a04b05a7fbece2d2dd418c38da2b934f7cc015f1594648f17989a7`;
  simulator arm64/x86_64
  `3a56c50cdad936ac644c2acb0d170bc06125c67ce628d7b6c95159dea03de1ca`.
  Do **not** include the upstream Flutter plugin's basic framework as well.
* [Official setup](https://github.com/RWFitSDK/RW_iOS_SDK/blob/e7b78e8bc229dd9d2e62bb8b25306c941e45e918/doc/blesdkios_en.md):
  link the static XCFramework, do not embed. Pin Nordic's
  [iOSMcuManagerLibrary](https://github.com/nordicsemi/IOS-nRF-Connect-Device-Manager)
  to **exactly 1.14.7**, commit `1e5fd4b11243e947c8121c2ea9aa8da70b605d42`,
  in Runner. The committed SwiftPM resolutions pin the demo's transitive
  dependencies; do not embed separate copies of SwiftCBOR or ZIPFoundation.
  Open `ios/Runner.xcworkspace`, not the standalone Xcode project.
* The platform gate is enabled only on the RWFit backend when the linked app
  has both the MCU Manager module and the Nordic SDK class. This tells us
  which transport the **app** can drive, not which package any ring accepts.

## Terminal callback and identity

The [official native demo](https://github.com/RWFitSDK/RW_iOS_SDK/blob/e7b78e8bc229dd9d2e62bb8b25306c941e45e918/RW_SDK_DEMO/DHBleSDKDemo/Controllers/FirmwareUpgradeController.m#L151-L173)
checks the callback payload and return code, **not the percentage**:

| Native callback | Flutter event |
| --- | --- |
| code 0, payload other than exact string `Finished` | `rwfit:otaProgress`, even at 1.0 |
| code 0, payload string `Finished` | `rwfit:otaFinish`, empty success payload |
| any nonzero code | `rwfit:otaFinish`, `code` field with the original numeric error |

The patched bridge rejects empty images, overlapping submissions and
disconnected rings. A binding change or a superseded/terminal attempt may
not emit delayed callbacks for a new transfer. No numeric timeout code is
assumed. A missing final callback is **not** an approval to reflash. The
app must verify the actual firmware version on the same ring after reboot.
The Swift/Objective-C wrapper's `deviceClazz` is the SDK's `deviceModel`,
and `deviceNo` is `firmwareVersion`. Never substitute an advertised name
or `customerModel` as the package's model identifier. Nordic packages are
passed whole, not unpacked and reassembled.

## Validation (no Bluetooth hardware touched)

* `flutter build ios --debug --no-codesign` builds the complete device-target
  Runner. The unsigned build must not be treated as a hardware result.
* The callback fixture is standalone; run the command at the top of
  `tools/ios/test_rwfit_ota_callback.m` from the repository root.
* The Nordic framework itself has a simulator slice and links to the MCU
  Manager product there. A full arm64 Simulator build of this repository
  also links a legacy (QRing) QCBandSDK device-only archive; that existing
  archive prevents the **whole app** from linking on Simulator.
* A successful install/reboot/version readback, interruptions, and whether
  this batch of SY-17-A rings uses Nordic OTA require the owner's real
  device and an authenticated, manufacturer-approved matching package.
