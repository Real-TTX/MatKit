import SwiftUI

/// One line above a page that says what the person should know – signed out, offline, something waits – with the button that helps. Nothing is shown while all is
/// well. The texts come from the app (MatKit has no localisation).
public struct MatBanner: View {
    public enum Kind: Sendable {
        /// Something to know (grey).
        case note
        /// Something to do or to wait for (amber).
        case warning
        /// Something went wrong (red).
        case problem
    }

    @Environment(\.dynamicTypeSize) private var size
    let text: String
    let symbol: String
    let kind: Kind
    let button: String?
    let action: () -> Void

    public init(_ text: String, symbol: String, kind: Kind = .warning, button: String? = nil, action: @escaping () -> Void = {}) {
        self.text = text
        self.symbol = symbol
        self.kind = kind
        self.button = button
        self.action = action
    }

    private var color: Color {
        switch kind {
        case .note: return .secondary
        case .warning: return MatTheme.warningText
        case .problem: return MatTheme.errorText
        }
    }

    public var body: some View {
        // the button beside a text of one line, else below it: beside a longer one the text is a narrow column
        ViewThatFits(in: .horizontal) {
            if !size.isAccessibilitySize {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    icon
                    message
                    Spacer(minLength: 0)
                    choice(alignment: .trailing)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                icon
                VStack(alignment: .leading, spacing: 6) {
                    message
                    choice(alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var icon: some View {
        Image(systemName: symbol)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }

    private var message: some View {
        Text(verbatim: text)
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func choice(alignment: Alignment) -> some View {
        if let button {
            Button(action: action) {
                Text(verbatim: button)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    // a target of 44 × 44 points, with the smallest type too, without a higher banner
                    .frame(minWidth: 44, alignment: alignment)
                    .padding(.vertical, 15)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .padding(.vertical, -15)
        }
    }
}
