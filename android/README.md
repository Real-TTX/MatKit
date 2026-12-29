# MatKit for Android

What the Android apps of the Mat family share (Kotlin, Jetpack Compose, Android 9 or newer), the counterpart of the Swift package:

| | |
|---|---|
| `MatServer`, `MatClient`, `MatProblem` | the address of a server, the HTTP client with the errors of the Mat APIs, what they mean for the person. http only in the own network |
| `DeviceSignIn`, `MatSignIn` | the sign-in confirmed in the browser and its page |
| `Connections` | the connections of an app; tokens are encrypted with a key of the Android keystore |
| `MatTheme`, `MatViews`, `MatSettings`, `MatMessages` | colours, rows and sections, the pages of the settings, messages with a way back |

The apps build it along from its checkout beside them (`include(":matkit")`); `gradle/libs.versions.toml` holds the versions of all libraries of all apps.

```bash
cd android && ./gradlew :matkit:testDebugUnitTest
```

`scripts/allow-device.mjs <server> <code>` allows a device on a **test server** with its test account, so a walk through an app needs no hand on the browser.
