import UIKit
import XCTest

@testable import native_glass_kit

final class RunnerTests: XCTestCase {
  func testColorFromDart() {
    var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
    UIColor(argb: 0x80FF_3300).getRed(&r, green: &g, blue: &b, alpha: &a)
    XCTAssertEqual(r, 1, accuracy: 0.01)
    XCTAssertEqual(g, 0.2, accuracy: 0.01)
    XCTAssertEqual(b, 0, accuracy: 0.01)
    XCTAssertEqual(a, 0.5, accuracy: 0.01)
  }
}
