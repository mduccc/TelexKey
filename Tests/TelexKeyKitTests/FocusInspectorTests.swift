import XCTest
@testable import TelexKeyKit

final class FocusInspectorTests: XCTestCase {
    func testSystemSearchOwners() {
        XCTAssertTrue(FocusInspector.isSystemSearch("com.apple.Spotlight"))
        XCTAssertTrue(FocusInspector.isSystemSearch("com.apple.campo"))
        XCTAssertFalse(FocusInspector.isSystemSearch("com.apple.TextEdit"))
        XCTAssertFalse(FocusInspector.isSystemSearch(nil))
    }
}
