@testable import AppHost
import XCTest

/// Quét thật trên BonGao (Pyraminx carbon xanh lá / vàng / đỏ / xanh dương, 2026-11-29).
final class PyraDeviceScanTests: XCTestCase {
    /// Viền xanh dương chụp thật có C* ≈ 40 — không được coi là "trắng" để cân trắng (cân theo nó làm xanh dương thành
    /// trắng, xanh lá thành vàng nhạt: màn kiểm màu hiện hai nhóm vàng, không có xanh lá).
    func testKhongCanTrangTheoXanhDuong() {
        for s in [PyraDeviceScans.scan1339, PyraDeviceScans.scan1340] {
            let r = PyraClusterer.cluster(s)
            XCTAssertNil(r.whiteReference)
            let names = Set(r.palette.colors.values.map(CubeColorName.nearest))
            XCTAssertEqual(names.count, 4, "\(names)")
            XCTAssertFalse(names.contains(.white), "\(names)")
            XCTAssertTrue(names.contains(.blue) && names.contains(.green) && names.contains(.yellow), "\(names)")
        }
    }
}
