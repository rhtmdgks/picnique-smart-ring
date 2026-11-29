# Android ring OTA, official Nordic variant

The upstream RWFit Flutter 0.0.10 bridge (commit
`be17a8f306e19aa3de2e306c044d94e5d76c691f`) requests a basic native AAR. Gradle
substitutes that component on both the plugin's compile and the app's runtime
classpaths. The binary under the private local Maven coordinate is unchanged;
the POM adds the transport from the official demo. No firmware payload is bundled.

* [Official Android release snapshot](https://github.com/RWFitSDK/RW_Android_SDK/tree/3b48302bda742386d49e7200646ef56c54d76998),
  `libs/blesdk-rwfit-nordic-release_v2_261022.aar`, 455593 bytes,
  SHA-256 `c483d70039b3ebdac974702f58948fa9d887efada6c41c46e8f81bec2b2d2d13`.
  The archive is distributed with the upstream MIT license alongside it.
* [RWFit integration guide](https://github.com/RWFitSDK/RW_Android_SDK/blob/3b48302bda742386d49e7200646ef56c54d76998/doc/blesdkandroid_en.md)
  (Quick Start and OTA): choose exactly one RWFit native SDK. The Nordic flavor
  supports RW and Nordic OTA. This is **not** a claim of Telink support or of the
  chipset in an arbitrary SY-17-A. Pass a Nordic ZIP to the SDK unextracted.
* [Official demo dependencies](https://github.com/RWFitSDK/RW_Android_SDK/blob/3b48302bda742386d49e7200646ef56c54d76998/RW_SDK_DEMO/app/build.gradle):
  `no.nordicsemi.android:mcumgr-ble:3.3.1` from Maven Central.
* Why 261022: official 261012 Nordic lacks `DHBleSdk.showCustomNumber`, called
  by the same 0.0.10 Flutter bridge. A matching date string alone does not
  guarantee compatibility. The entire upstream Android Java bridge was compiled
  against the 261022 Nordic archive without stubbing or dropping existing API.
* Install Android platform 37.0 (the AAR declares minCompileSdk 37). Target SDK
  and minimum-device policy remain unchanged. The app uses a Kotlin-compatible
  Gradle/AGP toolchain; SDK dependencies are not downloaded at runtime.
* `picnique/backend.rwfitOtaAvailable` is a *build/backend* check only. The app
  must still check the connected ring, exact `deviceClazz` match, manufacturer
  release, battery and update lifecycle. Submitting `ringOta` is not success:
  wait for `rwfit:otaFinish`; confirm the reported firmware after reconnecting.

From the Flutter repository, run `flutter pub get` then `flutter build apk --debug`
(no physical device required). From `android/` inspect resolution with:

    ./gradlew :app:dependencyInsight --configuration debugRuntimeClasspath --dependency rwfit-nordic
    ./gradlew :app:dependencyInsight --configuration debugRuntimeClasspath --dependency mcumgr-ble
    ./gradlew :rwfit_ble:compileDebugJavaWithJavac :app:checkDebugDuplicateClasses :app:checkDebugAarMetadata

Do not replace this artifact with a basic AAR, append a second SDK, force a
chipset from the advertised name, or treat a simulated callback as a device test.
