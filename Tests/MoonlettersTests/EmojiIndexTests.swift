import Foundation
import XCTest
@testable import MoonlettersCore

final class EmojiIndexTests: XCTestCase {
    // The bundled gemoji data, found relative to this file so the test runs from any directory
    let index = try! EmojiIndex(
        contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Resources/emoji.json")
    )

    func testPrefixMatchRanksShortestAliasFirst() {
        let results = index.search("smi")
        XCTAssertEqual(results.first, Match(emoji: "😄", shortcode: "smile"))
        XCTAssertTrue(results.contains(Match(emoji: "😃", shortcode: "smiley")))
    }

    func testQueryIsCaseInsensitive() {
        XCTAssertEqual(index.search("SMILE").first, Match(emoji: "😄", shortcode: "smile"))
    }

    func testSubstringMatchesFollowPrefixMatches() {
        let results = index.search("cat", limit: 100).map(\.shortcode)
        let prefixCount = results.prefix { $0.hasPrefix("cat") }.count
        XCTAssertEqual(Array(results.prefix(prefixCount)), ["cat", "cat2"])
        XCTAssertTrue(results.dropFirst(prefixCount).contains("smile_cat"))
        XCTAssertFalse(results.dropFirst(prefixCount).contains { $0.hasPrefix("cat") })
    }

    func testTagMatch() {
        // 'haha' is only a tag, on 'smiley'
        XCTAssertTrue(index.search("haha").contains(Match(emoji: "😃", shortcode: "smiley")))
    }

    func testShortcodesWithPunctuation() {
        XCTAssertEqual(index.search("+1").first, Match(emoji: "👍", shortcode: "+1"))
    }

    func testLimit() {
        XCTAssertEqual(index.search("s").count, 8)
        XCTAssertEqual(index.search("s", limit: 3).count, 3)
    }

    func testNoMatch() {
        XCTAssertEqual(index.search("zzzqqq"), [])
        XCTAssertEqual(index.search(""), [])
    }
}
