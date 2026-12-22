import SwiftUI
#if os(iOS)
import SafariServices
#endif

/// The head of the first page of every app: its icon, its name, one sentence. The texts come from the app (MatKit has no localisation).
public struct MatWelcomeHeader: View {
    /// The side of the icon.
    public static let logoSide: CGFloat = 92

    let logo: Image
    let name: String
    let text: String

    public init(logo: Image, name: String, text: String) {
        self.logo = logo
        self.name = name
        self.text = text
    }

    public var body: some View {
        VStack(spacing: 12) {
            logo
                .resizable()
                .interpolation(.high)
                .aspectRatio(1, contentMode: .fit)
                .frame(width: Self.logoSide, height: Self.logoSide)
                // the corner of an icon of iOS: 22.37 % of its side, continuous
                .clipShape(RoundedRectangle(cornerRadius: Self.logoSide * 0.2237, style: .continuous))
                .accessibilityHidden(true)
            Text(verbatim: name)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// The code of a sign-in, large and in letters of one width: it grows with the type of iOS and VoiceOver spells it.
public struct MatSignInCode: View {
    let code: String

    public init(_ code: String) {
        self.code = code
    }

    public var body: some View {
        Text(verbatim: code)
            .font(.system(.largeTitle, design: .monospaced).weight(.semibold))
            .speechSpellsOutCharacters()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .textSelection(.enabled)
    }
}

/// The rows of a `Form` while the person allows this device in the browser: the code, what to do, the button that opens the page (again) and the way back to the
/// address – which is no second "Cancel" beside the one that closes the sign-in. The texts come from the app (MatKit README › Connecting).
public struct MatSignInWaiting: View {
    let title: String
    let code: String
    let text: String
    let openTitle: String
    let open: (() -> Void)?
    let changeTitle: String
    let change: () -> Void

    /// - Parameters:
    ///   - title: "Your code".
    ///   - open: opens the page of the server; nil when the server named none a browser can open.
    ///   - change: stops the waiting and shows the address again.
    public init(title: String, code: String, text: String, openTitle: String, open: (() -> Void)?, changeTitle: String, change: @escaping () -> Void) {
        self.title = title
        self.code = code
        self.text = text
        self.openTitle = openTitle
        self.open = open
        self.changeTitle = changeTitle
        self.change = change
    }

    public var body: some View {
        VStack(spacing: 10) {
            Text(verbatim: title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            MatSignInCode(code)
                .accessibilityIdentifier("userCode")
            Text(verbatim: text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            ProgressView()
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        if let open {
            Button(action: open) {
                Label(openTitle, systemImage: "safari")
            }
            .accessibilityIdentifier("openPage")
        }
        Button(changeTitle, action: change)
            .accessibilityIdentifier("changeAddress")
    }
}

#if os(iOS)
public extension View {
    /// Shows the page of the server where the person signs in and allows this device, inside the app: the app stays in front and goes on by itself. The code stands
    /// above the page – the person compares it there, and behind the page it could not be seen.
    ///
    /// Over the whole screen, never in a sheet of the app: iOS 26 draws a sheet with a page of Safari in it over the whole screen but reports no safe area (the code
    /// stood behind the clock and the camera), and on an iPad the page floats in the middle of it.
    /// - Parameters:
    ///   - isPresented: whether the page is open; its cross sets it back.
    ///   - url: `DeviceStart.page` or `CloudLinkStart.page`. Without one, or with one no browser opens, nothing is shown (a page of Safari ends the app for those).
    ///   - title: what the code is, in the language of the app ("Your code").
    func matSignInPage(isPresented: Binding<Bool>, url: URL?, code: String, title: String, tint: Color) -> some View {
        let page = url.flatMap { MatServer.webPage($0.absoluteString) }
        let shown = Binding { isPresented.wrappedValue && page != nil } set: { isPresented.wrappedValue = $0 }
        return fullScreenCover(isPresented: shown) {
            if let page {
                MatSignInPage(url: page, code: code, title: title, tint: tint)
            }
        }
    }
}

private struct MatSignInPage: View {
    @Environment(\.dynamicTypeSize) private var size
    let url: URL
    let code: String
    let title: String
    let tint: Color

    var body: some View {
        // with a large type the code gets a line of its own: it must never be cut
        let head = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        VStack(spacing: 0) {
            head {
                Text(verbatim: title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(verbatim: code)
                    .font(.system(.title3, design: .monospaced).weight(.semibold))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityValue(Text(verbatim: code).speechSpellsOutCharacters())
            .accessibilityIdentifier("pageCode")
            MatSafariPage(url: url, tint: tint)
                .ignoresSafeArea(edges: [.horizontal, .bottom])
        }
        .background(Color(uiColor: .systemBackground))
    }
}

private struct MatSafariPage: UIViewControllerRepresentable {
    let url: URL
    let tint: Color

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(tint)
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
#endif
