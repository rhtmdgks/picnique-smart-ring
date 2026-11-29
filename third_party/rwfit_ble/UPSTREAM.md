# RWFit Flutter plugin

Picnique imports the runtime files of upstream package `rwfit_ble` 0.0.10 from commit `be17a8f306e19aa3de2e306c044d94e5d76c691f`. This is the revision previously resolved in Picnique's Git dependency lockfile. Use the full SHA to reproduce the import. The upstream version tag points to a different revision. [Upstream snapshot](https://github.com/RWFitSDK/RW_flutter_plugin/tree/be17a8f306e19aa3de2e306c044d94e5d76c691f)

The original import at `dd2e65c` includes `LICENSE`, `pubspec.yaml`, `lib/`, Android Gradle configuration, `android/src/`, `android/repo/`, the iOS podspec, iOS bridge sources and the complete `DHBleSDK.xcframework`. The upstream Android plugin declares its basic SDK in the bundled Maven repository. The duplicate AAR in upstream `android/libs/` has the same SHA-256 as the Maven AAR.

Picnique's Android build substitutes the official Nordic 261022 AAR for that basic dependency on both the plugin compile and app runtime classpaths. The artifact, SHA-256, license and MCU Manager dependency are recorded in the [Android OTA integration notes](../../android/vendor/rwfit/README.md).

The integrated iOS pod uses the Nordic V2_261116 build of `DHBleSDK`. Its binaries, license and SwiftPM dependency are documented in the [iOS OTA integration notes](../../docs/IOS_RWFIT_NORDIC_OTA.md).

## Original import license and native SDK provenance

RWFitSDK supplies the MIT license in [LICENSE](LICENSE). Its [README](https://github.com/RWFitSDK/RW_flutter_plugin/blob/be17a8f306e19aa3de2e306c044d94e5d76c691f/README.md) identifies the bundled Android and iOS SDKs and declares MIT for the package. The original upstream podspec references that license and vendors the basic XCFramework. The pinned distribution provides no separate binary-specific license notice in the Android AAR, Maven POM or XCFramework. This records the distributor's published terms for the package.

| Native artifact from the pinned distribution | SHA-256 of the binary |
| --- | --- |
| Android `com.rwfit:blesdk-rwfit:2.261012` AAR | `2ae30b538ec25ff25ee3eb7188bd7b28730ccd94de95ce035da3609f71a35a81` |
| iOS `DHBleSDK`, device arm64 | `faf2005bb050087ae5817feee27c7bdf11774fef06e42bfd62e658d0057a9b28` |
| iOS `DHBleSDK`, simulator arm64/x86_64 | `df479b985917f36ad9955732ce62677d4e5bea84e59a2704b74aaec731f7a293` |

Upstream Git tree IDs for the complete Android Maven repository and iOS XCFramework are `96d560a27cebd6899327c8bbb1fc3e85b08dd855` and `faa22c8221a05dfddcda2ecb9fde4ca2eb8143fb`, respectively.
