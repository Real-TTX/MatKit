import SwiftUI

public extension View {
    /// The list of a sidebar (iPad); right behind the `List`. iOS fills the row of the page shown with the tint and writes on it in white – the light accent an app
    /// takes in the dark appearance is no ground for that (2:1). `fill` = the accent as a fill, dark enough for white; `symbols` = the accent for the symbols of the
    /// other rows (an icon with a colour of its own keeps it).
    func matSidebar(fill: Color, symbols: Color) -> some View {
        listStyle(.sidebar)
            .labelStyle(SidebarLabelStyle(symbols: symbols))
            .tint(fill)
    }
}

private struct SidebarLabelStyle: LabelStyle {
    let symbols: Color

    func makeBody(configuration: Configuration) -> some View {
        Label {
            configuration.title
        } icon: {
            SidebarIcon(icon: configuration.icon, symbols: symbols)
        }
    }
}

private struct SidebarIcon<Icon: View>: View {
    /// `.increased` in the row chosen, which is filled.
    @Environment(\.backgroundProminence) private var background
    let icon: Icon
    let symbols: Color

    var body: some View {
        icon.foregroundStyle(background == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(symbols))
    }
}
