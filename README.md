# MatKit

The Kotlin counterpart for the Android apps is in [`android/`](android/README.md).

The Swift package every iOS app of the Mat family shares: the address of a server (`MatServer`), the sign-in of a device confirmed in the browser
(`DeviceSignIn`, its views `MatSignInButton`, `MatSignInWaiting` and `matSignInPage`, the name of the device `MatDevice`), the token in the keychain (`KeychainStore`), the HTTP client with the errors
of the Mat APIs (`MatClient`, `MatAPIError`) and what they mean for the person (`MatProblem`), multipart uploads, the head of the first page
(`MatWelcomeHeader`) and of the settings (`MatAppHeader`), the line that says "signed out" or "offline" (`MatBanner`), the colours of MatUi (`MatTheme`),
the layout of iPhone and iPad (`MatLayout`, `matSidebar`, `matPushedPage`) and MatCloud's protocol for apps (`MatCloudClient`, its addresses `MatCloudAddress`). A second product,
`MatTestSupport`, is the base of the apps' UI tests on the iPad.

Used by [MatPhotoMobile](https://github.com/Real-TTX/MatPhotoMobile), [MatPaperMobile](https://github.com/Real-TTX/MatPaperMobile),
[MatDoMobile](https://github.com/Real-TTX/MatDoMobile), [MatGateMobile](https://github.com/Real-TTX/MatGateMobile),
[MatDeskMobile](https://github.com/Real-TTX/MatDeskMobile) and the apps of MatMon and TapSale. Until 11.12.2026 it lived in MatMobile (`Packages/MatKit`, archived).

```swift
.package(url: "https://github.com/Real-TTX/MatKit", from: "0.3.3")
```

XcodeGen (`project.yml`):

```yaml
packages:
  MatKit:
    url: https://github.com/Real-TTX/MatKit
    from: 0.3.3
```

iOS 17 / macOS 14, no dependencies. `swift test` runs the tests.

## Connecting

Every app connects the same way and says the same sentences; MatKit has no localisation, so each app keeps them in its own table.

1. The address: `MatServer.normalize` (what a browser adds to it goes). Whether a connection to it is there already says
   `MatServer.same`, never `==`. Below the field `MatSignInButton`: a section of its own with a filled button of the whole width in the accent of the app
   (the fill, not the colour for text) and the sentence “below the button” of the table as its footer; the section of the field takes `.listSectionSpacing(.compact)`. Never a
   row "Connect" in the box of the field: grey while the field is empty, it looked like a second field.
2. `MatServer.reach(address) { … DeviceSignIn.start(…) }`: at the address as typed, else at its root, and patient in the own network while iOS asks the person whether
   the app may use the local network. The name of the device is
   `String(localized: "MatDo on \(MatDevice.label())")` – with the mark of this device, because the servers keep one key per account, app and device name. MatCloud and
   MatPaper put the name of the app before it themselves: there it is `MatDevice.label()` alone.
3. The code (`MatSignInWaiting` in the form) and the page of the server over the whole screen (`.matSignInPage(isPresented:url:…)` with `DeviceStart.page`; nil = the
   page is no address of the web). Never a sheet of your own around a page of Safari: iOS 26 draws it over the whole screen without a safe area.
4. `DeviceSignIn.waitForToken` until the person allowed it; `CancellationError` when the sign-in went away.

Wherever an app shows the address of a server: `Text(address: MatServer.display(url))`, never a plain `Text` – with a large text iOS hyphenates it, and
"support.muster-systemhaus.de" is the address of somebody else.

| Where | English | Deutsch |
| --- | --- | --- |
| the button | Connect | Verbinden |
| below the button | You sign in in the browser and allow this iPhone there. The app never sees your password. | Du meldest dich im Browser an und erlaubst dort dieses iPhone. Die App sieht dein Passwort nie. |
| not an address | That is not a valid address. Example: do.example.com | Das ist keine gültige Adresse. Beispiel: do.example.com |
| the code | Your code | Dein Code |
| below the code | Sign in in the browser, check that it shows this code and allow the iPhone. The app goes on by itself. | Melde dich im Browser an, prüfe, ob er diesen Code zeigt, und erlaube das iPhone. Die App macht dann von selbst weiter. |
| the buttons | Open the browser · Change address | Browser öffnen · Adresse ändern |
| no page of the web | The server named no valid page for the sign-in. Its public address must start with https://. | Der Server nennt keine gültige Anmeldeseite. Seine öffentliche Adresse muss mit https:// beginnen. |

## What went wrong

`MatProblem(error)` sorts every error; the app has one sentence per case, never the raw text of the system or of an HTTP status. An app with an error type of its own
makes a `MatAPIError(status:message:)` of it first (or a 401 is not known as one):

| Case | English | Deutsch |
| --- | --- | --- |
| `cancelled` | (nothing) | (nichts) |
| `unreachable` | The server cannot be reached. | Der Server ist nicht erreichbar. |
| `unreachable`, while connecting | The server cannot be reached. Check the address and the network. | Der Server ist nicht erreichbar. Prüfe die Adresse und das Netz. |
| `unreachable`, while connecting in the own network (`MatServer.isInOwnNetwork`) | The server cannot be reached. Check the address, the network and whether MatDo may use the local network: Settings › Privacy & Security › Local Network. | Der Server ist nicht erreichbar. Prüfe die Adresse, das Netz und ob MatDo das lokale Netzwerk benutzen darf: Einstellungen › Datenschutz & Sicherheit › Lokales Netzwerk. |
| `noEncryption` | An encrypted connection to this server is not possible at this address. If it is in your own network, enter its IP address. | Zu diesem Server ist unter dieser Adresse keine verschlüsselte Verbindung möglich. Steht er in deinem eigenen Netz, gib seine IP-Adresse ein. |
| `noEncryption`, while connecting where http is possible (`MatServer.withoutEncryption`) | An encrypted connection to this server is not possible at this address. In your own network you can connect without encryption. Others in this network could then read along. – button *Connect without encryption* | Zu diesem Server ist unter dieser Adresse keine verschlüsselte Verbindung möglich. In deinem eigenen Netz kannst du ohne Verschlüsselung verbinden. Andere in diesem Netz könnten dann mitlesen. – Knopf „Ohne Verschlüsselung verbinden“ |
| `plainHTTPRefused` | Without https the app connects only in your own network, and there best by the IP address of the server, for example 192.168.1.20. Otherwise the address must start with https://. | Ohne https verbindet die App nur in deinem eigenen Netz und dort am besten über die IP-Adresse des Servers, zum Beispiel 192.168.1.20. Sonst muss die Adresse mit https:// beginnen. |
| `certificate` | The certificate of this server is not valid. Ask whoever runs the server. | Das Zertifikat dieses Servers ist nicht gültig. Frage die Person, die den Server betreibt. |
| `otherService` | The server did not answer as MatDo does. Please try again later. | Der Server hat nicht wie MatDo geantwortet. Bitte versuche es später noch einmal. |
| `otherService` and `signedOut`, while connecting | There is no MatDo at this address, or the server needs an update. | Unter dieser Adresse gibt es kein MatDo, oder der Server braucht ein Update. |
| `busy` | The server has a problem right now. Please try again later. | Der Server hat gerade ein Problem. Bitte versuche es später noch einmal. |
| `tooLarge` | This is too large for the server or a proxy in front of it. | Das ist zu groß für den Server oder einen Proxy davor. |
| `signedOut` | The server no longer accepts this iPhone. Connect it again. – button *Connect again* | Der Server nimmt dieses iPhone nicht mehr an. Verbinde es neu. – Knopf „Neu verbinden“ |
| `expired` | The code expired. Please connect again. | Der Code ist abgelaufen. Bitte verbinde neu. |
| `denied` | The sign-in was refused in the browser. | Die Anmeldung wurde im Browser abgelehnt. |
| `refused(text)` | the server's own text | der Text des Servers |

"Nothing" for `cancelled` matters: a page that goes away stops its loading (`error.isMatCancelled`), and that is no error to show.
