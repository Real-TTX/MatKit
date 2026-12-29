# CLAUDE.md

Guidance for working in this repository. Keep it in sync with the code.

## What this is

`android/` is MatKit for the Android apps (Kotlin, Compose, `android/README.md`): the same contract, texts in English and German of its own. The rest of this page is about Swift.

The iOS apps of the Mat family (native SwiftUI, iOS 17+). Each app talks to its server of the family through the server's API for apps with a token of the
device sign-in; nothing here has its own backend. This repository is the Swift package **MatKit** (until 11.12.2026 `Packages/MatKit` in MatMobile): `MatServer` (addresses), `MatClient`
(HTTP: get/post/put/call/delete, `MatAPIError` from `{ "error", "message", "field" }` (`code` = "error") or the platform's `{ "errors": { "<field>": "<message>" } }`; `hasOwnMessage` = words of the server, not the name of the status; a "+" in a query goes out as %2B), `MatProblem` (what an error means for the person: unreachable, no https, another service, signed out, the server's own text …; the sentences of every app in README › What went wrong; `error.isMatCancelled` = say nothing), `DeviceSignIn` (`device/start` + `device/poll`, RFC 8628 in short; a busy server – `MatAPIError.isPassing`: 408, 429, 502–504 – does not end the wait, nor does it in `MatCloudClient.waitForLink`; a cancelled wait is always `CancellationError`; `DeviceStart.page` / `CloudLinkStart.page` = the page, nil unless http(s) – `SFSafariViewController` ends the app at anything else), `MatDevice.label()` (the name to sign in with: "iPhone (K7QF)" – the servers keep one key per account, app and device NAME, two devices called "iPhone" signed each other out until 22.12.2026), `MatCloudAddress` (the names of MatCloud: matcloud.info, and cloud.thixapps.de and cloud.bymat.net for what was connected before – one cloud), `MatServer.reach` (the address as typed, else its root), `MatServer.withoutEncryption` (http in the own network: offered, never taken in silence), `MatServer.same` (one server, whatever the capital letters, the usual port and the slash at the end), `MatServer.webPage` (a page the app may open),
`KeychainStore` (`kept` tells "nothing there" from "cannot be read now" – before the first unlock since the start; `write` changes an item in place, never deletes it first; `accessible:` when an item can be read and whether it may leave the device – MatGate keeps its tokens and passwords `afterFirstUnlockThisDeviceOnly`; the default `afterFirstUnlock` as before), `MultipartBody` (+ streaming `Writer`), the views of connecting `MatWelcomeHeader` (logo 92 pt, name, a sentence), `MatSignInButton` (below the address: a `Section` of its own with a filled button of the whole width and its footer, identifier `connect`; the same in every app since 29.12.2026), `MatSignInCode`, `MatSignInWaiting` (the rows of the form while the person allows the device), `.matSignInPage(isPresented:url:code:title:tint:)` (iOS: the server's page with the code above it, a `fullScreenCover`: a sheet around a page of Safari has no safe area on iOS 26 and floats on the iPad), `MatBanner` (one line with a button: signed out, offline, something waits; below a longer text the button stands under it), `.matSidebar(fill:symbols:)` (right behind the `List` of an iPad's sidebar: white on the accent as a fill in the row chosen, the light accent of the dark appearance only for the symbols), `MatAppHeader` (the head of the settings of every app, as the head of the menu of the PWAs: the logo – the app icon as the image set `Logo`, rounded like iOS –, the name, the version below – never a server, an address or an account: it stands on every screenshot), `MatTheme` (`okText`, `warningText`, `errorText` for TEXT – `.green`, `.orange` and `.red` only for symbols and fills: as text on light they reach 2.2 to 3.6:1 –, `errorTint` for the tint of a button with a border that deletes or ends something; `orchid` #b81f8a only as a FILL with white on it; `orchidText` for text, symbols and the tint – #7d0e5c light, #ff9ad8 dark: readable on the glass of iOS 26; the asset AccentColor the same, the launch screen `LaunchBackground` #b81f8a; the task family: `doRed` #d03d33 as a fill, `doRedText` #a8261e light / #ff8f85 dark; the paper family: `paperGreen` #268538 as a fill, `paperGreenText` #1b6b2d light / #7fd98f dark; the gate family: `gate` #0a7d57 as a fill, `gateText` #176b5b light / #5bc2a8 dark), `JSONValue` (any JSON kept as it came: unknown fields survive, whole numbers stay `Int64` – MatDo's revisions are ticks –, `null` is written, for a `PATCH`; in `condition ? value : nil` the `nil` is `.null` too – write `.some(value) : .none`), `ISODate` (moments of .NET with seven digits of a second), and **`MatCloudClient`** – MatCloud's protocol for an app without a module of its own (MatCloud `src/MatCloud.Contract`, `docs/CONTRACT.md`): the sign-in in the browser for ONE app (`startLink` → `code` + `verificationUrl`, `waitForLink` polls `link/poll` until `Approved`/`Denied`/`Expired`), `account` (`userId`: the same person under another name or address), `logout`, the general sync (`changes`/`allChanges` – `latest` is the revision of the last item of a set –, `wait` (long poll ≤ 30 s), `push` cut into batches of ≤ 200 items and ≤ 24 MB, data over 2,000,000 characters – counted as .NET does, in UTF-16 – left out: for one longer item the cloud refuses the whole push; the size of a batch is measured with the escapes of the JSON), every request with `X-MatCloud-Protocol: 1` and the user agent `<App>/<version> (ios)`. MatKit has no localisation: every text of a view comes from the app, and the apps say its errors in their language. UIKit is only used behind `#if os(iOS)`/`canImport(UIKit)` (`MatDevice`, `MatSignInPage`) – `swift test` runs on the Mac.

**The address of a server** is shown with `Text(address:)` (`MatAddressText.swift`), never with a plain `Text`: with a large text iOS hyphenates it, and then it is the
address of somebody else. It puts invisible places to break behind the dots: `breaks: false` for a text a person can select and copy.

**iPhone and iPad** (user 11.12.2026: "dass die apps auch mobile und tablet funktionieren"): every screen is built for both. MatKit's `MatLayout`
(`Sources/MatKit/MatLayout.swift`): `@WideLayout var wide` = horizontal AND vertical size class regular – an iPad in full screen, a large window, two
thirds of a split; an iPhone held across is wide but low and stays the phone, so do Slide Over and a third of the iPad. Wide: a `NavigationSplitView`
with a sidebar instead of the `TabView` (the pages are the tabs' views, each with its own `NavigationStack`; held upright iPadOS 26 keeps the sidebar
beside the page too), forms and lists of settings no wider than a page (`.matReadableWidth()` after a `Form`/`List`: `MatLayout.readableWidth` 680
centred by `safeAreaPadding` – NOT `contentMargins`: on iPadOS 26 the page reaches under the floating sidebar, whose safe area swallowed the leading
margin; the width measured is `size.width`, which already leaves the sidebar out), grids more columns of the phone's tile size (`MatLayout.columns`:
4 → 8 upright, 11 across). A list that can be without a section (loading, empty) gets `.matGroupedBackground()`: iOS colours a `List` only with its first
section, until then the page is white. A narrow window keeps exactly the phone's layout. Sheets are form sheets on the iPad by themselves.
Every page pushed onto a stack beside the sidebar says `.matPushedPage()` (`ground: nil` where it
stands on white): else iPadOS may lay it out as if the keyboard that was up last were still there, above all once the iPad was turned – it ended in the middle of the
screen, white below (23.12.2026; not seen in the frames XCUITest gives, only in the picture). **Texts that name the
iPhone** say "iPad" there: `node scripts/device-strings.mjs` (in each app repository) writes for every key of a German table whose English text names the iPhone a variant per
device into the stringsdicts of en.lproj and de.lproj (`NSStringDeviceSpecificRuleType`, between `<!-- device: begin/end -->`; format specifiers
work; the folder "iPhone" of a phone's backup is kept) – the code keeps its one key; `check-strings.mjs` says when they are stale. A page that loads in
`.task` must take a cancelled load quietly: the split view makes a detail page anew when it is chosen (on the phone the `TabView` kept it).

## Products

- `MatKit` – the library above (iOS 17, macOS 14; no localisation, no dependencies).
- `MatTestSupport` – `IPadScreenshotCase`, the base of every app's `IPadScreenshotTests` (until 11.12.2026 `UITestSupport/` of MatMobile): link it
  into a UI-test target only (`- package: MatKit` / `product: MatTestSupport` in the app's `project.yml`), `import MatTestSupport`. iOS only
  (`#if canImport(UIKit)`), so `swift test` on the Mac skips it.

## Who uses it

The iOS apps, each in its own repository (`<Product>Mobile/ios`, XcodeGen):
[MatPhotoMobile](https://github.com/Real-TTX/MatPhotoMobile), [MatPaperMobile](https://github.com/Real-TTX/MatPaperMobile),
[MatDoMobile](https://github.com/Real-TTX/MatDoMobile), [MatGateMobile](https://github.com/Real-TTX/MatGateMobile),
[MatDeskMobile](https://github.com/Real-TTX/MatDeskMobile) (QuickDesk) and the apps of MatMon and TapSale. Their `project.yml` takes MatKit by URL and version (`from:` the tag); with
`MATKIT_LOCAL=1` (`scripts/build.sh` / `scripts/mac.sh` of the app) XcodeGen adds this checkout as a local package beside it (`../../MatKit`, the folder next to
the app's repository), which overrides the tagged version – for changing MatKit and an app together.

## Releasing

- `swift test` (the Mac mini: `ssh mac-mini`, a copy in `~/Development/MatKit`; it leaves out everything behind `#if os(iOS)`) and the build for iOS (the last step
  of `.github/workflows/ci.yml`: CI runs only after the tag, when the apps can already take it), the tests of MatGateMobile and MatDeskMobile with
  `MATKIT_LOCAL=1` (the latter sees that iOS hyphenates no address), then a tag `vX.Y.Z` (SemVer, `git tag v0.2.0 && git push origin v0.2.0`).
  The apps move to it by raising `from:` in their `project.yml` (a minor/patch release is picked up by `from:` on the next resolve).
- An API that changes in a way an app must follow: a new major (or minor while 0.x) version, and every app moved in the same go.
