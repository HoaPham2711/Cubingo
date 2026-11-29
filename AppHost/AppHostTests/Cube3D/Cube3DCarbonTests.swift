@testable import AppHost
import XCTest

@MainActor
final class Cube3DCarbonTests: XCTestCase {
    /// Kiểu carbon ⇒ mỗi ô có lõi đen (màu ô chỉ còn ở viền); kiểu thường ⇒ không có lõi. Màu ô vẫn là màu viền.
    func testCarbonCoLopDen() {
        let c = Cube3DController()
        c.update(state: .solved(n: 3), palette: .manualDefault, animation: nil, speed: .medium, highlight: nil,
                 style: .carbon, onEnd: {})
        XCTAssertEqual(c.carbonCoreCount, 54)
        XCTAssertEqual(c.displayedStickerRGB(0), CubePalette.manualDefault.rgb(CubeColor(raw: 0)))
        c.update(state: .solved(n: 3), palette: .manualDefault, animation: nil, speed: .medium, highlight: nil,
                 style: .solid, onEnd: {})
        XCTAssertEqual(c.carbonCoreCount, 0)
    }
}
