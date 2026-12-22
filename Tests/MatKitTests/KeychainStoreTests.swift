import Security
import XCTest
@testable import MatKit

final class KeychainStoreTests: XCTestCase {
    func testTheDefaultStaysReadableAfterTheFirstUnlock() {
        let store = KeychainStore(service: "info.schmoldt.test", accessGroup: "group.info.schmoldt.test")
        XCTAssertEqual(store.accessible, .afterFirstUnlock)
        XCTAssertEqual(store.accessible.attribute as String, kSecAttrAccessibleAfterFirstUnlock as String)
    }

    func testAnItemCanBeKeptOnThisDeviceOnly() {
        let store = KeychainStore(service: "info.schmoldt.matgate.vault", accessGroup: "group.info.schmoldt.matgate", accessible: .afterFirstUnlockThisDeviceOnly)
        XCTAssertEqual(store.accessible.attribute as String, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        XCTAssertEqual(KeychainStore.Accessibility.whenUnlockedThisDeviceOnly.attribute as String, kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
    }

    /// Before the first unlock since the start of the device nothing can be read: whoever took that for "nothing there" wrote an empty list over what was kept.
    func testALockedKeychainIsNotAnEmptyOne() {
        XCTAssertEqual(KeychainStore.meaning(of: errSecSuccess, data: Data("t".utf8)), .value("t"))
        XCTAssertEqual(KeychainStore.meaning(of: errSecItemNotFound, data: nil), .nothing)
        XCTAssertEqual(KeychainStore.meaning(of: errSecMissingEntitlement, data: nil), .nothing, "a group this app has no right to: the next one is asked")
        XCTAssertEqual(KeychainStore.meaning(of: errSecInteractionNotAllowed, data: nil), .unreadable)
        XCTAssertEqual(KeychainStore.meaning(of: errSecNotAvailable, data: nil), .unreadable)
    }

    /// Also a write over an item that is there says when it can be read, or an item of an older version would keep its old rule for ever.
    func testAWriteSetsWhenTheItemCanBeRead() {
        let store = KeychainStore(service: "info.schmoldt.test", accessible: .whenUnlockedThisDeviceOnly), written = store.attributes(of: "t")
        XCTAssertEqual(written[kSecValueData as String] as? Data, Data("t".utf8))
        XCTAssertEqual(written[kSecAttrAccessible as String] as? String, kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
    }

    /// Written, changed in place, deleted – in a real keychain. Skipped where there is none to write to (a Mac over SSH: its login keychain is locked).
    func testAnItemIsChangedInPlace() throws {
        let store = KeychainStore(service: "info.schmoldt.matkit.test-\(UUID().uuidString)")
        defer { store.delete("token") }
        XCTAssertNil(store.read("token"))
        try XCTSkipUnless(store.write("first", account: "token"), "no keychain to write to")
        XCTAssertEqual(store.read("token"), "first")

        // a mark that only an item that stays still carries after the second write
        let item: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: store.service, kSecAttrAccount as String: "token"]
        XCTAssertEqual(SecItemUpdate(item as CFDictionary, [kSecAttrComment as String: "kept"] as CFDictionary), errSecSuccess)
        XCTAssertTrue(store.write("second", account: "token"))
        XCTAssertEqual(store.kept("token"), .value("second"))
        var found: AnyObject?
        XCTAssertEqual(SecItemCopyMatching(item.merging([kSecReturnAttributes as String: true]) { _, new in new } as CFDictionary, &found), errSecSuccess)
        XCTAssertEqual((found as? [String: Any])?[kSecAttrComment as String] as? String, "kept", "it was deleted and added anew")

        XCTAssertEqual(store.kept("other"), .nothing)
        store.delete("token")
        XCTAssertNil(store.read("token"))
    }
}
