import SwiftUI

extension Text {
    /// The address of a server (`MatServer.display`), to be compared letter by letter: never hyphenated. With a large text iOS made "support.muster-systemhaus.de"
    /// of "support.mustersystemhaus.de", and that is the address of somebody else ("zxx" is no language, so there is nothing to hyphenate by).
    /// - Parameter breaks: a line may end behind a dot. It costs invisible characters in the text, so not for one a person can select and copy.
    public init(address: String, breaks: Bool = true) {
        let text = breaks ? address.replacingOccurrences(of: ".", with: ".\u{200B}") : address
        self = Text(verbatim: text).typesettingLanguage(Locale.Language(identifier: "zxx")).accessibilityLabel(Text(verbatim: address))
    }
}
