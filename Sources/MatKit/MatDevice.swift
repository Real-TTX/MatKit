import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// The name a device signs in with. The servers keep one key per account, app and device NAME: two iPhones that both say "iPhone" sign each other out. So the name
/// carries a short mark of the device – "iPhone (K7QF)" –, the same at every sign-in of this device and in every app of the family on it. MatCloud and MatPaper put the
/// name of the app before it themselves; for the other servers the app does ("MatDo on iPhone (K7QF)").
public enum MatDevice {
    #if canImport(UIKit)
    /// The name with the mark of this device: the one the person gave it in the app, else "iPhone" or "iPad" (iOS tells an app no more than that).
    @MainActor
    public static func label(_ name: String? = nil) -> String {
        label(name, model: UIDevice.current.model, id: UIDevice.current.identifierForVendor)
    }
    #endif

    static func label(_ name: String?, model: String, id: UUID?) -> String {
        let given = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let shown = given.isEmpty ? model : given
        return id.map { "\(shown) (\(mark(of: $0)))" } ?? shown
    }

    /// Four characters out of the id of the device: no vowels (no words) and nothing that looks like something else.
    static func mark(of id: UUID) -> String {
        let characters = Array("23456789BCDFGHJKMNPQRSTVWXYZ")
        // FNV-1a: the same in every version of the app (Swift's own hash changes with every start)
        var hash: UInt32 = 2_166_136_261
        for byte in id.uuidString.utf8 {
            hash = (hash ^ UInt32(byte)) &* 16_777_619
        }

        return String((0..<4).map { _ in
            defer { hash /= UInt32(characters.count) }
            return characters[Int(hash % UInt32(characters.count))]
        })
    }
}
