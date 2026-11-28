# Picnique app language

In the app: **Settings → System settings → Language**. The default, **Follow device settings**, leaves the Flutter locale unset so the platform's preferred list is used. If the phone has an app-specific language, that preference takes priority in system mode. A manual app selection overrides it until the user returns to system mode. An unsupported language falls back to English; regional variants such as es-MX and pt-PT match their base language. The Portuguese copy uses Brazilian usage.

The catalog covers the main app, connection/settings and monitoring screens, health labels and trend copy, and the four sets of Rosary mysteries. Legal documents and linked external sites remain in the original language; the legal viewer labels the Korean source. Sensor samples, device names, persisted values, BLE settings and identifiers do not change with language.

Android registers the app's languages through localeConfig. iOS declares the available languages through CFBundleLocalizations. The Flutter widget regression checks the actual app's Spanish system locale, override to Italian, system fallback to Portuguese and Korean, and unsupported-language fallback to English. It also checks that the complete Rosary catalog is translated. Native Settings menu behavior and layout on a physical phone still require a device check.
