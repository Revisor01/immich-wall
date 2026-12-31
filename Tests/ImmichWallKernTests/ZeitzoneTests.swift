@testable import ImmichWallKern
import XCTest

/// XCTest statt Swift Testing: Die Zeitzone gilt für alle, und dort laufen Tests gleichzeitig.
final class ZeitzoneTests: XCTestCase {
    func testKalenderFolgtDerZeitzone() {
        let vorher = NSTimeZone.default
        defer { NSTimeZone.default = vorher }
        for z in ["Asia/Tokyo", "Europe/London"] {
            NSTimeZone.default = TimeZone(identifier: z)!
            XCTAssertEqual(Kirchenjahr.kalender.timeZone.identifier, z)
        }
    }
}
