# MatKit

The Swift package every iOS app of the Mat family shares: the address of a server (`MatServer`), the sign-in of a device confirmed in the browser
(`DeviceSignIn`), the token in the keychain (`KeychainStore`), the HTTP client with the errors of the Mat APIs (`MatClient`, `MatAPIError`), multipart
uploads, the head of the settings (`MatAppHeader`), the colours of MatUi (`MatTheme`), the layout of iPhone and iPad (`MatLayout`) and MatCloud's
protocol for apps (`MatCloudClient`). A second product, `MatTestSupport`, is the base of the apps' UI tests on the iPad.

Used by [MatPhotoMobile](https://github.com/Real-TTX/MatPhotoMobile), [MatPaperMobile](https://github.com/Real-TTX/MatPaperMobile),
[MatDoMobile](https://github.com/Real-TTX/MatDoMobile) and [MatGateMobile](https://github.com/Real-TTX/MatGateMobile). Until 11.12.2026 it lived in MatMobile (`Packages/MatKit`, archived).

```swift
.package(url: "https://github.com/Real-TTX/MatKit", from: "0.1.0")
```

XcodeGen (`project.yml`):

```yaml
packages:
  MatKit:
    url: https://github.com/Real-TTX/MatKit
    from: 0.1.0
```

iOS 17 / macOS 14, no dependencies. `swift test` runs the tests.
