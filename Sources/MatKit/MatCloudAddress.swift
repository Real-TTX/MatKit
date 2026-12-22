import Foundation

/// The addresses of MatCloud: one cloud under several names. https://matcloud.info is the main one since 11.12.2026; what was connected before keeps the address
/// of its sign-in (its token belongs to it) and stays the same cloud, the same account.
public enum MatCloudAddress {
    /// The address an app offers.
    public static let main = URL(string: "https://matcloud.info")!

    private static let hosts: Set<String> = ["matcloud.info", "cloud.thixapps.de", "cloud.bymat.net"]

    /// One of the names of MatCloud – not a cloud somebody runs on a server of their own.
    public static func isMatCloud(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && (url.port ?? 443) == 443 && ["", "/"].contains(url.path()) && hosts.contains(url.host()?.lowercased() ?? "")
    }

    /// The same cloud, under whichever of its names; a cloud on a server of one's own as `MatServer.same`.
    public static func same(_ a: URL, _ b: URL) -> Bool {
        MatServer.same(a, b) || (isMatCloud(a) && isMatCloud(b))
    }
}
