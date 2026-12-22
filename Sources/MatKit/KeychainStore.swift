import Foundation
import Security

/// Secrets (the token of a device) in the keychain, readable after the first unlock – a backup in the background needs them – and, with an access group (the
/// app group), shared with the extensions of the app. Where the group is not granted (a build signed to run locally) the item is kept for the app alone.
/// `accessible` says when an item can be read and whether it may leave the device (a backup, a new iPhone); the default stays as it always was.
public struct KeychainStore: Sendable {
    /// When an item can be read (`kSecAttrAccessible…`).
    public enum Accessibility: String, Sendable, CaseIterable {
        /// After the first unlock since the start, also in the background; it moves with a backup to a new device (the default).
        case afterFirstUnlock
        /// The same, but it never leaves this device (MatGate's tokens and passwords: a restored backup asks for them again).
        case afterFirstUnlockThisDeviceOnly
        /// Only while the device is unlocked.
        case whenUnlocked
        /// Only while the device is unlocked, never leaving it.
        case whenUnlockedThisDeviceOnly

        /// The value of `kSecAttrAccessible`.
        public var attribute: CFString {
            switch self {
            case .afterFirstUnlock: return kSecAttrAccessibleAfterFirstUnlock
            case .afterFirstUnlockThisDeviceOnly: return kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            case .whenUnlocked: return kSecAttrAccessibleWhenUnlocked
            case .whenUnlockedThisDeviceOnly: return kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            }
        }
    }

    public let service: String
    public let accessGroup: String?
    public let accessible: Accessibility

    public init(service: String, accessGroup: String? = nil, accessible: Accessibility = .afterFirstUnlock) {
        self.service = service
        self.accessGroup = accessGroup
        self.accessible = accessible
    }

    /// What the keychain says about an item. `unreadable` is NOT "nothing there": iOS may start an app before the first unlock since the start of the device
    /// (warming it up, a task in the background), and nothing can be read then. Show and change nothing on that ground – above all write no empty list over what is
    /// kept –, and read again when the app comes to the front.
    public enum Kept: Equatable, Sendable {
        case value(String)
        case nothing
        case unreadable
    }

    public func kept(_ account: String) -> Kept {
        var locked = false
        for group in groups {
            var query = base(account, group: group)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: AnyObject?
            let status = SecItemCopyMatching(query as CFDictionary, &result)
            switch Self.meaning(of: status, data: result as? Data) {
            case .value(let text): return .value(text)
            case .nothing: break
            case .unreadable: locked = true
            }
        }

        return locked ? .unreadable : .nothing
    }

    /// What an answer of the keychain means: only "not found" (or a group this app has no right to) is nothing.
    static func meaning(of status: OSStatus, data: Data?) -> Kept {
        switch status {
        case errSecSuccess: return data.flatMap { String(data: $0, encoding: .utf8) }.map { .value($0) } ?? .nothing
        case errSecItemNotFound, errSecMissingEntitlement: return .nothing
        default: return .unreadable
        }
    }

    /// The value, nil when there is none – or when it cannot be read now (`kept` tells the two apart).
    public func read(_ account: String) -> String? {
        guard case .value(let text) = kept(account) else { return nil }
        return text
    }

    /// Keeps the value: an item that is there is changed in place, a new one is added. A write that fails (the device was not unlocked since its start) leaves
    /// what was kept; until 0.2.0 the old item was deleted first and was gone then.
    @discardableResult
    public func write(_ value: String, account: String) -> Bool {
        let attributes = attributes(of: value)
        for group in groups {
            let item = base(account, group: group)
            var status = SecItemUpdate(item as CFDictionary, attributes as CFDictionary)
            if status == errSecItemNotFound {
                status = SecItemAdd(item.merging(attributes) { _, new in new } as CFDictionary, nil)
            }

            if status == errSecSuccess {
                return true
            }

            if status != errSecMissingEntitlement {
                return false
            }
        }

        return false
    }

    /// What a write sets, at a new item and at one that is there: with the value also when it can be read and whether it may leave the device.
    func attributes(of value: String) -> [String: Any] {
        [kSecValueData as String: Data(value.utf8), kSecAttrAccessible as String: accessible.attribute]
    }

    public func delete(_ account: String) {
        for group in groups {
            SecItemDelete(base(account, group: group) as CFDictionary)
        }
    }

    private var groups: [String?] {
        accessGroup == nil ? [nil] : [accessGroup, nil]
    }

    private func base(_ account: String, group: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if let group {
            query[kSecAttrAccessGroup as String] = group
        }

        return query
    }
}
