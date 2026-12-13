# CLAUDE.md

Guidance for working in this repository. Keep it in sync with the code.

## What this is

The iOS apps of the Mat family (native SwiftUI, iOS 17+). Each app talks to its server of the family through the server's API for apps with a token of the
device sign-in; nothing here has its own backend. This repository is the Swift package **MatKit** (until 11.12.2026 `Packages/MatKit` in MatMobile): `MatServer` (addresses), `MatClient`
(HTTP: get/post/put/call/delete, `MatAPIError` from `{ "message", "field" }` or the platform's `{ "errors": { "<field>": "<message>" } }`), `DeviceSignIn` (`device/start` + `device/poll`, RFC 8628 in short),
`KeychainStore` (`accessible:` when an item can be read and whether it may leave the device – MatGate keeps its tokens and passwords `afterFirstUnlockThisDeviceOnly`; the default `afterFirstUnlock` as before), `MultipartBody` (+ streaming `Writer`), `MatAppHeader` (the head of the settings of every app, as the head of the menu of the PWAs: the logo – the app icon as the image set `Logo`, rounded like iOS –, the name, small lines below: version and the list/connection shown), `MatTheme` (`orchid` #b81f8a only as a FILL with white on it; `orchidText` for text, symbols and the tint – #7d0e5c light, #ff9ad8 dark: readable on the glass of iOS 26; the asset AccentColor the same, the launch screen `LaunchBackground` #b81f8a; the task family: `doRed` #d03d33 as a fill, `doRedText` #a8261e light / #ff8f85 dark; the paper family: `paperGreen` #268538 as a fill, `paperGreenText` #1b6b2d light / #7fd98f dark; the gate family: `gate` #0a7d57 as a fill, `gateText` #176b5b light / #5bc2a8 dark), `JSONValue` (any JSON kept as it came: unknown fields survive, whole numbers stay `Int64` – MatDo's revisions are ticks –, `null` is written, for a `PATCH`), `ISODate` (moments of .NET with seven digits of a second), and **`MatCloudClient`** – MatCloud's protocol for an app without a module of its own (MatCloud `src/MatCloud.Contract`, `docs/CONTRACT.md`): the sign-in in the browser for ONE app (`startLink` → `code` + `verificationUrl`, `waitForLink` polls `link/poll` until `Approved`/`Denied`/`Expired`), `account`, `logout`, the general sync (`changes`/`allChanges` – `latest` is the revision of the last item of a set –, `wait` (long poll ≤ 30 s), `push` cut into batches of ≤ 200 items and ≤ 24 MB, data over 2,000,000 characters left out), every request with `X-MatCloud-Protocol: 1` and the user agent `<App>/<version> (ios)`. MatKit has no UIKit and no localisation (the apps say its errors in their language).

**iPhone and iPad** (user 11.12.2026: "dass die apps auch mobile und tablet funktionieren"): every screen is built for both. MatKit's `MatLayout`
(`Sources/MatKit/MatLayout.swift`): `@WideLayout var wide` = horizontal AND vertical size class regular – an iPad in full screen, a large window, two
thirds of a split; an iPhone held across is wide but low and stays the phone, so do Slide Over and a third of the iPad. Wide: a `NavigationSplitView`
with a sidebar instead of the `TabView` (the pages are the tabs' views, each with its own `NavigationStack`; held upright iPadOS 26 keeps the sidebar
beside the page too), forms and lists of settings no wider than a page (`.matReadableWidth()` after a `Form`/`List`: `MatLayout.readableWidth` 680
centred by `safeAreaPadding` – NOT `contentMargins`: on iPadOS 26 the page reaches under the floating sidebar, whose safe area swallowed the leading
margin; the width measured is `size.width`, which already leaves the sidebar out), grids more columns of the phone's tile size (`MatLayout.columns`:
4 → 8 upright, 11 across). A narrow window keeps exactly the phone's layout. Sheets are form sheets on the iPad by themselves. **Texts that name the
iPhone** say "iPad" there: `node scripts/device-strings.mjs` (in each app repository) writes for every key of a German table whose English text names the iPhone a variant per
device into the stringsdicts of en.lproj and de.lproj (`NSStringDeviceSpecificRuleType`, between `<!-- device: begin/end -->`; format specifiers
work; the folder "iPhone" of a phone's backup is kept) – the code keeps its one key; `check-strings.mjs` says when they are stale. A page that loads in

## Products

- `MatKit` – the library above (iOS 17, macOS 14; no UIKit, no localisation, no dependencies).
- `MatTestSupport` – `IPadScreenshotCase`, the base of every app's `IPadScreenshotTests` (until 11.12.2026 `UITestSupport/` of MatMobile): link it
  into a UI-test target only (`- package: MatKit` / `product: MatTestSupport` in the app's `project.yml`), `import MatTestSupport`. iOS only
  (`#if canImport(UIKit)`), so `swift test` on the Mac skips it.

## Who uses it

The iOS apps, each in its own repository (`<Product>Mobile/ios`, XcodeGen):
[MatPhotoMobile](https://github.com/Real-TTX/MatPhotoMobile), [MatPaperMobile](https://github.com/Real-TTX/MatPaperMobile),
[MatDoMobile](https://github.com/Real-TTX/MatDoMobile), [MatGateMobile](https://github.com/Real-TTX/MatGateMobile). Their `project.yml` takes MatKit by URL and version (`from:` the tag); with
`MATKIT_LOCAL=1` (`scripts/build.sh` / `scripts/mac.sh` of the app) XcodeGen adds this checkout as a local package beside it (`../../MatKit`, the folder next to
the app's repository), which overrides the tagged version – for changing MatKit and an app together.

## Releasing

- `swift test` (the Mac mini: `ssh mac-mini`, a copy in `~/Development/MatKit`), then a tag `vX.Y.Z` (SemVer, `git tag v0.2.0 && git push origin v0.2.0`).
  The apps move to it by raising `from:` in their `project.yml` (a minor/patch release is picked up by `from:` on the next resolve).
- An API that changes in a way an app must follow: a new major (or minor while 0.x) version, and every app moved in the same go.
