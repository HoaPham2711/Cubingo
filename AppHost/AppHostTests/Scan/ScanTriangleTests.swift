@testable import AppHost
import CoreVideo
import XCTest

/// Tìm tam giác thật của mặt Pyraminx trong ảnh (không bắt người dùng căn khít khung).
final class ScanTriangleTests: XCTestCase {
    private let size = 360

    /// Khối nhỏ hơn khung 20 % và lệch phải/xuống ⇒ vẫn lấy đúng màu từng ô.
    private func check(_ layout: ScanCellLayout, scale: CGFloat, dx: CGFloat, dy: CGFloat) throws {
        let colors: [(Int, Int, Int)] = (0..<9).map { (k: Int) -> (Int, Int, Int) in
            ScanPlasticTests.pyraColors[(k * 3 + k / 3 + 1) % 4]
        }
        let c = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
        let move: (CGPoint) -> CGPoint = { p in
            let x: CGFloat = c.x + (p.x - c.x) * scale + dx
            let y: CGFloat = c.y + (p.y - c.y) * scale + dy
            return CGPoint(x: x, y: y)
        }
        let buffer = try ScanPlasticTests.carbonImage(colors: colors, layout: layout, size: size, transform: move)
        let (cells, found) = ScanSampler.sampleDetecting(buffer, layout: layout, previous: nil)
        XCTAssertNotNil(found, "phải tìm thấy tam giác")
        for (k, s) in cells.enumerated() {
            let want = CubeRGB(r: Double(colors[k].0) / 255, g: Double(colors[k].1) / 255, b: Double(colors[k].2) / 255)
            XCTAssertLessThan(CubeColorMath.deltaE(ScanStyle.solid.color(s), want), 12, "ô \(k) (scale \(scale))")
        }
    }

    func testKhoiNhoVaLechKhung() throws {
        try check(.triangle, scale: 0.8, dx: 22, dy: 16)
        try check(.triangle, scale: 1.12, dx: -10, dy: 8)
        try check(.triangleDown, scale: 0.82, dx: -18, dy: -12)
    }

    /// Không có khối trong ảnh ⇒ không "tìm thấy" bừa; vẫn lấy mẫu theo khung cố định.
    func testKhongCoKhoi() throws {
        var pb: CVPixelBuffer?
        CVPixelBufferCreate(nil, size, size, kCVPixelFormatType_32BGRA, nil, &pb)
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        for i in 0..<(CVPixelBufferGetBytesPerRow(buffer) * size / 4) {
            base[i * 4] = 44; base[i * 4 + 1] = 82; base[i * 4 + 2] = 150; base[i * 4 + 3] = 255
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        let (cells, found) = ScanSampler.sampleDetecting(buffer, layout: .triangle, previous: nil)
        XCTAssertNil(found)
        XCTAssertEqual(cells.count, 9)
    }
}
