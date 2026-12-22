import SwiftUI
import XCTest
@testable import MatKit

/// Compares pictures: what a text looks like in a line of 400 points. macOS hyphenates nothing here by itself, so these tests see only where a line may end. That iOS
/// does not hyphenate an address is what QuickDesk's test in the simulator looks at (MatDeskMobile, `QuickDeskTests`: "iOS hyphenates here"): run it before a tag.
@MainActor
final class MatAddressTextTests: XCTestCase {
    func testAnAddressIsNeverHyphenated() throws {
        XCTAssertEqual(try picture(Text(address: "hilfe.example.com")), try lines("hilfe.example.", "com"), "behind a dot")

        // a part that is longer than a line breaks somewhere, and nobody adds a character
        let long = "mustersystemhausberlin.de", seen = try picture(Text(address: "support." + long))
        let isWhole = try long.indices.dropFirst().contains { try lines("support.", String(long[..<$0]), String(long[$0...])) == seen }
        XCTAssertTrue(isWhole, "every character of it, and no other")
    }

    func testAnAddressThatFitsLooksLikeAnyText() throws {
        XCTAssertEqual(try picture(Text(address: "do.example.com"), size: 30), try picture(Text(verbatim: "do.example.com"), size: 30))
        XCTAssertEqual(try picture(Text(address: "do.example.com", breaks: false), size: 30), try picture(Text(verbatim: "do.example.com"), size: 30))
    }

    private func lines(_ parts: String...) throws -> Data {
        try picture(Text(verbatim: parts.joined(separator: "\n")))
    }

    private func picture(_ text: Text, size: CGFloat = 56) throws -> Data {
        let renderer = ImageRenderer(content: text.font(.system(size: size)).fixedSize(horizontal: false, vertical: true).frame(width: 400, alignment: .leading))
        return try XCTUnwrap(renderer.cgImage?.dataProvider?.data) as Data
    }
}
